import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import test from 'node:test';

import { InMemoryDriveStore } from '../src/driveCore.js';
import { createWorkerFetchHandler } from '../src/worker.js';
import {
  bytesToBase64Url,
  decryptSealedToken,
  encryptSealedToken,
  verifyPkceS256,
} from '../src/workerCrypto.js';
import { isSafeRedirectUri, type WorkerEnv } from '../src/workerOAuth.js';

const TEST_ENV: WorkerEnv = {
  GOOGLE_CLIENT_ID: 'test-client.apps.googleusercontent.com',
  GOOGLE_CLIENT_SECRET: 'test-google-secret',
  TOKEN_ENCRYPTION_KEY: 'test-master-encryption-key-32bytes-plus',
};

const ORIGIN = 'https://ezwallet-mcp.example.workers.dev';

function createPkcePair(): { verifier: string; challenge: string } {
  const verifier = bytesToBase64Url(crypto.randomBytes(32));
  const challenge = bytesToBase64Url(
    crypto.createHash('sha256').update(verifier).digest()
  );
  return { verifier, challenge };
}

function makeFakeJwtWithEmail(email: string): string {
  const header = bytesToBase64Url(Buffer.from(JSON.stringify({ alg: 'none' })));
  const payload = bytesToBase64Url(Buffer.from(JSON.stringify({ email })));
  return `${header}.${payload}.sig`;
}

function makeMockGoogleFetch(refreshToken: string, email: string): typeof fetch {
  return (async (_input: RequestInfo | URL, _init?: RequestInit) => {
    return new Response(
      JSON.stringify({
        access_token: 'fake-google-access-token',
        refresh_token: refreshToken,
        id_token: makeFakeJwtWithEmail(email),
        expires_in: 3600,
      }),
      { status: 200, headers: { 'Content-Type': 'application/json' } }
    );
  }) as typeof fetch;
}

test('workerCrypto: AES-256-GCM round-trip, tamper/expiry/wrong-key rejection & PKCE S256', async () => {
  const secret = 'super-secret-key-for-unit-test-12345';
  const token = await encryptSealedToken(
    { typ: 'bearer', refreshToken: 'rt_123', exp: Date.now() + 60_000 },
    secret
  );
  assert.ok(token.startsWith('ezw1.'));

  const ok = await decryptSealedToken<{ typ: string; refreshToken: string }>(token, secret);
  assert.equal(ok?.refreshToken, 'rt_123');

  // Wrong key rejected
  assert.equal(await decryptSealedToken(token, 'other-secret-key'), null);

  // Tampered payload rejected
  const tampered = `${token.slice(0, -3)}AAA`;
  assert.equal(await decryptSealedToken(tampered, secret), null);

  // Expired token rejected
  assert.equal(
    await decryptSealedToken(token, secret, Date.now() + 120_000),
    null
  );

  // PKCE S256
  const { verifier, challenge } = createPkcePair();
  assert.equal(await verifyPkceS256(verifier, challenge), true);
  assert.equal(await verifyPkceS256(`${verifier}x`, challenge), false);
});

