# PLUGIN_DESIGN_GUIDE.md — Chuẩn Giao Diện & Hợp Đồng Plugin EZWallet (v1)

> **Nguồn chân lý duy nhất (Single Source of Truth)** cho mọi giao diện và hành vi của hệ thống Plugin trên EZWallet.
> Bắt buộc đọc và tuân thủ trước khi tạo mới hoặc sửa bất kỳ plugin HTML/CSS/JS hay màn hình Host Plugin nào (`PluginsHubPage`, `PluginWebViewPage`, `plugin_theme_bridge.dart`, `PluginSandboxWebView.kt`).
>
> **Tham chiếu gốc:**
> - Theme Pro của app: [`lib/core/theme/pro_tokens.dart`](lib/core/theme/pro_tokens.dart) & [`DESIGN_TOKENS.md`](DESIGN_TOKENS.md)
> - Theme Classic của app: [`lib/v2_core/theme/app_theme_tokens.dart`](lib/v2_core/theme/app_theme_tokens.dart)
> - Bộ bơm theme 2 lớp: [`lib/v2_features/plugins/services/plugin_theme_bridge.dart`](lib/v2_features/plugins/services/plugin_theme_bridge.dart)

---

## 1. Kiến trúc đồng bộ Theme 2 lớp (Host Injection)

WebView của plugin **không tự đoán màu** và **không tự định nghĩa palette sáng/tối**. Trước khi frame đầu tiên được vẽ, Android Host (`PluginSandboxWebView.kt`) tự động:

1. Đặt màu nền native của `FrameLayout` và `WebView` bằng `bgColorArgb` (`bgBase.value`) → **không chớp trắng** khi mở plugin.
2. Bơm `<style id="ezwallet-host-theme">...</style>` vào ngay đầu `<head>` của phản hồi HTML (từ `shouldInterceptRequest`) → **0ms FOUC** trên mọi phiên bản Android System WebView.

CSS được bơm gồm 2 lớp:

### Lớp 1 — Biến CSS ngữ nghĩa (`--ez-*`)

Tự động ánh xạ từ 4 biến thể **Pro** (`okxDark`, `okxLight`, `pocketLight`, `pocketDark`) hoặc **Classic** (`AppThemeTokens` / `ColorScheme`):

| Nhóm | Biến CSS | Ý nghĩa |
|---|---|---|
| Nền | `--ez-bg`, `--ez-bg-elevated`, `--ez-bg-elevated-2` | Nền gốc trang, track chìm (segmented/input), nền sheet/modal |
| Bề mặt | `--ez-surface`, `--ez-surface-high`, `--ez-surface-pressed` | Nền thẻ chuẩn, đỉnh gradient 160°, nền nhấn |
| Viền | `--ez-border`, `--ez-border-strong`, `--ez-border-glow` | Viền mảnh `1px`/`0.75px`, viền nhấn, highlight cạnh trên |
| Chữ | `--ez-text`, `--ez-text-2`, `--ez-text-3`, `--ez-text-on-accent` | Chữ chính, chữ phụ, metadata nhỏ, chữ trên nút chính |
| Accent & Brand | `--ez-accent`, `--ez-accent-soft`, `--ez-brand`, `--ez-brand-text`, `--ez-brand-soft` | Tương phản cao OKX / Electric Lime hoặc accent Classic |
| Pill | `--ez-pill-bg`, `--ez-pill-fg`, `--ez-pill-border` | Nút pill chính, chip chọn/chưa chọn |
| Ngữ nghĩa | `--ez-income`, `--ez-income-soft`, `--ez-expense`, `--ez-expense-soft`, `--ez-warning`, `--ez-warning-soft`, `--ez-info`, `--ez-info-soft` | Tăng/giảm, lãi/lỗ, cảnh báo, thông tin (đạt WCAG >= 4.5:1) |
| Hình học & Chiều sâu | `--ez-radius-card`, `--ez-radius-sm`, `--ez-shadow-ambient`, `--ez-shadow-key`, `--ez-grad-card`, `--ez-grad-hero` | Bo góc đồng bộ Pro/Pocket Glass, bóng 2 lớp, gradient 160° |

