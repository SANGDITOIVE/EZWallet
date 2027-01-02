import {
  base64UrlToBytes,
  decryptSealedToken,
  encryptSealedToken,
  randomBase64Url,
  verifyPkceS256,
} from './workerCrypto.js';

export interface WorkerEnv {
  GOOGLE_CLIENT_ID?: string;
  GOOGLE_CLIENT_SECRET?: string;
  TOKEN_ENCRYPTION_KEY?: string;
}

export interface SealedOAuthState extends Record<string, unknown> {
  typ: 'oauth_state';
  clientId: string;
  redirectUri: string;
  codeChallenge: string;
  state: string;
  scope: string;
  exp: number;
}

export interface SealedConnectState extends Record<string, unknown> {
  typ: 'connect_state';
  exp: number;
}

export interface SealedAuthCode extends Record<string, unknown> {
  typ: 'auth_code';
  refreshToken: string;
  email?: string;
  clientId: string;
  redirectUri: string;
  codeChallenge: string;
  exp: number;
}

export interface SealedBearerToken extends Record<string, unknown> {
  typ: 'bearer';
  refreshToken: string;
  email?: string;
  iat: number;
  exp?: number;
}

export interface SealedRefreshToken extends Record<string, unknown> {
  typ: 'refresh';
  refreshToken: string;
  email?: string;
  iat: number;
}

const GOOGLE_SCOPES = 'https://www.googleapis.com/auth/drive.file openid email';
const MCP_SCOPE = 'ezwallet:drive';
const ALLOWED_CUSTOM_SCHEMES = new Set([
  'cursor:',
  'claude:',
  'vscode:',
  'vscode-insiders:',
  'antigravity:',
  'ezwallet:',
]);

export function corsHeaders(extra?: Record<string, string>): Headers {
  const h = new Headers({
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, DELETE, OPTIONS',
    'Access-Control-Allow-Headers':
      'Authorization, Content-Type, Accept, Mcp-Session-Id, Mcp-Protocol-Version',
    'Access-Control-Expose-Headers': 'Mcp-Session-Id, WWW-Authenticate',
  });
  if (extra) {
    for (const [k, v] of Object.entries(extra)) {
      h.set(k, v);
    }
  }
  return h;
}

function jsonResponse(
  body: Record<string, unknown>,
  status = 200,
  extraHeaders?: Record<string, string>
): Response {
  const headers = corsHeaders({
    'Content-Type': 'application/json; charset=utf-8',
    ...extraHeaders,
  });
  return new Response(JSON.stringify(body), { status, headers });
}

function htmlResponse(
  html: string,
  status = 200,
  extraHeaders?: Record<string, string>
): Response {
  const headers = new Headers({
    'Content-Type': 'text/html; charset=utf-8',
    'X-Content-Type-Options': 'nosniff',
    'Referrer-Policy': 'no-referrer',
    ...extraHeaders,
  });
  return new Response(html, { status, headers });
}