test('workerOAuth: metadata, health, DCR validation and unsafe redirect rejection', async () => {
  const handler = createWorkerFetchHandler();

  const healthRes = await handler(new Request(`${ORIGIN}/health`), TEST_ENV);
  assert.equal(healthRes.status, 200);
  const health = (await healthRes.json()) as Record<string, unknown>;
  assert.equal(health.ok, true);
  assert.equal(health.tools, 12);
  assert.equal(health.oauthConfigured, true);

  const prmRes = await handler(
    new Request(`${ORIGIN}/.well-known/oauth-protected-resource`),
    TEST_ENV
  );
  assert.equal(prmRes.status, 200);
  const prm = (await prmRes.json()) as Record<string, unknown>;
  assert.equal(prm.resource, `${ORIGIN}/mcp`);

  const asmRes = await handler(
    new Request(`${ORIGIN}/.well-known/oauth-authorization-server`),
    TEST_ENV
  );
  assert.equal(asmRes.status, 200);
  const asm = (await asmRes.json()) as Record<string, unknown>;
  assert.equal(asm.authorization_endpoint, `${ORIGIN}/oauth/authorize`);
  assert.equal(asm.token_endpoint, `${ORIGIN}/oauth/token`);
  assert.equal(asm.registration_endpoint, `${ORIGIN}/oauth/register`);

  // Safe vs unsafe redirects
  assert.equal(isSafeRedirectUri('https://claude.ai/api/mcp/auth_callback'), true);
  assert.equal(isSafeRedirectUri('http://127.0.0.1:43821/cb'), true);
  assert.equal(isSafeRedirectUri('cursor://anysphere.cursor-retrieval/oauth'), true);
  assert.equal(isSafeRedirectUri('javascript:alert(1)'), false);
  assert.equal(isSafeRedirectUri('data:text/html,hi'), false);
  assert.equal(isSafeRedirectUri('http://evil.example.com/cb'), false);

  const badReg = await handler(
    new Request(`${ORIGIN}/oauth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ redirect_uris: ['javascript:alert(1)'] }),
    }),
    TEST_ENV
  );
  assert.equal(badReg.status, 400);

  const okReg = await handler(
    new Request(`${ORIGIN}/oauth/register`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        client_name: 'Claude Web',
        redirect_uris: ['https://claude.ai/api/mcp/auth_callback'],
      }),
    }),
    TEST_ENV
  );
  assert.equal(okReg.status, 201);
  const regJson = (await okReg.json()) as { client_id: string };
  assert.ok(regJson.client_id.startsWith('ezw_client_'));
});

test('Full OAuth 2.1 + PKCE S256 flow -> Streamable HTTP /mcp initialize, tools/list (12 tools), tools/call', async () => {
  const userStore = new InMemoryDriveStore();
  const fakeNow = new Date('2027-01-02T00:00:00.000Z');
  userStore.snapshot = {
    version: 1,
    compacted_at: fakeNow.toISOString(),
    last_hlc: '0001798848000000-00001-devA',
    entities: {
      'transaction:t1': {
        entity_type: 'transaction',
        entity_id: 't1',
        hlc_timestamp: '0001798848000000-00001-devA',
        op_id: 'op1',
        deleted: false,
        data: {
          name: 'Salary',
          amount_minor: 15_000_000,
          direction: 'income',
          category_fk: 'salary',
          occurred_at: '2027-01-01T08:00:00.000Z',
        },
      },
      'transaction:t2': {
        entity_type: 'transaction',
        entity_id: 't2',
        hlc_timestamp: '0001798848000000-00002-devA',
        op_id: 'op2',
        deleted: false,
        data: {
          name: 'Coffee',
          amount_minor: 50_000,
          direction: 'expense',
          category_fk: 'coffee',
          occurred_at: '2027-01-02T00:00:00.000Z',
        },
      },
      'plugin_storage:ezwallet-core-tax::tx:t2': {
        entity_type: 'plugin_storage',
        entity_id: 'ezwallet-core-tax::tx:t2',
        hlc_timestamp: '0001798848000000-00003-devA',
        op_id: 'op3',
        deleted: false,
        data: {
          plugin_id: 'ezwallet-core-tax',
          storage_key: 'tx:t2',
          value_json: 'business_expense',
        },
      },
    },
  };

  const handler = createWorkerFetchHandler({
    createStore: ({ refreshToken }) => {
      assert.equal(refreshToken, 'google_rt_alice');
      return userStore;
    },
    fetchImpl: makeMockGoogleFetch('google_rt_alice', 'alice@example.com'),
    nowFn: () => fakeNow,
  });

  // 1) Unauthorized /mcp returns 401 with RFC 9728 WWW-Authenticate header
  const unauthRes = await handler(
    new Request(`${ORIGIN}/mcp`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ jsonrpc: '2.0', id: 1, method: 'tools/list' }),
    }),
    TEST_ENV
  );
  assert.equal(unauthRes.status, 401);
  assert.ok(
    unauthRes.headers.get('www-authenticate')?.includes('resource_metadata=')
  );

  // 2) /oauth/authorize -> redirect to Google
  const { verifier, challenge } = createPkcePair();
  const redirectUri = 'https://claude.ai/api/mcp/auth_callback';
  const authUrl = new URL(`${ORIGIN}/oauth/authorize`);
  authUrl.searchParams.set('response_type', 'code');
  authUrl.searchParams.set('client_id', 'ezw_client_abc');
  authUrl.searchParams.set('redirect_uri', redirectUri);
  authUrl.searchParams.set('code_challenge', challenge);
  authUrl.searchParams.set('code_challenge_method', 'S256');
  authUrl.searchParams.set('state', 'xyz_state');

  const authRes = await handler(new Request(authUrl.toString()), TEST_ENV);
  assert.equal(authRes.status, 302);
  const googleLoc = new URL(authRes.headers.get('location')!);
  assert.equal(googleLoc.hostname, 'accounts.google.com');
  const sealedState = googleLoc.searchParams.get('state')!;

  // 3) /oauth/google/callback -> redirect back to client with sealed auth code
  const cbRes = await handler(
    new Request(
      `${ORIGIN}/oauth/google/callback?code=g_code_123&state=${encodeURIComponent(sealedState)}`
    ),
    TEST_ENV
  );
  assert.equal(cbRes.status, 302);
  const clientLoc = new URL(cbRes.headers.get('location')!);
  assert.equal(clientLoc.origin + clientLoc.pathname, redirectUri);
  assert.equal(clientLoc.searchParams.get('state'), 'xyz_state');
  const authCode = clientLoc.searchParams.get('code')!;

  // 4) /oauth/token exchanges authorization_code + PKCE verifier
  const tokRes = await handler(
    new Request(`${ORIGIN}/oauth/token`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({
        grant_type: 'authorization_code',
        code: authCode,
        redirect_uri: redirectUri,
        code_verifier: verifier,
      }).toString(),
    }),
    TEST_ENV
  );
  assert.equal(tokRes.status, 200);
  const tokJson = (await tokRes.json()) as {
    access_token: string;
    refresh_token: string;
  };
  assert.ok(tokJson.access_token.startsWith('ezw1.'));
  assert.equal(tokRes.headers.get('cache-control'), 'no-store');

  // 5) /oauth/token refresh_token grant works
  const refreshRes = await handler(
    new Request(`${ORIGIN}/oauth/token`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        grant_type: 'refresh_token',
        refresh_token: tokJson.refresh_token,
      }),
    }),
    TEST_ENV
  );
  assert.equal(refreshRes.status, 200);
  const refreshJson = (await refreshRes.json()) as { access_token: string };
  assert.ok(refreshJson.access_token.startsWith('ezw1.'));

  const mcpHeaders = {
    Authorization: `Bearer ${refreshJson.access_token}`,
    'Content-Type': 'application/json',
    Accept: 'application/json, text/event-stream',
  };

  // 6) MCP initialize
  const initRes = await handler(
    new Request(`${ORIGIN}/mcp`, {
      method: 'POST',
      headers: mcpHeaders,
      body: JSON.stringify({
        jsonrpc: '2.0',
        id: 1,
        method: 'initialize',
        params: {
          protocolVersion: '2025-03-26',
          capabilities: {},
          clientInfo: { name: 'test-client', version: '1.0.0' },
        },
      }),
    }),
    TEST_ENV
  );
  assert.equal(initRes.status, 200);
  const initJson = (await initRes.json()) as {
    result: { serverInfo: { name: string } };
  };
  assert.equal(initJson.result.serverInfo.name, 'ezwallet-mcp');

  // 7) MCP tools/list returns all 12 tools
  const listRes = await handler(
    new Request(`${ORIGIN}/mcp`, {
      method: 'POST',
      headers: mcpHeaders,
      body: JSON.stringify({
        jsonrpc: '2.0',
        id: 2,
        method: 'tools/list',
        params: {},
      }),
    }),
    TEST_ENV
  );
  assert.equal(listRes.status, 200);
  const listJson = (await listRes.json()) as {
    result: { tools: Array<{ name: string }> };
  };
  const toolNames = listJson.result.tools.map((t) => t.name).sort();
  assert.equal(toolNames.length, 12);
  assert.ok(toolNames.includes('get_cashflow_forecast'));
  assert.ok(toolNames.includes('get_tax_deduction_summary'));

  // 8) MCP tools/call: get_spending_summary & get_tax_deduction_summary
  const callSumRes = await handler(
    new Request(`${ORIGIN}/mcp`, {
      method: 'POST',
      headers: mcpHeaders,
      body: JSON.stringify({
        jsonrpc: '2.0',
        id: 3,
        method: 'tools/call',
        params: {
          name: 'get_spending_summary',
          arguments: { period: 'month' },
        },
      }),
    }),
    TEST_ENV
  );
  assert.equal(callSumRes.status, 200);
  const callSumJson = (await callSumRes.json()) as {
    result: { content: Array<{ text: string }> };
  };
  const summary = JSON.parse(callSumJson.result.content[0].text) as Record<
    string,
    unknown
  >;
  assert.equal(summary.income, 15_000_000);
  assert.equal(summary.expense, 50_000);

  const callTaxRes = await handler(
    new Request(`${ORIGIN}/mcp`, {
      method: 'POST',
      headers: mcpHeaders,
      body: JSON.stringify({
        jsonrpc: '2.0',
        id: 4,
        method: 'tools/call',
        params: {
          name: 'get_tax_deduction_summary',
          arguments: { year: 2027 },
        },
      }),
    }),
    TEST_ENV
  );
  assert.equal(callTaxRes.status, 200);
  const callTaxJson = (await callTaxRes.json()) as {
    result: { content: Array<{ text: string }> };
  };
  const tax = JSON.parse(callTaxJson.result.content[0].text) as Record<
    string,
    unknown
  >;
  assert.equal(tax.total_business, 50_000);
  assert.equal(tax.estimated_pit_savings, 5_000);
});

test('/connect personal Bearer token fallback renders no-store HTML containing ezw1 token', async () => {
  const handler = createWorkerFetchHandler({
    fetchImpl: makeMockGoogleFetch('google_rt_bob', 'bob@example.com'),
  });

  const pageRes = await handler(new Request(`${ORIGIN}/connect`), TEST_ENV);
  assert.equal(pageRes.status, 200);
  assert.equal(pageRes.headers.get('cache-control'), 'no-store');

  const startRes = await handler(new Request(`${ORIGIN}/connect/start`), TEST_ENV);
  assert.equal(startRes.status, 302);
  const googleLoc = new URL(startRes.headers.get('location')!);
  const state = googleLoc.searchParams.get('state')!;

  const cbRes = await handler(
    new Request(
      `${ORIGIN}/oauth/google/callback?code=g_bob&state=${encodeURIComponent(state)}`
    ),
    TEST_ENV
  );
  assert.equal(cbRes.status, 200);
  assert.equal(cbRes.headers.get('cache-control'), 'no-store');
  const html = await cbRes.text();
  assert.ok(html.includes('bob@example.com'));
  assert.ok(html.includes('ezw1.'));
});