### Lớp 2 — Bộ class UI cơ sở (`.ez-*`)

Mọi plugin nên dựng layout bằng các class có sẵn thay vì tự viết lại CSS khung:

- **Khung & Bề mặt:** `.ez-page`, `.ez-hero`, `.ez-card`, `.ez-list`, `.ez-row`, `.ez-section-title`, `.ez-divider`, `.ez-empty`, `.ez-notice`, `.ez-notice.is-warn`
- **Số liệu & Ngữ nghĩa:** `.ez-num` (`tabular-nums`), `.ez-badge`, `.ez-badge-up`, `.ez-badge-down`, `.ez-badge-muted`, `.ez-dot`
- **Tương tác:** `.ez-btn`, `.ez-btn-primary`, `.ez-btn-ghost`, `.ez-btn-danger`, `.ez-segmented`, `.ez-seg-btn`, `.ez-pill`, `.ez-pill.is-active`, `.ez-input`
- **Hộp thoại cục bộ:** `.ez-modal-backdrop`, `.ez-modal`

Khi JS gọi `window.ezwallet.invoke('context.get', {})` (cần quyền `theme.read`), Host trả về:
```json
{
  "pluginId": "...",
  "version": "1.1.0",
  "isDark": true,
  "themeMode": "dark",
  "isPro": true,
  "proStyle": "okx",
  "tokens": { "bgBase": "#000000", "surface": "#141416", "..." : "..." }
}
```
> **Lưu ý:** Không cần `body.dark` hay bảng màu dự phòng hardcode khi plugin chạy trong Host EZWallet v5.22+. Nếu plugin muốn xem trước độc lập ngoài trình duyệt máy tính, vẫn KHÔNG được để màu hardcode ghi đè `--ez-*` của Host.

---

## 2. Luật chống "giao diện AI" (Anti-AI-Slop — BẮT BUỘC)

### Cấm tuyệt đối
1. **Cấm hardcode màu hex** cho nền, thẻ, viền, chữ, nút, badge (`#2563eb`, `#eff6ff`, `#182028`...). Mọi màu phải lấy từ `--ez-*`.
2. **Cấm emoji** trong tiêu đề, nhãn nút, tab, trạng thái, danh sách (ví dụ `🚀`, `🪙`, `✅`, `⚠️`, `🔒`). Dùng **SVG đơn sắc** (`stroke="currentColor"`, `stroke-width="1.85"`, `fill="none"`) hoặc mã ticker gọn (`BTC`, `ETH`).
3. **Cấm gradient lòe loẹt** (tím–xanh cyan, cầu vồng, neon glow). Chỉ dùng `--ez-grad-hero` và `--ez-grad-card` do Host cấp.
4. **Cấm đổ bóng nặng trên từng dòng danh sách.** Danh sách nhiều mục phải phẳng, phân cách bằng đường kẻ mảnh `0.75px` (`--ez-border`).
5. **Cấm nhồi thông số kỹ thuật** (origin URL, hash, `pluginId`, số tên miền, badge "Giai đoạn 1") lên màn hình chính hoặc AppBar của plugin. Thông tin kỹ thuật nằm trong menu `⋮ → Thông tin & Quyền`.
6. **Cấm copy kiểu quảng cáo / dài dòng.** Nhãn nút ngắn gọn 1–3 từ; mô tả tối đa 1–2 dòng súc tích, tiếng Việt tự nhiên.

### Bắt buộc
1. **Chữ số tài chính** (giá tiền, phần trăm, số đếm): luôn gắn class `.ez-num` (`font-variant-numeric: tabular-nums`) để không nhảy cột.
2. **Nút hành động chính (CTA):** dùng `.ez-btn-primary` (tương phản cao `--ez-pill-bg` / `--ez-pill-fg`, bo pill hoặc `var(--ez-radius-sm)`).
3. **Mật độ & khoảng thở:** Padding trang `14px 16px 28px`; khoảng cách section `14–16px`; cao tối thiểu vùng chạm nút/row `44px`.
4. **Khung màn hình native (`PluginWebViewPage`):**
   - `Scaffold` + `AppBar` phẳng cùng màu `bgBase`, `elevation: 0`, `scrolledUnderElevation: 0`, không `surfaceTintColor`.
   - AppBar chỉ có: nút Back, tên plugin 1 dòng (`fontWeight: w600`), menu `⋮` (**Tải lại**, **Thông tin & Quyền**).
