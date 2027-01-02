import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import { WebStandardStreamableHTTPServerTransport } from '@modelcontextprotocol/sdk/server/webStandardStreamableHttp.js';

import { GoogleDriveClient } from './driveCore.js';
import { registerFinanceTools } from './tools.js';
import type { DriveStore } from './types.js';
import { decryptSealedToken } from './workerCrypto.js';
import {
  corsHeaders,
  handleAuthServerMetadata,
  handleConnectPage,
  handleConnectStart,
  handleDynamicClientRegistration,
  handleGoogleCallback,
  handleOAuthAuthorize,
  handleOAuthToken,
  handleProtectedResourceMetadata,
  isOAuthConfigured,
  renderLandingPage,
  type SealedBearerToken,
  type WorkerEnv,
} from './workerOAuth.js';

export const WORKER_SERVICE_NAME = 'ezwallet-mcp';
export const WORKER_VERSION = '1.1.0';
export const WORKER_TOOL_COUNT = 12;

export interface WorkerHandlerOptions {
  createStore?: (params: { refreshToken: string; env: WorkerEnv }) => DriveStore;
  fetchImpl?: typeof fetch;
  nowFn?: () => Date;
}

function attachCors(response: Response): Response {
  const headers = new Headers(response.headers);
  const cors = corsHeaders();
  cors.forEach((value, key) => {
    if (!headers.has(key)) headers.set(key, value);
  });
  return new Response(response.body, {
    status: response.status,
    statusText: response.statusText,
    headers,
  });
}

function unauthorizedMcpResponse(origin: string): Response {
  const headers = corsHeaders({
    'Content-Type': 'application/json; charset=utf-8',
    'WWW-Authenticate': `Bearer realm="${WORKER_SERVICE_NAME}", resource_metadata="${origin}/.well-known/oauth-protected-resource"`,
  });
  return new Response(
    JSON.stringify({
      error: 'unauthorized',
      message: 'Sign in with Google Drive via OAuth or /connect',
    }),
    { status: 401, headers }
  );
}

export function createWorkerFetchHandler(options: WorkerHandlerOptions = {}) {
  const createStore =
    options.createStore ??
    (({ refreshToken, env }) =>
      new GoogleDriveClient({
        refreshToken,
        clientId: env.GOOGLE_CLIENT_ID,
        clientSecret: env.GOOGLE_CLIENT_SECRET,
      }));
  const fetchImpl = options.fetchImpl ?? fetch;
  const nowFn = options.nowFn ?? (() => new Date());

  return async function fetch(
    request: Request,
    env: WorkerEnv = {}
  ): Promise<Response> {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: corsHeaders() });
    }

    const url = new URL(request.url);
    const { pathname, origin } = url;

    if (pathname === '/' && request.method === 'GET') {
      return renderLandingPage(origin, env);
    }

    if (pathname === '/health' && request.method === 'GET') {
      return new Response(
        JSON.stringify({
          ok: true,
          service: WORKER_SERVICE_NAME,
          version: WORKER_VERSION,
          transport: 'streamable-http',
          tools: WORKER_TOOL_COUNT,
          oauthConfigured: isOAuthConfigured(env),
        }),
        {
          status: 200,
          headers: corsHeaders({
            'Content-Type': 'application/json; charset=utf-8',
          }),
        }
      );
    }

    if (
      (pathname === '/.well-known/oauth-protected-resource' ||
        pathname === '/.well-known/oauth-protected-resource/mcp') &&
      request.method === 'GET'
    ) {
      return handleProtectedResourceMetadata(origin);
    }

    if (
      pathname === '/.well-known/oauth-authorization-server' &&
      request.method === 'GET'
    ) {
      return handleAuthServerMetadata(origin);
    }

    if (pathname === '/oauth/register') {
      return handleDynamicClientRegistration(request);
    }

    if (pathname === '/oauth/authorize' && request.method === 'GET') {
      return handleOAuthAuthorize(request, env);
    }

    if (pathname === '/oauth/google/callback' && request.method === 'GET') {
      return handleGoogleCallback(request, env, fetchImpl);
    }

    if (pathname === '/oauth/token') {
      return handleOAuthToken(request, env);
    }

    if (pathname === '/connect' && request.method === 'GET') {
      return handleConnectPage(origin, env);
    }

    if (pathname === '/connect/start' && request.method === 'GET') {
      return handleConnectStart(origin, env);
    }

    if (pathname === '/mcp') {
      const authHeader = request.headers.get('authorization') ?? '';
      const match = /^Bearer\s+(.+)$/i.exec(authHeader.trim());
      if (!match || !env.TOKEN_ENCRYPTION_KEY?.trim()) {
        return unauthorizedMcpResponse(origin);
      }

      const bearerPayload = await decryptSealedToken<SealedBearerToken>(
        match[1].trim(),
        env.TOKEN_ENCRYPTION_KEY,
        nowFn().getTime()
      );
      if (
        !bearerPayload ||
        bearerPayload.typ !== 'bearer' ||
        typeof bearerPayload.refreshToken !== 'string' ||
        !bearerPayload.refreshToken.trim()
      ) {
        return unauthorizedMcpResponse(origin);
      }

      // Fresh per-request isolation: never share McpServer or DriveStore across users
      const store = createStore({
        refreshToken: bearerPayload.refreshToken,
        env,
      });
      const server = new McpServer({
        name: WORKER_SERVICE_NAME,
        version: WORKER_VERSION,
      });
      registerFinanceTools(server, store, nowFn);

      const transport = new WebStandardStreamableHTTPServerTransport({
        sessionIdGenerator: undefined,
        enableJsonResponse: true,
      });

      try {
        await server.connect(transport);
        const mcpRes = await transport.handleRequest(request);
        return attachCors(mcpRes);
      } catch (err) {
        const message = err instanceof Error ? err.message : 'Internal MCP error';
        return new Response(
          JSON.stringify({
            jsonrpc: '2.0',
            error: { code: -32603, message },
            id: null,
          }),
          {
            status: 500,
            headers: corsHeaders({
              'Content-Type': 'application/json; charset=utf-8',
            }),
          }
        );
      }
    }

    return new Response(
      JSON.stringify({ error: 'not_found', path: pathname }),
      {
        status: 404,
        headers: corsHeaders({
          'Content-Type': 'application/json; charset=utf-8',
        }),
      }
    );
  };
}

export default {
  fetch: createWorkerFetchHandler(),
};
