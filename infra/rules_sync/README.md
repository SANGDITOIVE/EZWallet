# EZWallet Zero-DB Rules Sync Infrastructure

Thư mục này chứa toàn bộ mã nguồn sẵn sàng triển khai cho **Bước 4** (không cần database server):

1. `cloudflare-worker/` — Nhận `POST /v1/signals` (chỉ khung cấu trúc ẩn danh 0-PII), rate-limit theo ngày và đếm ngưỡng đồng thuận (`>= 5` thiết bị) trên Cloudflare KV, sau đó tự mở Issue vào repo private `ezwallet-rules`.
2. `scripts/validate_and_sign_rules.py` — Kiểm tra schema, chạy **ReDoS Guard** (< 5ms trên chuỗi nhiễu 2.000 ký tự) và sinh `rules_manifest.json` kèm `sha256`.
3. `github-actions/release-rules.yml` — Workflow CI đẩy `vn_bank_rules.json` + `rules_manifest.json` lên Cloudflare R2 CDN.

## Cách kích hoạt khi đã có tài khoản Cloudflare
1. Tạo KV namespace trên Cloudflare, dán ID vào `cloudflare-worker/wrangler.toml`, chạy `npx wrangler secret put GITHUB_TOKEN` và `npx wrangler secret put GITHUB_RULES_REPO`, sau đó `npx wrangler deploy`.
2. Tạo repo private `ezwallet-rules`, copy `assets/rules/vn_bank_rules.json`, `scripts/validate_and_sign_rules.py` và `github-actions/release-rules.yml` vào repo đó.
3. Khi build APK thương mại, truyền thêm 2 biến `--dart-define`:
   - `EZWALLET_RULES_MANIFEST_URL=<R2_PUBLIC_URL>/rules_manifest.json`
   - `EZWALLET_SIGNALS_ENDPOINT=<WORKER_URL>/v1/signals`