function escapeHtml(raw: string): string {
  return raw
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

export function isOAuthConfigured(env: WorkerEnv): boolean {
  return Boolean(
    env.GOOGLE_CLIENT_ID?.trim() &&
      env.GOOGLE_CLIENT_SECRET?.trim() &&
      env.TOKEN_ENCRYPTION_KEY?.trim()
  );
}

export function isSafeRedirectUri(raw: string): boolean {
  if (!raw || typeof raw !== 'string') return false;
  let parsed: URL;
  try {
    parsed = new URL(raw);
  } catch {
    return false;
  }
  const proto = parsed.protocol.toLowerCase();
  if (proto === 'https:') return true;
  if (
    proto === 'http:' &&
    (parsed.hostname === 'localhost' || parsed.hostname === '127.0.0.1')
  ) {
    return true;
  }
  if (ALLOWED_CUSTOM_SCHEMES.has(proto)) return true;
  return false;
}

function extractEmailFromIdToken(idToken?: string): string | undefined {
  if (!idToken) return undefined;
  const parts = idToken.split('.');
  if (parts.length < 2) return undefined;
  try {
    const jsonBytes = base64UrlToBytes(parts[1]);
    const payload = JSON.parse(new TextDecoder().decode(jsonBytes)) as {
      email?: unknown;
    };
    return typeof payload.email === 'string' ? payload.email : undefined;
  } catch {
    return undefined;
  }
}

function buildGoogleAuthUrl(
  origin: string,
  env: WorkerEnv,
  sealedState: string
): string {
  const url = new URL('https://accounts.google.com/o/oauth2/v2/auth');
  url.searchParams.set('client_id', env.GOOGLE_CLIENT_ID!.trim());
  url.searchParams.set('redirect_uri', `${origin}/oauth/google/callback`);
  url.searchParams.set('response_type', 'code');
  url.searchParams.set('scope', GOOGLE_SCOPES);
  url.searchParams.set('access_type', 'offline');
  url.searchParams.set('prompt', 'consent');
  url.searchParams.set('state', sealedState);
  return url.toString();
}

function missingConfigResponse(): Response {
  return jsonResponse(
    {
      error: 'server_not_configured',
      message:
        'Missing Worker secrets: GOOGLE_CLIENT_ID, GOOGLE_CLIENT_SECRET, or TOKEN_ENCRYPTION_KEY.',
    },
    503
  );
}

export function handleProtectedResourceMetadata(origin: string): Response {
  return jsonResponse({
    resource: `${origin}/mcp`,
    authorization_servers: [origin],
    scopes_supported: [MCP_SCOPE],
    bearer_methods_supported: ['header'],
  });
}

export function handleAuthServerMetadata(origin: string): Response {
  return jsonResponse({
    issuer: origin,
    authorization_endpoint: `${origin}/oauth/authorize`,
    token_endpoint: `${origin}/oauth/token`,
    registration_endpoint: `${origin}/oauth/register`,
    response_types_supported: ['code'],
    grant_types_supported: ['authorization_code', 'refresh_token'],
    code_challenge_methods_supported: ['S256'],
    token_endpoint_auth_methods_supported: ['none', 'client_secret_post'],
    scopes_supported: [MCP_SCOPE],
  });
}

export async function handleDynamicClientRegistration(
  request: Request
): Promise<Response> {
  if (request.method !== 'POST') {
    return jsonResponse({ error: 'method_not_allowed' }, 405);
  }
  let body: Record<string, unknown>;
  try {
    body = (await request.json()) as Record<string, unknown>;
  } catch {
    return jsonResponse({ error: 'invalid_client_metadata', error_description: 'Invalid JSON body' }, 400);
  }

  const rawUris = body.redirect_uris;
  if (!Array.isArray(rawUris) || rawUris.length === 0) {
    return jsonResponse(
      { error: 'invalid_redirect_uri', error_description: 'redirect_uris must be a non-empty array' },
      400
    );
  }
  const redirectUris: string[] = [];
  for (const u of rawUris) {
    if (typeof u !== 'string' || !isSafeRedirectUri(u)) {
      return jsonResponse(
        { error: 'invalid_redirect_uri', error_description: `Unsafe redirect_uri: ${String(u)}` },
        400
      );
    }
    redirectUris.push(u);
  }

  const clientName =
    typeof body.client_name === 'string' && body.client_name.trim()
      ? body.client_name.trim().slice(0, 80)
      : 'EZWallet MCP Client';
  const clientId = `ezw_client_${randomBase64Url(12)}`;

  return jsonResponse(
    {
      client_id: clientId,
      client_name: clientName,
      redirect_uris: redirectUris,
      grant_types: ['authorization_code', 'refresh_token'],
      response_types: ['code'],
      token_endpoint_auth_method: 'none',
    },
    201
  );
}

export async function handleOAuthAuthorize(
  request: Request,
  env: WorkerEnv
): Promise<Response> {
  if (!isOAuthConfigured(env)) return missingConfigResponse();

  const url = new URL(request.url);
  const responseType = url.searchParams.get('response_type');
  const clientId = url.searchParams.get('client_id')?.trim() ?? '';
  const redirectUri = url.searchParams.get('redirect_uri')?.trim() ?? '';
  const codeChallenge = url.searchParams.get('code_challenge')?.trim() ?? '';
  const codeChallengeMethod =
    url.searchParams.get('code_challenge_method')?.trim() || 'S256';
  const state = url.searchParams.get('state') ?? '';
  const scope = url.searchParams.get('scope')?.trim() || MCP_SCOPE;

  if (responseType !== 'code') {
    return jsonResponse({ error: 'unsupported_response_type' }, 400);
  }
  if (!clientId) {
    return jsonResponse({ error: 'invalid_request', error_description: 'Missing client_id' }, 400);
  }
  if (!isSafeRedirectUri(redirectUri)) {
    return jsonResponse({ error: 'invalid_redirect_uri' }, 400);
  }
  if (!codeChallenge || codeChallengeMethod !== 'S256') {
    return jsonResponse(
      { error: 'invalid_request', error_description: 'PKCE S256 code_challenge is required' },
      400
    );
  }

  const sealedState = await encryptSealedToken<SealedOAuthState>(
    {
      typ: 'oauth_state',
      clientId,
      redirectUri,
      codeChallenge,
      state,
      scope,
      exp: Date.now() + 10 * 60_000,
    },
    env.TOKEN_ENCRYPTION_KEY!
  );

  return Response.redirect(buildGoogleAuthUrl(url.origin, env, sealedState), 302);
}

function renderShell(title: string, bodyHtml: string): string {
  return `<!doctype html>
<html lang="vi">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>${escapeHtml(title)}</title>
  <style>
    :root{color-scheme:light dark;--bg:#f6f6f7;--card:#fff;--fg:#111318;--muted:#5b6270;--border:#e2e5ea;--btn:#111318;--btnfg:#fff;}
    @media(prefers-color-scheme:dark){:root{--bg:#0d0f14;--card:#151821;--fg:#f2f4f8;--muted:#9aa3b2;--border:#262c3a;--btn:#f2f4f8;--btnfg:#0d0f14;}}
    *{box-sizing:border-box}
    body{margin:0;padding:24px 16px;font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,sans-serif;background:var(--bg);color:var(--fg);display:flex;justify-content:center}
    main{width:100%;max-width:520px;background:var(--card);border:1px solid var(--border);border-radius:16px;padding:24px}
    h1{margin:0 0 8px;font-size:20px;letter-spacing:-.02em}
    p{margin:0 0 16px;font-size:14px;line-height:1.5;color:var(--muted)}
    .btn{display:inline-flex;align-items:center;justify-content:center;gap:8px;padding:10px 16px;border-radius:10px;border:1px solid var(--border);background:var(--btn);color:var(--btnfg);text-decoration:none;font-weight:600;font-size:14px;cursor:pointer}
    .btn.secondary{background:transparent;color:var(--fg)}
    pre,code{font-family:ui-monospace,SFMono-Regular,Menlo,Consolas,monospace;font-size:12px}
    pre{margin:0 0 12px;padding:12px;border-radius:10px;border:1px solid var(--border);background:var(--bg);overflow-x:auto;white-space:pre-wrap;word-break:break-all}
    .row{display:flex;gap:8px;flex-wrap:wrap;margin-top:8px}
    .badge{display:inline-block;padding:4px 10px;border-radius:999px;border:1px solid var(--border);font-size:12px;font-weight:600;margin-bottom:12px}
  </style>
</head>
<body><main>${bodyHtml}</main></body>
</html>`;
}

export function handleConnectPage(origin: string, env: WorkerEnv): Response {
  const configured = isOAuthConfigured(env);
  const mcpUrl = `${origin}/mcp`;
  const body = configured
    ? `<h1>EZWallet Remote MCP</h1>
<p>Cấp Bearer Token cá nhân cho AI client chưa hỗ trợ OAuth tự động. Token chỉ được mã hóa trong URL/header của bạn, server không lưu trữ dữ liệu hay mật khẩu.</p>
<p>Endpoint: <code>${escapeHtml(mcpUrl)}</code></p>
<a class="btn" href="/connect/start">Đăng nhập Google Drive</a>`
    : `<h1>EZWallet Remote MCP</h1>
<p>Server chưa được cấu hình Google OAuth secrets (<code>GOOGLE_CLIENT_ID</code>, <code>GOOGLE_CLIENT_SECRET</code>, <code>TOKEN_ENCRYPTION_KEY</code>).</p>
<p>Callback URL để đăng ký trong Google Cloud Console:</p>
<pre>${escapeHtml(`${origin}/oauth/google/callback`)}</pre>`;
  return htmlResponse(renderShell('EZWallet MCP Connect', body), configured ? 200 : 503, {
    'Cache-Control': 'no-store',
    Pragma: 'no-cache',
  });
}

export async function handleConnectStart(
  origin: string,
  env: WorkerEnv
): Promise<Response> {
  if (!isOAuthConfigured(env)) return missingConfigResponse();
  const sealedState = await encryptSealedToken<SealedConnectState>(
    {
      typ: 'connect_state',
      exp: Date.now() + 10 * 60_000,
    },
    env.TOKEN_ENCRYPTION_KEY!
  );
  return Response.redirect(buildGoogleAuthUrl(origin, env, sealedState), 302);
}

export async function handleGoogleCallback(
  request: Request,
  env: WorkerEnv,
  fetchImpl: typeof fetch = fetch
): Promise<Response> {
  if (!isOAuthConfigured(env)) return missingConfigResponse();

  const url = new URL(request.url);
  const error = url.searchParams.get('error');
  const code = url.searchParams.get('code')?.trim() ?? '';
  const stateToken = url.searchParams.get('state')?.trim() ?? '';

  if (error) {
    return htmlResponse(
      renderShell(
        'Đăng nhập thất bại',
        `<h1>Đăng nhập Google thất bại</h1><p>${escapeHtml(error)}</p><a class="btn secondary" href="/connect">Thử lại</a>`
      ),
      400,
      { 'Cache-Control': 'no-store' }
    );
  }
  if (!code || !stateToken) {
    return htmlResponse(
      renderShell('Thiếu tham số', '<h1>Thiếu mã xác thực</h1><p>Vui lòng thử lại từ ứng dụng AI hoặc trang /connect.</p>'),
      400,
      { 'Cache-Control': 'no-store' }
    );
  }

  const statePayload = await decryptSealedToken<SealedOAuthState | SealedConnectState>(
    stateToken,
    env.TOKEN_ENCRYPTION_KEY!
  );
  if (!statePayload || (statePayload.typ !== 'oauth_state' && statePayload.typ !== 'connect_state')) {
    return htmlResponse(
      renderShell('Phiên hết hạn', '<h1>Phiên đăng nhập không hợp lệ hoặc đã hết hạn</h1><a class="btn secondary" href="/connect">Thử lại</a>'),
      400,
      { 'Cache-Control': 'no-store' }
    );
  }

  const tokenParams = new URLSearchParams({
    grant_type: 'authorization_code',
    code,
    client_id: env.GOOGLE_CLIENT_ID!.trim(),
    client_secret: env.GOOGLE_CLIENT_SECRET!.trim(),
    redirect_uri: `${url.origin}/oauth/google/callback`,
  });
  const tokenRes = await fetchImpl('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: tokenParams.toString(),
  });
  if (!tokenRes.ok) {
    return htmlResponse(
      renderShell(
        'Lỗi OAuth',
        `<h1>Không thể đổi mã Google OAuth</h1><p>HTTP ${tokenRes.status}. Kiểm tra Redirect URI và Client Secret.</p>`
      ),
      502,
      { 'Cache-Control': 'no-store' }
    );
  }

  const tokenJson = (await tokenRes.json()) as {
    refresh_token?: string;
    id_token?: string;
  };
  if (!tokenJson.refresh_token) {
    return htmlResponse(
      renderShell(
        'Thiếu Refresh Token',
        '<h1>Google chưa trả về Refresh Token</h1><p>Hãy vào Tài khoản Google → Quyền truy cập bên thứ ba → thu hồi EZWallet rồi đăng nhập lại.</p><a class="btn secondary" href="/connect">Thử lại</a>'
      ),
      400,
      { 'Cache-Control': 'no-store' }
    );
  }

  const email = extractEmailFromIdToken(tokenJson.id_token);

  if (statePayload.typ === 'oauth_state') {
    const sealedCode = await encryptSealedToken<SealedAuthCode>(
      {
        typ: 'auth_code',
        refreshToken: tokenJson.refresh_token,
        email,
        clientId: statePayload.clientId,
        redirectUri: statePayload.redirectUri,
        codeChallenge: statePayload.codeChallenge,
        exp: Date.now() + 5 * 60_000,
      },
      env.TOKEN_ENCRYPTION_KEY!
    );
    const dest = new URL(statePayload.redirectUri);
    dest.searchParams.set('code', sealedCode);
    if (statePayload.state) {
      dest.searchParams.set('state', statePayload.state);
    }
    return Response.redirect(dest.toString(), 302);
  }

  // Personal Bearer token fallback (/connect)
  const bearerToken = await encryptSealedToken<SealedBearerToken>(
    {
      typ: 'bearer',
      refreshToken: tokenJson.refresh_token,
      email,
      iat: Date.now(),
    },
    env.TOKEN_ENCRYPTION_KEY!
  );
  const configSnippet = JSON.stringify(
    {
      mcpServers: {
        ezwallet: {
          url: `${url.origin}/mcp`,
          headers: {
            Authorization: `Bearer ${bearerToken}`,
          },
        },
      },
    },
    null,
    2
  );

  const html = renderShell(
    'EZWallet Token Ready',
    `<span class="badge">${escapeHtml(email ?? 'Google Drive Connected')}</span>
<h1>Bearer Token đã sẵn sàng</h1>
<p>Giữ bí mật mã này. Server không lưu token — bạn có thể thu hồi bất kỳ lúc nào trong Tài khoản Google.</p>
<pre id="tok">${escapeHtml(bearerToken)}</pre>
<div class="row">
  <button class="btn" type="button" onclick="navigator.clipboard.writeText(document.getElementById('tok').textContent);this.textContent='Đã sao chép'">Sao chép Token</button>
  <button class="btn secondary" type="button" onclick="navigator.clipboard.writeText(document.getElementById('cfg').textContent);this.textContent='Đã sao chép JSON'">Sao chép JSON</button>
</div>
<p style="margin-top:16px">Cấu hình Remote MCP:</p>
<pre id="cfg">${escapeHtml(configSnippet)}</pre>`
  );
  return htmlResponse(html, 200, {
    'Cache-Control': 'no-store',
    Pragma: 'no-cache',
  });
}

