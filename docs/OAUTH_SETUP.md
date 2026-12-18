# OAuth 2.0 & Google Drive Sync Setup (Phase 0)

Legacy full-DB Google Drive Sync (`sync-*.sqlite`) and Firebase Cloud Sync are disabled via `lib/v2_core/config/feature_flags.dart` (`kEnableLegacyCashewSync = false`, `kEnableLegacyFirebaseSync = false`).

To enable Phase 2 Google Drive Delta Sync (`/FinanceOS_Sync/`) on your own Google Cloud project:

1. **Enable Google Drive API** in Google Cloud Console (`drive.file` scope).
2. **Create OAuth Client IDs:**
   - **Web / Desktop Webview (`--dart-define=GOOGLE_WEB_CLIENT_ID=...`)**:
     - Authorized JavaScript origins: `http://localhost`, `http://localhost:8080` (and your production PWA domain if hosted).
     - Also update `<meta name="google-signin-client_id" content="YOUR_WEB_CLIENT_ID">` in `budget/web/index.html` when deploying Web/PWA.
   - **Android (`--dart-define=GOOGLE_ANDROID_CLIENT_ID=...`)**:
     - Package name: `com.sangditoive.ezwallet` (or your custom `applicationId`).
     - SHA-1 signing fingerprint (`cd budget/android && ./gradlew signingReport`).
   - **Desktop Native PKCE (optional if not using Webview)**:
     - `--dart-define=GOOGLE_DESKTOP_CLIENT_ID=...`
     - Loopback redirect URI: `http://127.0.0.1:43821/oauth2callback`
3. **Run with `--dart-define`**:
   ```bash
   flutter run -d chrome --dart-define=GOOGLE_WEB_CLIENT_ID=YOUR_CLIENT_ID.apps.googleusercontent.com
   ```
4. **7-Day Testing Mode Expiry**: If your OAuth Consent Screen is in `Testing` mode, refresh tokens expire after 7 days. The app automatically surfaces a 1-tap **Re-auth** action (`AuthController.reauthenticateOneTap()`) without losing local pending transactions or changelog ops.

5. **MCP Server (`mcp_server/`) Configuration (Phase 7)**:
   - Build first inside `finance_app/mcp_server`: `npm install && npm run build`.
   - Supply credentials via environment variables (never commit secrets):
     - `GOOGLE_ACCESS_TOKEN` **or** (`GOOGLE_REFRESH_TOKEN` + `GOOGLE_CLIENT_ID` [+ optional `GOOGLE_CLIENT_SECRET`]).
     - For local offline testing without Drive: set `FINANCEOS_LOCAL_SYNC_DIR` to a local sync folder path.
   - Example client config (`claude_desktop_config.json` / Gemini CLI / Antigravity):
     ```json
     {
       "mcpServers": {
         "financeos": {
           "command": "node",
           "args": ["<PATH_TO_REPO>/finance_app/mcp_server/dist/src/index.js"],
           "env": {
             "GOOGLE_CLIENT_ID": "YOUR_CLIENT_ID.apps.googleusercontent.com",
             "GOOGLE_REFRESH_TOKEN": "YOUR_REFRESH_TOKEN"
           }
         }
       }
     }
     ```