5. **Trang quản lý (`PluginsHubPage`):**
   - Tách 2 tab bằng **Segmented Pill chuẩn Pro**: `Đã cài` | `Kho chính thức`.
   - Tab `Đã cài`: bấm dòng để mở ngay; nút `⋯` mở Bottom Sheet (Mở, Bật/Tắt, Cập nhật nếu có, Thông tin & Quyền, Gỡ bỏ). Mục **Dữ liệu plugin đã gỡ** tự ẩn khi rỗng.
   - Tab `Kho chính thức`: thẻ gọn, badge `Offline`/`Trực tuyến`, hộp thoại cấp quyền dạng **Pro Bottom Sheet** (không dùng `AlertDialog` mặc định).

---

## 3. Bất biến bảo mật & vòng đời (không được phá vỡ)

1. **WebView luôn offline 100%:** `PHASE0_CSP` giữ `connect-src 'none'`, `frame-src 'none'`, `worker-src 'none'`, `form-action 'none'`. Mọi lời gọi `http.get` đi qua Host proxy (`PluginNetworkProxy`) có allowlist tên miền.
2. **Cô lập danh tính:** `pluginId` luôn do Host gắn; `storage.own` chỉ đọc/ghi dữ liệu của chính plugin đó.
3. **Fail-closed:** Thiếu `WEB_MESSAGE_LISTENER` thì không mở plugin; `shouldInterceptRequest` không bao giờ trả `null`.
4. **Chữ ký chính thức:** Mọi plugin phát hành trong `plugins/registry.json` phải đóng gói & ký ECDSA P-256 bằng `budget/scripts/sign_official_plugins.py` và xác minh bằng `PluginSignatureVerifier.kt`.
5. **Không đọc/ghi sổ tự động:** Trước khi hoàn thành Giai đoạn 2, plugin không có quyền đọc sổ thu chi hay tạo giao dịch.
6. **Phạm vi nền tảng:** Hệ thống plugin hiện chỉ hỗ trợ **Android**; không hứa hẹn tương thích iPhone PWA hay iOS App Store.

---

## 4. Checklist trước khi phát hành một Plugin mới / bản cập nhật

- [ ] Chỉ dùng biến `--ez-*` và class `.ez-*`, không có màu hex hardcode trong `index.html`.
- [ ] Không có emoji; toàn bộ icon là SVG đơn sắc hoặc text ticker.
- [ ] Mọi số liệu, giá, `%` dùng `.ez-num` (`tabular-nums`).
- [ ] Hoạt động rõ ràng trên cả **Pro OKX Dark**, **Pro OKX Light**, **Pocket Glass Light**, **Pocket Glass Dark**, và **Classic**.
- [ ] Tăng `version` trong `manifest.json` khi đổi HTML/logic.
- [ ] Chạy `python budget/scripts/sign_official_plugins.py` để đóng gói và ký lại `plugins/registry.json`.
- [ ] Nếu là `offline-sandbox-demo`, sao chép file `.ezplugin` mới vào `budget/assets/plugins/offline_sandbox_demo.ezplugin`.
- [ ] Chạy `flutter test test/plugins/` và `flutter analyze --no-pub lib/v2_features/plugins/ test/plugins/`.

---

## 5. Hợp đồng Bridge Giai đoạn 2 (Phase 2 Bridge Contract & AI Fallback)

Các quyền hợp lệ hiện tại:
- `storage.own`, `theme.read`, `network.public` (Phase 0–1)
- `ledger.summary.read`, `ledger.transactions.read`, `ledger.draft.create`, `ai.invoke` (Phase 2)