async function parseTokenRequestBody(
  request: Request
): Promise<Record<string, string>> {
  const ct = request.headers.get('content-type')?.toLowerCase() ?? '';
  if (ct.includes('application/json')) {
    const raw = (await request.json()) as Record<string, unknown>;
    const out: Record<string, string> = {};
    for (const [k, v] of Object.entries(raw ?? {})) {
      if (typeof v === 'string') out[k] = v;
    }
    return out;
  }
  const txt = await request.text();
  const params = new URLSearchParams(txt);
  const out: Record<string, string> = {};
  for (const [k, v] of params.entries()) {
    out[k] = v;
  }
  return out;
}

export async function handleOAuthToken(
  request: Request,
  env: WorkerEnv
): Promise<Response> {
  if (request.method !== 'POST') {
    return jsonResponse({ error: 'method_not_allowed' }, 405);
  }
  if (!isOAuthConfigured(env)) return missingConfigResponse();

  let body: Record<string, string>;
  try {
    body = await parseTokenRequestBody(request);
  } catch {
    return jsonResponse({ error: 'invalid_request' }, 400);
  }

  const grantType = body.grant_type;
  const noStoreHeaders = { 'Cache-Control': 'no-store', Pragma: 'no-cache' };

  if (grantType === 'authorization_code') {
    const code = body.code?.trim() ?? '';
    const redirectUri = body.redirect_uri?.trim() ?? '';
    const codeVerifier = body.code_verifier?.trim() ?? '';
    if (!code || !codeVerifier) {
      return jsonResponse({ error: 'invalid_request' }, 400, noStoreHeaders);
    }

    const decoded = await decryptSealedToken<SealedAuthCode>(
      code,
      env.TOKEN_ENCRYPTION_KEY!
    );
    if (!decoded || decoded.typ !== 'auth_code') {
      return jsonResponse({ error: 'invalid_grant' }, 400, noStoreHeaders);
    }
    if (redirectUri && redirectUri !== decoded.redirectUri) {
      return jsonResponse({ error: 'invalid_grant', error_description: 'redirect_uri mismatch' }, 400, noStoreHeaders);
    }
    const pkceOk = await verifyPkceS256(codeVerifier, decoded.codeChallenge);
    if (!pkceOk) {
      return jsonResponse({ error: 'invalid_grant', error_description: 'PKCE verification failed' }, 400, noStoreHeaders);
    }

    const now = Date.now();
    const [accessToken, refreshToken] = await Promise.all([
      encryptSealedToken<SealedBearerToken>(
        {
          typ: 'bearer',
          refreshToken: decoded.refreshToken,
          email: decoded.email,
          iat: now,
          exp: now + 3600_000,
        },
        env.TOKEN_ENCRYPTION_KEY!
      ),
      encryptSealedToken<SealedRefreshToken>(
        {
          typ: 'refresh',
          refreshToken: decoded.refreshToken,
          email: decoded.email,
          iat: now,
        },
        env.TOKEN_ENCRYPTION_KEY!
      ),
    ]);

    return jsonResponse(
      {
        access_token: accessToken,
        token_type: 'Bearer',
        expires_in: 3600,
        refresh_token: refreshToken,
        scope: MCP_SCOPE,
      },
      200,
      noStoreHeaders
    );
  }

  if (grantType === 'refresh_token') {
    const incomingRefresh = body.refresh_token?.trim() ?? '';
    if (!incomingRefresh) {
      return jsonResponse({ error: 'invalid_request' }, 400, noStoreHeaders);
    }
    const decoded = await decryptSealedToken<SealedRefreshToken>(
      incomingRefresh,
      env.TOKEN_ENCRYPTION_KEY!
    );
    if (!decoded || decoded.typ !== 'refresh') {
      return jsonResponse({ error: 'invalid_grant' }, 400, noStoreHeaders);
    }

    const now = Date.now();
    const [accessToken, rotatedRefresh] = await Promise.all([
      encryptSealedToken<SealedBearerToken>(
        {
          typ: 'bearer',
          refreshToken: decoded.refreshToken,
          email: decoded.email,
          iat: now,
          exp: now + 3600_000,
        },
        env.TOKEN_ENCRYPTION_KEY!
      ),
      encryptSealedToken<SealedRefreshToken>(
        {
          typ: 'refresh',
          refreshToken: decoded.refreshToken,
          email: decoded.email,
          iat: now,
        },
        env.TOKEN_ENCRYPTION_KEY!
      ),
    ]);

    return jsonResponse(
      {
        access_token: accessToken,
        token_type: 'Bearer',
        expires_in: 3600,
        refresh_token: rotatedRefresh,
        scope: MCP_SCOPE,
      },
      200,
      noStoreHeaders
    );
  }

  return jsonResponse({ error: 'unsupported_grant_type' }, 400, noStoreHeaders);
}

export function renderLandingPage(origin: string, env: WorkerEnv): Response {
  const configured = isOAuthConfigured(env);
  const mcpUrl = `${origin}/mcp`;
  const html = renderShell(
    'EZWallet Remote MCP',
    `<span class="badge">${configured ? 'OAuth Ready · 12 Tools' : 'Setup Needed'}</span>
<h1>EZWallet Remote MCP</h1>
<p>Server MCP stateless chạy trên Cloudflare Workers. Mỗi người dùng tự kết nối Google Drive riêng qua OAuth 2.1.</p>
<pre>${escapeHtml(mcpUrl)}</pre>
<div class="row">
  <a class="btn" href="/connect">Lấy Token dự phòng</a>
  <a class="btn secondary" href="/health">Health JSON</a>
</div>`
  );
  return htmlResponse(html, 200);
}
