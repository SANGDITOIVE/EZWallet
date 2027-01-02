import http from 'node:http';

import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import { SSEServerTransport } from '@modelcontextprotocol/sdk/server/sse.js';
import { StreamableHTTPServerTransport } from '@modelcontextprotocol/sdk/server/streamableHttp.js';

import { GoogleDriveClient, LocalFsDriveStore } from './driveClient.js';
import { registerFinanceTools } from './tools.js';
import type { DriveStore } from './types.js';
import { timingSafeEqualStr } from './workerCrypto.js';

const PORT = Number.parseInt(process.env.PORT ?? '8787', 10) || 8787;
const HOST = process.env.HOST?.trim() || '127.0.0.1';
const AUTH_TOKEN = process.env.MCP_AUTH_TOKEN?.trim() || '';

function createStore(): DriveStore {
  const localDir = process.env.FINANCEOS_LOCAL_SYNC_DIR?.trim();
  return localDir
    ? new LocalFsDriveStore(localDir)
    : GoogleDriveClient.fromEnv();
}

function createServerInstance(store: DriveStore): McpServer {
  const server = new McpServer({
    name: 'ezwallet-mcp',
    version: '1.1.0',
  });
  registerFinanceTools(server, store);
  return server;
}

function setCorsHeaders(res: http.ServerResponse): void {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, DELETE, OPTIONS');
  res.setHeader(
    'Access-Control-Allow-Headers',
    'Authorization, Content-Type, Accept, Mcp-Session-Id, Mcp-Protocol-Version'
  );
  res.setHeader('Access-Control-Expose-Headers', 'Mcp-Session-Id');
}

async function isAuthorized(req: http.IncomingMessage): Promise<boolean> {
  if (!AUTH_TOKEN) return true;
  const header = req.headers.authorization ?? '';
  const match = /^Bearer\s+(.+)$/i.exec(header.trim());
  if (!match) return false;
  return timingSafeEqualStr(match[1].trim(), AUTH_TOKEN);
}

async function readJsonBody(req: http.IncomingMessage): Promise<unknown> {
  const chunks: Buffer[] = [];
  for await (const chunk of req) {
    chunks.push(typeof chunk === 'string' ? Buffer.from(chunk) : chunk);
  }
  if (chunks.length === 0) return undefined;
  return JSON.parse(Buffer.concat(chunks).toString('utf8'));
}

async function main(): Promise<void> {
  const store = createStore();
  const sseSessions = new Map<string, SSEServerTransport>();

  const server = http.createServer(async (req, res) => {
    setCorsHeaders(res);

    if (req.method === 'OPTIONS') {
      res.writeHead(204);
      res.end();
      return;
    }

    const reqUrl = new URL(req.url ?? '/', `http://${HOST}:${PORT}`);

    if (reqUrl.pathname === '/health' && req.method === 'GET') {
      res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8' });
      res.end(
        JSON.stringify({
          ok: true,
          service: 'ezwallet-mcp',
          version: '1.1.0',
          transport: 'streamable-http+sse',
          tools: 12,
          authRequired: Boolean(AUTH_TOKEN),
        })
      );
      return;
    }

    if (!(await isAuthorized(req))) {
      res.writeHead(401, {
        'Content-Type': 'application/json; charset=utf-8',
        'WWW-Authenticate': 'Bearer realm="ezwallet-mcp"',
      });
      res.end(JSON.stringify({ error: 'unauthorized' }));
      return;
    }

    // Modern Streamable HTTP endpoint (stateless)
    if (reqUrl.pathname === '/mcp') {
      const mcpServer = createServerInstance(store);
      const transport = new StreamableHTTPServerTransport({
        sessionIdGenerator: undefined,
        enableJsonResponse: true,
      });
      res.on('close', () => {
        void transport.close();
        void mcpServer.close();
      });
      try {
        await mcpServer.connect(transport);
        const parsedBody =
          req.method === 'POST' ? await readJsonBody(req) : undefined;
        await transport.handleRequest(req, res, parsedBody);
      } catch (err) {
        if (!res.headersSent) {
          res.writeHead(500, {
            'Content-Type': 'application/json; charset=utf-8',
          });
          res.end(
            JSON.stringify({
              jsonrpc: '2.0',
              error: {
                code: -32603,
                message: err instanceof Error ? err.message : 'Internal error',
              },
              id: null,
            })
          );
        }
      }
      return;
    }

    // Legacy SSE endpoint
    if (reqUrl.pathname === '/sse' && req.method === 'GET') {
      const mcpServer = createServerInstance(store);
      const transport = new SSEServerTransport('/messages', res);
      sseSessions.set(transport.sessionId, transport);
      res.on('close', () => {
        sseSessions.delete(transport.sessionId);
        void mcpServer.close();
      });
      await mcpServer.connect(transport);
      return;
    }

    if (reqUrl.pathname === '/messages' && req.method === 'POST') {
      const sessionId = reqUrl.searchParams.get('sessionId') ?? '';
      const transport = sseSessions.get(sessionId);
      if (!transport) {
        res.writeHead(404, { 'Content-Type': 'application/json; charset=utf-8' });
        res.end(JSON.stringify({ error: 'session_not_found' }));
        return;
      }
      const parsedBody = await readJsonBody(req);
      await transport.handlePostMessage(req, res, parsedBody);
      return;
    }

    res.writeHead(404, { 'Content-Type': 'application/json; charset=utf-8' });
    res.end(JSON.stringify({ error: 'not_found' }));
  });

  server.listen(PORT, HOST, () => {
    console.log(`EZWallet MCP HTTP/SSE listening on http://${HOST}:${PORT}`);
    console.log(`  Streamable HTTP: http://${HOST}:${PORT}/mcp`);
    console.log(`  Legacy SSE:      http://${HOST}:${PORT}/sse`);
    console.log(`  Health:          http://${HOST}:${PORT}/health`);
    if (AUTH_TOKEN) {
      console.log('  Auth:            Bearer MCP_AUTH_TOKEN enabled');
    } else {
      console.log('  Auth:            disabled (bind to 127.0.0.1 for local use)');
    }
  });
}

main().catch((err) => {
  console.error('ezwallet-mcp HTTP server fatal error:', err);
  process.exit(1);
});