### Quy tắc chống rò rỉ dữ liệu (Anti-Exfiltration)
- Plugin **chưa ký chính thức** (`isOfficialSigned == false`) **bị cấm tuyệt đối** kết hợp `network.public` với `ledger.summary.read` hoặc `ledger.transactions.read` (chặn ở cả lúc cài `COMBINED_NETWORK_LEDGER_FORBIDDEN` lẫn runtime `ANTI_EXFILTRATION_BLOCKED`).
- Plugin **chính thức đã ký ECDSA P-256** (`isOfficialSigned == true`) được phép kết hợp khi cần, kèm hộp cảnh báo màu đỏ rõ ràng trên Bottom Sheet cấp quyền và màn hình `Thông tin & Quyền`.

### Nhóm API đọc sổ (chỉ đọc — không có thêm/sửa/xóa trực tiếp)
- Quyền `ledger.summary.read`:
  - `ledger.summary.get({ from?, to? })`
  - `ledger.wallets.list()`
  - `ledger.categories.list()`
  - `ledger.budgets.list()`
  - `ledger.goals.list()`
  - `ledger.loans.list()`
  - `ledger.subscriptions.list()`
- Quyền `ledger.transactions.read`:
  - `ledger.transactions.query({ from?, to?, walletId?, categoryId?, direction?, search?, limit=50, offset=0 })`
  - Giới hạn: `limit` tối đa `200`, payload JSON tối đa `120 KB` (dưới trần bridge `128 KB`, tự cắt và gắn `truncated: true, hasMore: true`).

### Nhóm API đề xuất giao dịch có người dùng duyệt (Human-in-the-Loop)
- Quyền `ledger.draft.create`:
  - `ledger.draft.create({ idempotencyKey, title, amount, direction, occurredAt?, walletId?, categoryId?, categoryHint?, note?, specialType?, objectiveId? })` → mở Bottom Sheet cho người dùng chỉnh/xác nhận, chống trùng qua bảng `plugin_proposal_receipts`. Trả `{ status: 'saved' | 'cancelled' | 'duplicate', transactionPk? }`.
  - `ledger.draft.createBatch({ items: [...] })` (1–20 mục) → mở Bottom Sheet xác nhận, đẩy vào Inbox (`pending_transactions`, `source = 'plugin'`, `dedupeHash = sha256('plugin|<pluginId>|<idempotencyKey>')`) kèm nút **Mở Inbox duyệt ngay**. Trả `{ status: 'queued' | 'cancelled' | 'duplicate', insertedCount, duplicateCount, pendingIds }`.

### Nhóm API AI proxy (`ai.invoke`) & Fallback Offline
- `ai.status()` → `{ available, providerLabel?, activeSlotCount, sessionApproved }` (không bao giờ lộ API key hoặc endpoint).
- `ai.completeJson({ systemPrompt, userPrompt, temperature?, maxTokens?, purpose? })` → giới hạn prompt `<= 12 KB` UTF-8, `10 lượt/phút/phiên`, hiện Bottom Sheet xin phép lần đầu trong phiên (`Cho phép trong phiên này` / `Chỉ lần này` / `Từ chối`), có nút thu hồi quyền AI trong `⋮ → Thông tin & Quyền`.
- **Bắt buộc graceful fallback:** Mọi plugin có `ai.invoke` phải gọi `ai.status()` trước; khi `available == false`, ẩn hoặc tắt gọn nút AI và giữ 100% tính năng tính toán cục bộ hoạt động bình thường.

### Phản hồi rung (Haptic Feedback) & Tích hợp Lịch thiết bị
- Host tự động kích hoạt `HapticService` (throttle 50ms) khi người dùng chạm vào nút, `.ez-btn`, `.ez-pill`, `.ez-seg-btn`, checkbox/switch, `select` trong mọi WebView plugin (có thể tắt cục bộ bằng thuộc tính `data-no-haptic`).
- Plugin có thể chủ động gọi `window.ezwallet.haptic('tap' | 'select' | 'toggle' | 'press' | 'success' | 'warning' | 'error' | 'drag' | 'snap')` mà không cần khai báo thêm quyền.
- Plugin chính thức đã ký có thể gọi `window.ezwallet.invoke('ui.addCalendarEvent', { title, description, startEpochMs, endEpochMs, allDay })` để mở trình thêm sự kiện vào ứng dụng Lịch của thiết bị (không cần quyền `WRITE_CALENDAR`).
