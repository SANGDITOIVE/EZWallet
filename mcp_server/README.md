# FinanceOS Minimal-Token MCP Server

TypeScript MCP server (`@modelcontextprotocol/sdk`) connecting Gemini CLI, Antigravity, Cursor, or Claude Desktop directly to your personal Google Drive `/FinanceOS_Sync/` folder.

## Features
- **Read-Through Consistency:** Reads `snapshots/latest_ledger.json` merged with all `changelog/*.json` deltas (HLC LWW) plus unconsumed `mcp_inbox/*.json` entries, with crash-window deduplication.
- **Minimal Token Footprint:** Computes sums, net expenses (`gross - refunds`, excluding internal transfers), burn rates, and top categories server-side, capping `get_spending_summary` strictly under **1.5 KB JSON** and limiting default queries to **20 items**.
- **6 Validated & Idempotent Tools (Zod):**
  - `add_expense` (`mode: "pending" | "direct"`, defaults `"pending"`, SHA-256 + 60s idempotency deduplication)
  - `query_transactions`
  - `get_spending_summary`
  - `list_pending_swipes`
  - `get_wallets_and_categories`
  - `search_budgets`

## Setup & Usage (1-Command Auth)
```bash
npm install
npm run build
npm test
npm run auth
```

`npm run auth` opens Google Sign-In once in your browser, saves your refresh token to `~/.ezwallet-mcp.json`, verifies `/FinanceOS_Sync/` on Google Drive, and prints the ready-to-paste `mcpServers` JSON snippet for Antigravity, Gemini CLI, Cursor, or Claude Desktop.

Or pass Google Drive credentials via environment variables:
```bash
GOOGLE_CLIENT_ID="your-client-id" \
GOOGLE_CLIENT_SECRET="your-client-secret" \
GOOGLE_REFRESH_TOKEN="your-refresh-token" \
node dist/src/index.js
```

Or run against a local filesystem sync mirror for offline testing:
```bash
FINANCEOS_LOCAL_SYNC_DIR="/path/to/FinanceOS_Sync" node dist/src/index.js
```
