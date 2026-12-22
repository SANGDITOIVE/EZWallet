# Kế hoạch sửa lỗi đồng bộ EZWallet (Delta Sync v2)

> **Trạng thái:** Chỉ phân tích & lập kế hoạch — **chưa chỉnh sửa bất kỳ file code nào**.
> **Phạm vi kiểm tra:** `finance_app/budget/lib/v2_data/sync/`, `v2_data/db/drift_delta_store.dart`, `database/tables.dart`, `pages/homePage/`, `features/settings/pages/hub_data_and_ai_pages.dart`, `main.dart`.

---

## 1. Tóm tắt các nguyên nhân gốc rễ (đã double-check trong code)

### 1.1. Màn hình chính chỉ hiện `BIDV` dù `Edit Accounts` có đủ 5 ví & `Net Worth` vẫn tính đủ `1057` giao dịch

- **Dữ liệu không mất.** Toàn bộ 5 ví và 1057 giao dịch vẫn nằm đầy đủ trong SQLite.
- **Lỗi #1 — `createOrUpdateWallet` đẩy `home_page_widget_display: null` lên Drive**
  - File: `finance_app/budget/lib/database/tables.dart` (dòng `2814–2837`)
  - Khi tạo ví mới (`insert: true`), `defaultWalletHomePageWidgetDisplay` (`[WalletSwitcher, WalletList]`, tức `[0, 1]`) chỉ được gán vào `companionToInsert`, **không gán lại vào biến `wallet`**.
  - Ngay sau đó, dòng `2831` gọi `V2ChangelogRecorder.recordWalletUpsert(this, wallet, entityId: resolvedPk)` → gửi `home_page_widget_display: null` lên changelog/Drive.
- **Lỗi #2 — `_applyWalletRecord` ghi đè `home_page_widget_display` bằng `null`**
  - File: `finance_app/budget/lib/v2_data/db/drift_delta_store.dart` (dòng `1051–1111`)
  - Khi JSON có key `'home_page_widget_display': null`, `data.containsKey('home_page_widget_display')` trả về `true`, biến `widgetDisplay` là `null`.
  - Lúc **update** (dòng `1085–1087`): ghi đè thẳng `homePageWidgetDisplay` hiện có thành `null`.
  - Lúc **insert** (dòng `1108`): chèn `Value(null)` thay vì `Value(defaultWalletHomePageWidgetDisplay)`.
- **Lỗi #3 — `_ensureWalletExists` tạo ví tạm thiếu `homePageWidgetDisplay`**
  - File: `finance_app/budget/lib/v2_data/db/drift_delta_store.dart` (dòng `1824–1839`)
  - Khi một giao dịch được đồng bộ về trước bản ghi ví của nó, ví tạm được tạo mà không truyền `homePageWidgetDisplay` (mặc định `null`).
- **Hệ quả trên UI:**
  - `HomePageWalletSwitcher` (`homePageWalletSwitcher.dart:35–36`) và `HomePageWalletList` (`homePageWalletList.dart:51–53`) lọc ví bằng `w.homePageWidgetDisplay.contains(homePageWidgetDisplay.index.toString())` (`tables.dart:2189–2195`, `2462–2465`). Chỉ những ví có `0` (`BIDV`) mới hiện ra; 4 ví còn lại bị ẩn.
  - `HomePageNetWorth` (`homePageNetWorth.dart:119, 131–134`) dùng `netWorthAllWallets == true` hoặc fallback `walletPks = null` (lấy toàn bộ ví khi danh sách ghim rỗng), nên vẫn cộng đủ `1057` giao dịch.
- **Ghi chú UI hiện tại (work-around tạm thời):**
  - Icon ngôi sao `★` trong **Edit Accounts** là chọn **Ví chính (`Primary`)**, không phải ghim ra Home.
  - Muốn hiện tạm lại 4 ví trên Home trước khi vá code: bấm nút **`Account`** ngay bên cạnh thẻ `BIDV` trên màn hình chính → tick icon **ghim (`pin`)** cho các ví bị ẩn.

