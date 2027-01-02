# EZWallet Zero-DB Rules Sync Infrastructure (Cloudflare Worker + KV)

Kiến trúc gọn nhẹ **Phương án 1**: chỉ dùng **1 Cloudflare Worker + 1 KV namespace** (không cần R2, không cần thẻ ngân hàng, không cần repo GitHub thứ hai hay 5 secrets).

## Các thành phần

1. `cloudflare-worker/` (`ezwallet-rules-signals`)
   - `GET /health` — Kiểm tra trạng thái Worker.
   - `GET /v1/rules/manifest` — Trả về `rules:manifest` JSON từ KV (cache 1h trên Cloudflare Edge).
   - `GET /v1/rules` — Trả về `rules:pack` (`vn_bank_rules.json`) từ KV (cache 1h trên Cloudflare Edge).
   - `POST /v1/signals` — Nhận khung cấu trúc ẩn danh 0-PII, kiểm tra schema + lớp chặn PII (`\d{4,}` -> 422), giới hạn 5 lần/ngày/thiết bị (`ephemeralBucket` xoay vòng theo ngày), đếm ngưỡng đồng thuận (`>= 5` thiết bị) trên KV. Khi đạt ngưỡng, Worker tự lưu ứng viên vào KV ở key `candidate:<patternHash>` (TTL 180 ngày). *(Tùy chọn mở rộng sau: nếu gắn `GITHUB_TOKEN` và `GITHUB_RULES_REPO`, Worker sẽ tự mở GitHub Issue).*
2. `scripts/validate_and_sign_rules.py` — Kiểm tra schema, chạy **ReDoS Guard** (< 5ms trên chuỗi nhiễu 2.000 ký tự) và sinh `rules_manifest.json` kèm `sha256` theo **raw bytes** (an toàn trên cả Windows CRLF và Linux LF).
3. `scripts/publish_rules_to_kv.ps1` — Validate rule, đẩy `rules:pack` + `rules:manifest` lên Cloudflare KV (`--remote`) và tự xác minh SHA-256 trên URL live.
4. `github-actions/release-rules.yml` — Giữ lại làm tài liệu tham khảo nếu sau này muốn nâng cấp sang R2 CDN.

## Vận hành thường ngày

### Phát hành bản rule mới lên KV
```powershell
.\infra\rules_sync\scripts\publish_rules_to_kv.ps1 -WorkerBaseUrl "https://ezwallet-rules-signals.<subdomain>.workers.dev"
```

### Xem các mẫu thông báo mới đã đủ ngưỡng 5 thiết bị
```powershell
Push-Location .\infra\rules_sync\cloudflare-worker
..\..\..\mcp_server\node_modules\.bin\wrangler.cmd kv key list --binding RULES_QUORUM_KV --prefix "candidate:" --remote
Pop-Location
```

Đọc chi tiết 1 ứng viên:
```powershell
..\..\..\mcp_server\node_modules\.bin\wrangler.cmd kv key get --binding RULES_QUORUM_KV --remote "candidate:<patternHash>"
```

## Cấu hình phía app (gitignored)

Tạo `budget/oauth_defines.json` (đã nằm trong `.gitignore`, **không commit**):
```json
{
  "EZWALLET_RULES_MANIFEST_URL": "https://ezwallet-rules-signals.<subdomain>.workers.dev/v1/rules/manifest",
  "EZWALLET_SIGNALS_ENDPOINT": "https://ezwallet-rules-signals.<subdomain>.workers.dev/v1/signals"
}
```
Script `budget/scripts/build_release_apk.ps1` sẽ tự đọc file này qua `--dart-define-from-file`.
