import { execFile } from 'node:child_process';
import crypto from 'node:crypto';
import http from 'node:http';
import path from 'node:path';
import readline from 'node:readline/promises';
import { fileURLToPath } from 'node:url';

import {
  getDefaultCredentialsPath,
  readSavedMcpCredentials,
  saveMcpCredentials,
} from './config.js';
import { GoogleDriveClient } from './driveClient.js';

const SCOPES = ['https://www.googleapis.com/auth/drive.file'];
const DEFAULT_PORT = 43821;
const CALLBACK_PATH = '/oauth2callback';

function parseArg(flag: string): string | undefined {
  const prefix = `--${flag}=`;
  const match = process.argv.find((a) => a.startsWith(prefix));
  return match ? match.slice(prefix.length).trim() : undefined;
}

function generatePkce(): { verifier: string; challenge: string } {
  const verifier = crypto.randomBytes(32).toString('base64url');
  const challenge = crypto.createHash('sha256').update(verifier).digest('base64url');
  return { verifier, challenge };
}

function openBrowser(url: string): void {
  if (process.platform === 'win32') {
    const escaped = url.replace(/'/g, "''");
    execFile(
      'powershell',
      ['-NoProfile', '-Command', `Start-Process '${escaped}'`],
      () => {}
    );
  } else if (process.platform === 'darwin') {
    execFile('open', [url], () => {});
  } else {
    execFile('xdg-open', [url], () => {});
  }
}

async function promptIfMissing(
  label: string,
  initialValue: string | undefined,
  required: boolean
): Promise<string> {
  if (initialValue && initialValue.trim().length > 0) {
    return initialValue.trim();
  }
  const rl = readline.createInterface({
    input: process.stdin,
    output: process.stdout,
  });
  try {
    const answer = (await rl.question(label)).trim();
    if (required && !answer) {
      throw new Error(`Missing required input: ${label}`);
    }
    return answer;
  } finally {
    rl.close();
  }
}

async function waitForAuthCode(
  expectedState: string
): Promise<{ code: string; redirectUri: string }> {
  return new Promise((resolve, reject) => {
    const server = http.createServer((req, res) => {
      const reqUrl = new URL(req.url ?? '/', `http://127.0.0.1:${DEFAULT_PORT}`);
      if (reqUrl.pathname !== CALLBACK_PATH) {
        res.statusCode = 404;
        res.end('Not found');
        return;
      }

      const error = reqUrl.searchParams.get('error');
      const code = reqUrl.searchParams.get('code');
      const state = reqUrl.searchParams.get('state');

      res.setHeader('Content-Type', 'text/html; charset=utf-8');
      if (error || !code || state !== expectedState) {
        res.statusCode = 400;
        res.end(
          '<h3>EZwallet MCP Auth Failed</h3><p>You can close this tab and check the terminal.</p>'
        );
        clearTimeout(timer);
        server.close();
        reject(new Error(`OAuth error: ${error ?? 'invalid_state'}`));
        return;
      }

      res.statusCode = 200;
      res.end(
        '<h3>EZwallet MCP connected to Google Drive!</h3><p>You can close this browser tab.</p>'
      );
      clearTimeout(timer);
      server.close();
      resolve({
        code,
        redirectUri: `http://127.0.0.1:${DEFAULT_PORT}${CALLBACK_PATH}`,
      });
    });

    const timer = setTimeout(() => {
      server.close();
      reject(new Error('OAuth callback timed out after 3 minutes.'));
    }, 180_000);

    server.listen(DEFAULT_PORT, '127.0.0.1', () => {
      // Listening for loopback redirect
    });
  });
}

async function main(): Promise<void> {
  const saved = readSavedMcpCredentials();
  const clientId = await promptIfMissing(
    'Google Desktop OAuth Client ID: ',
    parseArg('client-id') ?? process.env.GOOGLE_CLIENT_ID ?? saved?.clientId,
    true
  );
  const clientSecret = await promptIfMissing(
    'Google Desktop OAuth Client Secret (Enter to skip if none): ',
    parseArg('client-secret') ?? process.env.GOOGLE_CLIENT_SECRET ?? saved?.clientSecret,
    false
  );

  const { verifier, challenge } = generatePkce();
  const state = crypto.randomBytes(16).toString('base64url');
  const redirectUri = `http://127.0.0.1:${DEFAULT_PORT}${CALLBACK_PATH}`;

  const authUrl = new URL('https://accounts.google.com/o/oauth2/v2/auth');
  authUrl.searchParams.set('client_id', clientId);
  authUrl.searchParams.set('redirect_uri', redirectUri);
  authUrl.searchParams.set('response_type', 'code');
  authUrl.searchParams.set('scope', SCOPES.join(' '));
  authUrl.searchParams.set('access_type', 'offline');
  authUrl.searchParams.set('prompt', 'consent');
  authUrl.searchParams.set('code_challenge', challenge);
  authUrl.searchParams.set('code_challenge_method', 'S256');
  authUrl.searchParams.set('state', state);

  console.log('\nOpening Google sign-in in your browser...');
  console.log(`If it does not open automatically, visit:\n${authUrl.toString()}\n`);

  const codePromise = waitForAuthCode(state);
  openBrowser(authUrl.toString());
  const { code } = await codePromise;

  const tokenParams = new URLSearchParams({
    grant_type: 'authorization_code',
    code,
    client_id: clientId,
    redirect_uri: redirectUri,
    code_verifier: verifier,
  });
  if (clientSecret) {
    tokenParams.set('client_secret', clientSecret);
  }

  const tokenRes = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: tokenParams.toString(),
  });
  if (!tokenRes.ok) {
    throw new Error(`Token exchange failed (${tokenRes.status}): ${await tokenRes.text()}`);
  }
  const tokenJson = (await tokenRes.json()) as {
    access_token?: string;
    refresh_token?: string;
  };
  const refreshToken = tokenJson.refresh_token ?? saved?.refreshToken;
  if (!refreshToken) {
    throw new Error('Google did not return a refresh_token. Revoke app access in Google Account and re-run.');
  }

  const savedPath = saveMcpCredentials({
    clientId,
    clientSecret: clientSecret || undefined,
    refreshToken,
  });
  console.log(`Saved credentials to: ${savedPath}`);

  const client = new GoogleDriveClient({
    accessToken: tokenJson.access_token,
    refreshToken,
    clientId,
    clientSecret: clientSecret || undefined,
  });
  const snap = await client.readLatestSnapshot();
  const changelog = await client.listChangelogFiles();
  console.log(
    `Drive check OK! Snapshot: ${snap ? 'found' : 'none yet'}, Changelog files: ${changelog.length}`
  );

  const serverEntry = path.resolve(
    path.dirname(fileURLToPath(import.meta.url)),
    'index.js'
  );
  console.log('\nAdd this to your AI client MCP config (Antigravity / Gemini CLI / Cursor / Claude Desktop):');
  console.log(
    JSON.stringify(
      {
        mcpServers: {
          'ezwallet-mcp': {
            command: 'node',
            args: [serverEntry],
          },
        },
      },
      null,
      2
    )
  );
  console.log(`\nCredentials path: ${getDefaultCredentialsPath()}`);
}

main().catch((err) => {
  console.error('Auth failed:', err instanceof Error ? err.message : err);
  process.exit(1);
});