### 1.2. Chỉ đồng bộ được vài giao dịch mới, giao dịch cũ bị thiếu

- **Lỗi #4 — `ensureCatalogOps()` không backfill `transactions`**
  - File: `finance_app/budget/lib/v2_data/db/drift_delta_store.dart` (dòng `76–197`)
  - `ensureCatalogOps()` chỉ tự quét & đẩy phần thiếu của: `wallet`, `category`, `budget`, `objective`, `associated_title`, `category_budget_limit`, `wallet_stock_config`, `stock_trade`.
  - Bỏ sót hoàn toàn **`transactions`**, `pending_transactions`, `merchant_category_rules`, `ignore_rules`.
  - Hệ quả: các giao dịch cũ tồn tại từ trước khi bật Delta Sync (hoặc sau khi restore backup / import cũ / bị hụt mạng) **không bao giờ** tự đẩy lên Drive trong `syncNow()` bình thường.
- **Lỗi #5 — Upload / download / delete changelog file tuần tự 1-1**
  - File: `finance_app/budget/lib/v2_data/sync/drive_sync_gateway.dart` (dòng `229–248`, `354–377`)
  - Mỗi `DeltaOp` là 1 file JSON riêng và được gửi/tải/xóa tuần tự bằng từng request HTTP. Với 500–1.000+ giao dịch cũ, quá trình dễ bị chậm, dính rate-limit Google Drive (403/429) hoặc bị Android kill giữa chừng → chỉ đồng bộ được một phần nhỏ.

### 1.3. Tổng tài sản (`Net Worth`) có lúc kẹt số cũ, không cập nhật

- **Lỗi #6 — Cache stream & giá trị cuối trong widget `HomePageNetWorth`**
  - File: `finance_app/budget/lib/pages/homePage/homePageNetWorth.dart` (dòng `68–71`, `92–114`, `268–286`)
  - `_totalNetWorthStream` chỉ được tạo lại khi `!identical(_cachedAllWallets, allWallets)` hoặc đổi `walletKey`/`useAllWallets`.
  - `watchTotalWithCountOfWallet` (`tables.dart:6956–7010`) ghép stream theo `allWallets.list` tại thời điểm subscribe.
  - Ngoài ra widget còn giữ `_lastKnownNetWorth` và `_lastKnownTxCount` làm fallback. Khi sync nền cập nhật hàng loạt ví/giao dịch hoặc khi một số giao dịch cũ chưa có trên máy, số hiển thị không phản ánh đúng trạng thái mới nhất.

### 1.4. Lẫn dữ liệu UI/cài đặt vào Sync & rủi ro mất dữ liệu với `forcePushCleanSnapshot`

- **Lỗi #7 — Trộn dữ liệu hiển thị (per-device) vào dữ liệu nghiệp vụ**
  - `home_page_widget_display` (ghim ví ở `WalletSwitcher` / `WalletList` / `NetWorth`...) là tùy chỉnh bố cục riêng từng máy (điện thoại vs máy tính bảng), nhưng đang nằm chung trong `walletPayload` (`v2_changelog_recorder.dart:271–272`) và bị ghi đè chéo giữa các máy.
  - Các thiết lập giao diện khác (theme, font, layout Home, màu sắc...) hiện đã nằm cục bộ trong `app_settings` (`settingsPk = 0`) và **không** có trong `LedgerSnapshot` — cần giữ nguyên nguyên tắc chỉ đồng bộ dữ liệu nghiệp vụ.
