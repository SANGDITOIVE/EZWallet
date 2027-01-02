# EZWallet MCP Server (Local stdio, Self-Hosted HTTP/SSE, Multi-User Cloudflare Workers)

TypeScript MCP server (`@modelcontextprotocol/sdk`) connecting **Gemini, Claude, ChatGPT, Antigravity, Cursor, and Gemini CLI** directly to each user's Google Drive `/FinanceOS_Sync/` folder.

## 12 Tools
- `get_spending_summary` — server-side VND aggregation (`<1.5KB JSON`)
- `query_transactions` — ledger query (default 20, max 50)
- `get_subscriptions_audit` — recurring cadence, monthly/annual burn, price creep
- `search_budgets` — remaining VND, % used, daily burn rate
- `get_wallets_and_categories` — compact `{id, name}` pairs
- `list_pending_swipes` — pending swipe inbox items
- `add_expense` — writes via Drive `mcp_inbox` (defaults to `pending`, idempotent 60s)
- `get_stock_portfolio` — securities holdings, weighted avg cost, realized P&L
- `list_plugins_state` — installed plugins & active icon/font packs
- `export_ai_context_markdown` — compact Markdown context pack
- `get_cashflow_forecast` — 7–90 day projection + synced custom events + deficit detection
- `get_tax_deduction_summary` — tax/reimbursable/freelance tagged transactions + PIT savings estimate

## Mode 1: Cloudflare Workers Remote MCP (Free, Multi-User, Stateless)
Runs Streamable HTTP (`/mcp`) with zero database and zero stored user data.
- **Dual-Auth:** Standard MCP OAuth 2.1 + DCR + PKCE S256 (Google Sign-In) **plus** `/connect` Personal Bearer Token fallback.
- **AES-256-GCM sealed tokens** encrypted with `TOKEN_ENCRYPTION_KEY`.
- **Same GCP Project:** Create a **Web Application** OAuth 2.0 Client in the **same Google Cloud Project** as EZWallet Android so the `drive.file` scope can access `/FinanceOS_Sync/`.
  - Authorized redirect URI: `https://<your-worker>.workers.dev/oauth/google/callback`

```bash
npm install
npx wrangler login
npx wrangler secret put GOOGLE_CLIENT_ID
npx wrangler secret put GOOGLE_CLIENT_SECRET
npx wrangler secret put TOKEN_ENCRYPTION_KEY
npm run worker:deploy
```

Test locally:
```bash
npm run worker:dev
```

## Mode 2: Local Self-Hosted HTTP + Legacy SSE
Supports both Streamable HTTP (`/mcp`) and legacy SSE (`/sse` + `/messages`).
```bash
npm run build
PORT=8787 MCP_AUTH_TOKEN="optional-secret" npm run start:http
```

## Mode 3: Local Desktop `stdio`
```bash
npm install
npm run build
npm run auth
```
Paste the printed `mcpServers` JSON into Claude Desktop, Cursor, Antigravity, or Gemini CLI.

For offline testing against a local sync mirror:
```bash
FINANCEOS_LOCAL_SYNC_DIR="/path/to/FinanceOS_Sync" npm start
```