- **Lỗi #8 — `forcePushCleanSnapshot` có thể xóa nhầm giao dịch cũ**
  - File: `finance_app/budget/lib/v2_data/db/drift_delta_store.dart` (dòng `438–457`)
  - `buildCleanSnapshotFromLocal()` tạo `delete` tombstone với HLC mới hơn cho **mọi entity có trên Drive nhưng không có trên máy đang bấm nút**.
  - Nếu bấm nút *"Đẩy lại snapshot sạch từ máy này"* ở máy phụ (như tablet đang thiếu giao dịch cũ), toàn bộ giao dịch cũ trên Drive sẽ bị đánh dấu xóa vĩnh viễn và lan sang máy chính.

---

## 2. Nguyên tắc kiến trúc sau khi sửa

1. **Chỉ đồng bộ dữ liệu nghiệp vụ cốt lõi (Cross-device):**
   - `wallet` (chỉ dữ liệu ví: tên, currency, decimals, icon, colour, order, timestamps)
   - `transaction` (gồm cả nợ/cho vay, định kỳ, chuyển khoản ghép cặp)
   - `objective`, `budget`, `category`, `category_budget_limit`, `associated_title`
   - `wallet_stock_config`, `stock_trade`
   - `pending_transaction`, `merchant_rule`, `ignore_rule`
2. **Không đồng bộ cài đặt giao diện (Per-device local only):**
   - `home_page_widget_display` (mỗi máy tự ghim ví muốn hiển thị trên Home)
   - Theme, font, màu sắc, bố cục trang chủ, `selectedWalletPk`, `homePageOrder`, v.v.
3. **An toàn dữ liệu là ưu tiên số 1:**
   - Không bao giờ để một máy thiếu dữ liệu tự động hoặc vô tình phát sinh tombstone xóa hàng loạt trên Drive.

---

## 3. Kế hoạch triển khai theo 3 giai đoạn

### Giai đoạn 1 — Sửa triệt để lỗi ẩn ví & tách UI khỏi Sync
- [ ] **`tables.dart` (`createOrUpdateWallet`)**: Cập nhật `wallet` với `homePageWidgetDisplay: defaultWalletHomePageWidgetDisplay` khi `insert: true` trước khi gọi `V2ChangelogRecorder.recordWalletUpsert`.
- [ ] **`v2_changelog_recorder.dart` (`walletPayload`)**: Bỏ trường `home_page_widget_display` khỏi payload sync (hoặc giữ tương thích ngược nhưng không để phía nhận ghi đè).
- [ ] **`drift_delta_store.dart` (`_applyWalletRecord`)**:
  - Khi ví **đã tồn tại** ở local: giữ nguyên `homePageWidgetDisplay` của máy hiện tại, tuyệt đối không ghi đè.
  - Khi ví **chưa tồn tại** (sync về máy mới): mặc định gán `defaultWalletHomePageWidgetDisplay` (`[WalletSwitcher, WalletList]`).
- [ ] **`drift_delta_store.dart` (`_ensureWalletExists`)**: Truyền `homePageWidgetDisplay: Value(defaultWalletHomePageWidgetDisplay)` khi tạo ví tạm.
- [ ] **Viết unit test**:
  - Test tạo ví mới → payload sync không chứa `home_page_widget_display: null`.
  - Test sync ví mới về máy khác → mặc định hiện ở `WalletSwitcher` & `WalletList`.
  - Test sync cập nhật tên/số dư ví đã tồn tại → giữ nguyên trạng thái ghim riêng của từng máy.

### Giai đoạn 2 — Đồng bộ đủ giao dịch cũ/mới, tối ưu tốc độ & cập nhật Net Worth
- [ ] **Backfill an toàn giao dịch cũ (1 lần / có version flag)**:
  - Bổ sung cơ chế so sánh local `transactions` (cùng `pending_transactions`, `merchant_category_rules`, `ignore_rules`) với `snapshot` hiện tại.
  - Với giao dịch có ở local nhưng chưa có trong `snapshot` và **không có delete tombstone**: gom vào một lần đẩy (ưu tiên đẩy gộp thành batch hoặc cập nhật snapshot có merge) để không bỏ sót lịch sử cũ.
- [ ] **Tối ưu `GoogleDriveRestGateway` (`drive_sync_gateway.dart`)**:
  - Hỗ trợ gom nhiều `DeltaOp` vào 1 file batch changelog (tương thích ngược với định dạng file 1-op cũ).
  - Tải/xóa changelog song song có giới hạn (ví dụ concurrency `4–6`) + retry backoff ngắn khi gặp `429`/`5xx`, tránh timeout/đứt giữa chừng.
- [ ] **Rà soát & vá cache `HomePageNetWorth` (`homePageNetWorth.dart`)**:
  - Đảm bảo khi sync xong (`applyMergedSnapshot`), stream tổng tài sản được rebuild/refresh đúng theo danh sách ví hiện hành và không bị kẹt ở `_lastKnownNetWorth` / `_lastKnownTxCount`.
  - Kiểm tra lại ảnh hưởng của `cycleSettingsExtension: "NetWorth"` và `netWorthAllWallets`.
- [ ] **Viết unit test**:
  - Test backfill đẩy đủ giao dịch cũ mà không hồi sinh giao dịch đã có delete tombstone.
  - Test compaction/merge batch nhiều op không làm mất dữ liệu giữa 2 thiết bị.

### Giai đoạn 3 — Cơ chế **Máy chính / Máy phụ** & khóa an toàn snapshot
- [ ] **Thêm vai trò thiết bị lưu cục bộ trong `app_settings` / `SharedPreferences`**:
  - `Primary` (**Máy chính** — nguồn chuẩn để khởi tạo/reset snapshot gốc trên Drive).
  - `Secondary` (**Máy phụ** — thiết bị đi kèm như tablet; mặc định khi đăng nhập lần đầu sẽ **kéo snapshot từ Drive về trước**).
- [ ] **Cập nhật luồng `DataSyncHubPage` (`hub_data_and_ai_pages.dart`)**:
  - Hiển thị rõ vai trò thiết bị hiện tại (`Máy chính` / `Máy phụ`) + thống kê đối chiếu **Máy này vs Google Drive** (số lượng: Ví, Giao dịch, Khoản vay/mục tiêu, Giao dịch chứng khoán).
  - **Máy phụ**: chỉ đồng bộ hai chiều dạng delta op; ẩn hoặc khóa nút "Đẩy lại snapshot sạch" (chỉ mở sau khi chuyển vai trò hoặc xác nhận 2 bước).
  - **Cảnh báo đỏ trước `forcePushCleanSnapshot`**: nếu số giao dịch trên máy hiện tại **ít hơn** trên Drive (ví dụ `< 90%` hoặc chênh lệch lớn), cảnh báo rõ số lượng sẽ bị xóa tombstone và yêu cầu xác nhận rõ ràng trước khi chạy.
- [ ] **Xác minh chéo 2 thiết bị (Phone + Tablet)**:
  - Phone (Máy chính) giữ đủ ví + toàn bộ giao dịch cũ/mới → đẩy bản chuẩn.
  - Tablet (Máy phụ) pull về → kiểm tra đủ 5 ví trên Home (hoặc ghim độc lập), đủ toàn bộ giao dịch cũ/mới, và Net Worth khớp nhau chính xác.

---

## 4. Điểm cần chốt trước khi bắt tay sửa code

1. **Xác nhận tách UI khỏi Sync:** đồng ý **bỏ đồng bộ `homePageWidgetDisplay`** (mỗi máy tự ghim ví riêng; ví mới sync về mặc định bật sẵn `WalletSwitcher` + `WalletList`).
2. **Thứ tự triển khai:** nên làm trọn vẹn **Giai đoạn 1 → 2 → 3** theo thứ tự để đảm bảo sửa tận gốc lỗi hiển thị ví, lấy lại đủ giao dịch cũ và khóa an toàn trước khi dùng trên cả điện thoại lẫn máy tính bảng.
