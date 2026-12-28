# Kế hoạch triển khai Plugin FinaMap — Bản đồ Chi tiêu & Khám phá Pixel (EZWallet)

> **Phiên bản kế hoạch:** v3 (đã hiệu chỉnh sau rà soát kỹ thuật vòng 2 & `/grill-me`).  
> **Trạng thái:** Đã sẵn sàng cho **Giai đoạn 0 — Kiểm chứng (Gates A–D)**. **Chưa sửa code nguồn, chưa build, chưa chạy test, chưa thử trên thiết bị thật.**  
> **Commit tham chiếu:** `42336a35a889e93df7c4fbcd3720d6a48405c61a` (`SANGDITOIVE/EZWallet`, nhánh `main`). Nếu nhánh đã thay đổi khi triển khai, cần đối chiếu lại toàn bộ đường dẫn và số dòng trong Mục 9.  
> **Cập nhật lần cuối:** 2026-12-28.  
> **Nguyên tắc đọc tài liệu:** Phân biệt rõ **(a) Đã xác minh trong mã nguồn tại commit tham chiếu**, **(b) Rủi ro & giải pháp thiết kế**, và **(c) Chỉ tiêu cần đo kiểm / kiểm thử thực tế**. Mọi đường dẫn trong tài liệu này là **đường dẫn tương đối** tính từ thư mục gốc repository `EZWallet`.  
> **Tài liệu quy chuẩn liên quan:** `budget/PLUGIN_DESIGN_GUIDE.md`.

---

## 1. Mục tiêu, Phạm vi & Quyết định đã chốt (v3 — FinaMap)

Xây dựng **FinaMap**: plugin chính thức kết hợp **bản đồ chi tiêu theo địa điểm** (giá trị cốt lõi cho EZWallet) và **bản đồ khám phá lưới pixel nhỏ vừa đủ**, triển khai theo từng giai đoạn có cổng Đạt / Không đạt rõ ràng.

| Hạng mục | Quyết định đã chốt (v3) |
|---|---|
| **Tên & định danh plugin** | **FinaMap** — `pluginId: "fina-map"`, `tabKey: "finaMap"`, `kind: "feature_module"`. |
| **Kiến trúc plugin** | Module Flutter + Android native được **biên dịch sẵn trong app**. Gói `.ezplugin` ký **ECDSA P-256** dùng để **kích hoạt, kiểm tra toàn vẹn & cung cấp tài nguyên ranh giới** (không phải tải động mã Flutter sau khi cài). Quản lý theo **máy trạng thái 5 mức** (xem Mục 4.1). |
| **Schema DB cốt lõi** | **Không sửa bảng `Transactions`** (`schemaVersionGlobal` giữ nguyên `50` tại `budget/lib/database/tables.dart`). Dữ liệu plugin lưu qua `PluginStorageEntries` (`budget/lib/v2_data/plugins/plugin_tables.dart`). |
| **Lưới Pixel nhỏ vừa đủ** | Thay lưới lục giác cứng bằng **lưới ô pixel vuông Web Mercator** (`PixelGridEngine`, đặc tả chi tiết tại Mục 4.3). Không tự nội suy qua các khoảng trống lớn ở giai đoạn đầu. |
| **Đồng bộ & Công tắc riêng (P0.1)** | Mặc định **tự bật** đồng bộ đa thiết bị ngay khi kích hoạt plugin kèm **thông báo giải thích minh bạch** (quyết định sản phẩm; người dùng có thể tắt riêng trong Cài đặt). Khi **Tắt** công tắc *"Đồng bộ đa thiết bị (Delta Sync) cho FinaMap"*, hệ thống chặn **cả upload lẫn download** trên toàn bộ đường Delta Sync. Ghi cảnh báo rõ ngay cạnh công tắc: **Backup toàn bộ file `.sqlite` lên Google Drive vẫn bao gồm DB cục bộ**. |
| **Cách ly cài đặt thiết bị (P0.2)** | Cài đặt theo thiết bị (theo dõi nền, phiên ghi chủ động, tự gắn địa điểm, `finamapDeviceId`) được loại trừ khỏi backup JSON của `SharedPreferences` và ưu tiên lưu trong `noBackupFilesDir` của Android; trạng thái quyền vị trí luôn đọc lại từ Android OS. |
| **Mô hình dữ liệu sync & Xung đột (P0.3–P0.6)** | **Per-entity keys** (`pl:`, `lk:`, `mu:`, `meta:clear_epoch`) + **LWW theo thời điểm sửa (`hlcTimestamp`, `opId`)**; ô pixel dùng **bucket append-only bất biến** gắn `finamapDeviceId` đầy đủ và `clearEpoch`; ghi dữ liệu + outbox changelog **nguyên tử trong cùng `db.transaction(...)`**. |
| **Quy tắc tài chính MVP (P1.3)** | Tính **tổng chi gộp đã xác nhận** (`!income && paid && !skipPaid`, loại chuyển khoản `pairedTransactionFk`, loại cho vay/nợ `credit`/`debt` và điều chỉnh số dư, loại giao dịch đã xóa), quy đổi về tiền tệ chính theo **tỷ giá hiện tại của app**. Ghi chú rõ trên UI: **MVP chưa tự trừ hoàn tiền**. |
| **Quan hệ Giao dịch ↔ Địa điểm & Xóa** | **1 giao dịch gắn tối đa 1 địa điểm** (1 địa điểm có nhiều giao dịch). Khi xóa hết giao dịch của một địa điểm (từng có giao dịch và số lượng về `0`) → **tự động loại bỏ địa điểm đó**. Khi xóa địa điểm → hiện hộp thoại xác nhận (mặc định chỉ xóa địa điểm & gỡ liên kết; có tùy chọn người dùng chủ động tích **"Xóa kèm N giao dịch đang gắn"**; nếu đang ngoại tuyến thì hiện thông báo đồng bộ khi có mạng lại). |
| **Địa điểm chưa có tọa độ & Drag Pin (P1.4)** | Khi không có GPS / mạng / Geocoder lỗi, vẫn cho lưu địa điểm chưa có tọa độ (*"Chưa xác định trên bản đồ"*). Khi có lại GPS hoặc mạng, giao dịch hiện trong tab **Cần duyệt** với nhãn **`"Giao dịch cần ghim lại địa điểm"`**. Hỗ trợ **kéo thả ghim trực tiếp trên bản đồ (Drag Pin)** cho cả việc ghim lại lẫn mọi luồng gắn địa điểm khi không có GPS hoặc người dùng đã rời khỏi vị trí đó. |
| **Hành chính Việt Nam (P1.6)** | Danh mục & mã **34 tỉnh/TP Việt Nam theo QĐ 19/2025/QĐ-TTg** (hiệu lực 01/07/2025) + danh sách quốc gia; tách bạch nguồn *GPS* với *Tự đánh dấu*. **Hoãn `% diện tích m²`**; nếu cần tự nhận diện từ GPS phải kiểm chứng nguồn polygon & giấy phép trước. |
| **Phát lại tiến độ — Replay (GĐ 2)** | Phát lại tiến độ **mở khóa ô pixel theo ngày** (`firstVisitedDay`, `1x / 3x / 10x`); mô tả rõ đây không phải tái dựng tuyến đường chi tiết theo giờ/phút. |
| **Kênh phát hành & Quyền nền (P1.1)** | Không dùng cách "lách" duyệt Google Play. GĐ 0–2 **không khai báo `ACCESS_BACKGROUND_LOCATION`**. Tuy nhiên, vẫn phải đánh giá chính sách vị trí nền đối với foreground service khi app thu nhỏ hoặc máy khóa nếu phát hành lên Google Play. Nếu GĐ 3 hỗ trợ theo dõi nền, tách bằng Gradle flavor (`github` vs `play`) kèm kiểm tra merged manifest, `applicationId` và chữ ký phát hành. |
| **Phạm vi nền tảng** | Ưu tiên **Android**. Trên iOS/Web (nếu build) chỉ hỗ trợ xem dữ liệu đã đồng bộ & chọn/nhập địa điểm thủ công; không cam kết hành vi nền Android trên iOS/Web. |
| **Tab động & Icon** | Tab động **FinaMap** trong `ExtendedUtilitiesView`, kéo-thả được ra `BottomNavBar` (`CustomizeNavBarPage`). Tái sử dụng **0 KB tài nguyên icon/logo thêm** *(chỉ áp dụng riêng cho kho icon/logo sẵn có, không áp dụng cho tổng dung lượng tính năng hoặc APK)*. |
| **Loại khỏi phạm vi** | Lưu dấu qua đêm (*Nights*) và mạng xã hội / bảng xếp hạng bạn bè (*Leaderboard*). |

---

## 2. Sơ đồ kiến trúc tổng thể

```mermaid
flowchart TB
    subgraph Android["Android Native (Kotlin)"]
        FG["LocationManager (Foreground GĐ 1-2)"]
        FGS["FinaMapTrackingService (foregroundServiceType=location, GĐ 2)"]
        GEO["Android Native Geocoder (nguồn hỗ trợ)"]
        OPT["GĐ 3 tùy chọn: Notification snapshot + flavor github"]
        BUF["NativeLocationBufferStore (filesDir)"]
        NOBK["noBackupFilesDir (finamapDeviceId & cờ phiên ghi thiết bị)"]
    end

    subgraph Flutter["Flutter FinaMap Module (biên dịch sẵn, bật qua .ezplugin)"]
        RT["FeatureModuleRuntime (máy trạng thái 5 mức)"]
        PX["PixelGridEngine (lưới pixel Web Mercator + Replay theo ngày)"]
        SYNC_F["Bộ lọc Delta Sync FinaMap (chặn upload/download khi tắt)"]
        POI["MultiSourcePoiService (Local / Geocoder / Overpass / Photon)"]
        ICON["PlaceIconResolver (BrandCatalog + EzCategoryGraphic + EzLucide)"]
        REPO["FinaMapStorageRepository (Per-Entity Keys + append-only buckets)"]
        OUTBOX["Transactional Outbox (db.transaction ghi dữ liệu + changelog)"]
        TAB["FinaMapPage (flutter_map + Drag Pin + Pixel Canvas)"]
        PICK["TransactionLocationPickerBlock (nhập tay + Drag Pin)"]
    end

    subgraph Core["EZWallet Core & Sync (schema v50)"]
        DB["PluginStorageEntries + syncChangelog (Drift SQLite)"]
        SYNC["LedgerSnapshot + DeltaSyncEngine + DriftLocalDeltaStore"]
        BK["Backup .sqlite Drive (cảnh báo minh bạch khi tắt sync)"]
        PREF["settings.dart (loại trừ finamap_device_*)"]
        NAV["ExtendedUtilitiesView + CustomizeNavBarPage + FadeIndexedStack"]
    end

    FG --> BUF
    FGS --> BUF
    OPT --> BUF
    BUF -->|"MethodChannel"| PX
    GEO --> POI
    NOBK --> RT
    NOBK --> REPO
    PREF --> RT
    RT --> TAB
    RT --> PICK
    RT --> NAV
    RT -->|"tắt / gỡ / missing_files: dừng ghi"| FGS
    PX --> REPO
    POI --> REPO
    ICON --> TAB
    ICON --> PICK
    REPO --> OUTBOX
    OUTBOX --> DB
    DB --> SYNC_F
    SYNC_F --> SYNC
    DB --> BK
```

---

## 3. Kiến trúc Đồng bộ, Quyền riêng tư & Xử lý Backup (Khắc phục P0.1–P0.6)

### 3.1. Ngữ nghĩa chính xác của công tắc "Tắt sync FinaMap" (P0.1)

**Đã xác minh trong mã nguồn:**
- `budget/lib/v2_data/db/drift_delta_store.dart` (`L200-L219`, `L610-L623`) hiện duyệt **toàn bộ** `PluginStorageEntries` để backfill op đồng bộ và dựng snapshot cục bộ.
- `budget/lib/widgets/accountAndBackup.dart` (`L379-L420`) tạo backup bằng cách upload file `.sqlite` cơ sở dữ liệu lên Google Drive.

Do đó, nếu chỉ ngừng gọi hàm sync từ màn hình FinaMap thì dữ liệu vẫn đi vào đường đồng bộ/backup chung. **Thiết kế bắt buộc cho v3:**

- **Tên & phạm vi công tắc:** *"Đồng bộ đa thiết bị (Delta Sync) cho FinaMap"*.
- **Khi công tắc TẮT:** chặn **cả upload lẫn download** cho mọi key thuộc `pluginId == "fina-map"` tại **tất cả các điểm**:
  1. `V2ChangelogRecorder` / Transactional Outbox (không sinh op sync mới cho `fina-map`).
  2. `ensureMissingHistoryOps` (backfill bỏ qua `fina-map`).
  3. Local snapshot builder (không đưa key `fina-map` từ DB cục bộ vào snapshot đẩy lên).
  4. Remote apply (`applyMergedSnapshot` không ghi đè hoặc nhập key `fina-map` từ Drive xuống máy này).
  5. Compaction (tránh máy đang tắt vô tình xóa sạch key `fina-map` của các máy khác đang nằm trên snapshot chung trên Drive — phần entity `fina-map` từ remote snapshot phải được bảo toàn nguyên vẹn khi máy B tắt sync nhưng vẫn compact dữ liệu tài chính).
- **Thông báo bắt buộc ngay cạnh công tắc:** *"Công tắc này chỉ tắt đồng bộ đa thiết bị (Delta Sync). Chức năng Sao lưu toàn bộ cơ sở dữ liệu (`.sqlite`) lên Google Drive vẫn bao gồm dữ liệu đang lưu trên máy."*
- **Ma trận chuyển trạng thái & đa thiết bị:**

| Tình huống | Hành vi quy định |
|---|---|
| **Lần đầu kích hoạt plugin** | Mặc định **tự bật** đồng bộ đa thiết bị kèm hộp thoại/banner thông báo minh bạch về dữ liệu vị trí lưu trên Drive cá nhân và đường dẫn tới công tắc tắt riêng. |
| **Chuyển Bật → Tắt** | Hỏi người dùng chọn một trong hai: *(a) Chỉ dừng đồng bộ trên máy này (giữ dữ liệu FinaMap đang có trên Drive)* hoặc *(b) Xóa dữ liệu FinaMap trên Drive Delta Sync* (không xóa dữ liệu cục bộ nếu người dùng không yêu cầu). |
| **Chuyển Tắt → Bật** | Hợp nhất & đẩy dữ liệu FinaMap cục bộ lên Drive Delta Sync theo thời điểm sửa (`hlcTimestamp`) để các máy hội tụ. |
| **Máy A bật, máy B tắt** | Máy A đồng bộ bình thường; máy B không gửi và không tải dữ liệu FinaMap qua Delta Sync; snapshot cũ hoặc máy khác không được tự ghi đè vào máy B khi B đang tắt. |

### 3.2. Cách ly Cài đặt theo thiết bị khỏi Backup & Android Auto Backup (P0.2)

**Đã xác minh trong mã nguồn:** `budget/lib/struct/settings.dart` (`L599-L669`) đưa phần lớn `SharedPreferences` vào bản backup (chỉ loại trừ một tập key cố định).

**Giải pháp bắt buộc:**
1. Bổ sung tiền tố **`finamap_device_`** vào `_shouldExcludePrefFromBackup` trong `budget/lib/struct/settings.dart` cho mọi thiết lập cục bộ theo thiết bị (ví dụ công tắc tự gắn địa điểm, công tắc tắt sync riêng nếu cần cách ly).
2. Lưu các trạng thái nhạy cảm/gắn chặt phần cứng máy (trạng thái theo dõi nền, trạng thái phiên ghi chủ động, `finamapDeviceId`) trong **`context.noBackupFilesDir`** của Android (không nằm trong đường backup của EZWallet và được Android Auto Backup bỏ qua theo mặc định).
3. Kiểm tra **merged manifest** và quy tắc `dataExtractionRules` / `fullBackupContent` thực tế ở **Gate B (GĐ 0)** để xác nhận không có đường backup/di chuyển dữ liệu Android nào vô tình sao chép cờ đang ghi vị trí sang máy mới.
4. **Sau mọi thao tác restore:** trạng thái theo dõi nền và phiên ghi chủ động **luôn khởi tạo là TẮT**; quyền vị trí **luôn đọc trực tiếp từ Android OS**, không tin cờ lưu sẵn.

### 3.3. Per-Entity Keys, Timestamp LWW, `clearEpoch` & Bucket Pixel Append-only (P0.3, P0.4, P0.5)

1. **Tách mỗi thực thể thành một key riêng trong `PluginStorageEntries`:**
   - `pl:<placeId>` — thông tin một địa điểm (tên, địa chỉ, tọa độ nullable, `brandId?`, `categoryTag`, `schema_v`, `hlc`, `opId`, `deleted`).
   - `lk:<transactionPk>` — liên kết 1 giao dịch → tối đa 1 `placeId` (kèm `hlc`, `opId`, `deleted`).
   - `mu:<regionCode>` — đánh dấu thủ công 34 tỉnh VN (QĐ 19/2025/QĐ-TTg) / mã quốc gia (`hlc`, `opId`, `deleted`).
   - `meta:clear_epoch` — số nguyên thế hệ xóa toàn bộ lịch sử pixel (`epoch`, `hlc`, `opId`).
   - `px:<finamapDeviceId>:e<epoch>:y<YYYY>:<part>` — bucket ô pixel append-only bất biến (GĐ 2).
   - *Lưu ý quota:* `budget/lib/v2_data/plugins/plugin_dao.dart` (`L170-L242`) hiện giới hạn `100` key/plugin và `2 MiB`/plugin. Với thiết kế per-entity key, cần nâng/gỡ giới hạn số key riêng cho `pluginId == "fina-map"` chính thức (vẫn giữ kiểm soát tổng dung lượng dựa trên kết quả benchmark GĐ 0).

2. **Tương thích khi hai máy chạy phiên bản app khác nhau (P0.4):**
   - Vì mỗi địa điểm, liên kết và bucket pixel nằm ở một key độc lập, ngay cả khi một máy chạy phiên bản app cũ chỉ hiểu LWW toàn key thực hiện compaction và xóa changelog cũ (`budget/lib/v2_data/sync/delta_sync_engine.dart` `L320-L365`), việc máy A sửa địa điểm `X` và máy B sửa địa điểm `Y` **không đè lên nhau**, và bucket pixel của hai máy **không đè lên nhau**.
   - Điều này **giảm đáng kể rủi ro mất dữ liệu chéo** so với việc nhồi nhiều thực thể vào 1 JSON chunk. Nếu tương lai cần đổi định dạng key/payload không tương thích ngược, bắt buộc dùng cơ chế kiểm tra phiên bản giao thức trước khi cho phép client ghi hoặc compact.

3. **Quy tắc xung đột Sửa vs Xóa (P0.5):**
   - Đã chốt ưu tiên **đồng bộ theo thời điểm chỉnh sửa (`hlcTimestamp`, tie-break `opId`) — LWW chuẩn** cho từng key `pl:`, `lk:`, `mu:`.
   - **Hệ quả cần minh bạch (không hứa quá mức):** Nếu máy A xóa địa điểm `X` tại `hlc = T1`, và máy B đang offline sửa địa điểm `X` tại `hlc = T2 > T1`, bản sửa `T2` của B **sẽ thắng** khi hai máy hội tụ; ngược lại nếu `T1 > T2`, bản xóa thắng.
   - Quy định rõ thời gian lưu giữ tombstone trong snapshot (không dọn tombstone trước khi người dùng chủ động dọn hoặc quá ngưỡng dài hạn được ghi nhận rõ; cần kiểm thử kịch bản máy offline lâu hơn cửa sổ dọn tombstone ở Gate A).

4. **Định danh thiết bị & Xóa toàn bộ lịch sử pixel (P0.3):**
   - Dùng **`finamapDeviceId` là UUID đầy đủ** (không rút gọn thành `shortDeviceId` dễ va chạm), lưu trong `noBackupFilesDir`, và **tạo mới khi restore/clone** sang thiết bị khác.
   - Khi người dùng bấm *"Xóa toàn bộ lịch sử ô pixel"*, tăng `clearEpoch` tại `meta:clear_epoch` và xóa các bucket thuộc `epoch < clearEpoch`. Khi máy B offline quay lại và upload shard từ `epoch < clearEpoch`, reader sẽ bỏ qua dữ liệu thuộc epoch cũ và phát op dọn shard cũ.
   - Lưu ý: thiết kế này **giảm xung đột ghi giữa các thiết bị khi các giả định về định danh và vòng đời shard được thỏa mãn**, không gọi là "an toàn tuyệt đối" khi chưa vượt qua Gate A.

5. **Bucket pixel append-only bất biến & ngân sách byte (P0.3 & 6.3):**
   - Mỗi bucket ghi thêm ô mới cho tới ngưỡng động **`<= 44–48 KiB` UTF-8 sau `RLE/delta + gzip + base64 + JSON wrapper`** (chừa biên an toàn dưới trần `64 KiB` đã xác minh trong `plugin_dao.dart`).
   - Đạt ngưỡng thì **đóng băng vĩnh viễn bucket cũ** và mở `<part + 1>`. Không bao giờ dịch chuyển ô giữa các part cũ → giảm rủi ro hỏng hoặc tính trùng ô/lượt ghé nếu app dừng đột ngột giữa lúc tách bucket.
   - Gom ghi (batch/debounce) trước khi flush để giảm số lượng op changelog đẩy lên Drive.

### 3.4. Ghi nguyên tử dữ liệu & Outbox Changelog (P0.6)

**Đã xác minh trong mã nguồn:** `plugin_dao.dart` (`L195-L242`) ghi `PluginStorageEntries` trong transaction, sau đó mới đọc lại và gọi `V2ChangelogRecorder.recordPluginStorageUpsert`. Ở recorder (`budget/lib/v2_data/sync/v2_changelog_recorder.dart` `L63-L95`), lỗi ghi changelog hiện có thể bị bắt và bỏ qua.

**Giải pháp bắt buộc cho FinaMap:**
- Thêm phương thức ghi nguyên tử (Transactional Outbox) cho FinaMap: cập nhật `PluginStorageEntries` và chèn bản ghi `syncChangelog` (khi công tắc Delta Sync FinaMap đang bật) **trong cùng một `db.transaction(...)`**.
- Không nuốt lỗi ghi changelog ở luồng FinaMap; nếu transaction lỗi (đầy bộ nhớ, khóa DB, lỗi ghi), rollback cả dữ liệu lẫn op và trả lỗi rõ để lớp gọi retry an toàn.

---

## 4. Vòng đời Plugin, Quy tắc Dữ liệu Địa điểm, Lưới Pixel & Chính sách Play

### 4.1. Máy trạng thái 5 mức của FinaMap (P1.2)

Tách rõ trạng thái kích hoạt thay vì chỉ kiểm tra 4 điều kiện boolean:

| Trạng thái | Xem dữ liệu đã sync | Tính năng cần file ranh giới | Bật ghi vị trí / tracking | Hành vi UI |
|---|---|---|---|---|
| `not_installed` | Không | Không | Không | Ẩn toàn bộ tab & block địa điểm. |
| `enabled_ready` | Có | Có | Có *(nếu OS cấp quyền)* | Hoạt động đầy đủ theo giai đoạn đã bật. |
| `missing_files` | Có *(chỉ đọc/sửa địa điểm & liên kết đã có)* | Tạm khóa gọn gàng | **Không** *(dừng mọi phiên ghi)* | Hiện banner 1 chạm tải lại gói tài nguyên (cần xác nhận người dùng khi tải). |
| `disabled` | Không *(giữ dữ liệu cục bộ nếu không xóa)* | Không | **Không** *(dừng receiver/worker/service)* | Tháo khỏi BottomNavBar, chuyển hướng an toàn nếu đang mở tab, ẩn block địa điểm. |
| `invalid_or_incompatible` | Không | Không | **Không** | Không kích hoạt module; hiển thị thông báo lỗi & hướng dẫn cập nhật/gỡ. |

### 4.2. Quan hệ Giao dịch ↔ Địa điểm, Xóa & Kéo ghim bản đồ (P1.4 & Mục 6)

- **Bản số quan hệ:** **1 giao dịch gắn tối đa 1 địa điểm**; **1 địa điểm có thể gắn nhiều giao dịch**.
- **Tự động dọn địa điểm khi hết giao dịch:** Khi người dùng xóa hết các giao dịch đang gắn với một địa điểm (với địa điểm từng có giao dịch và số giao dịch còn lại về `0`), hệ thống **tự động tạo tombstone xóa địa điểm đó** để danh sách không tích tụ rác.
- **Quy trình xóa địa điểm:**
  - Hiện hộp thoại xác nhận nêu rõ số giao dịch đang gắn (`N`) và tổng chi.
  - Mặc định an toàn: chỉ xóa địa điểm & gỡ liên kết (giao dịch tài chính được giữ nguyên).
  - Có checkbox tùy chọn để người dùng chủ động chọn: **"Xóa kèm N giao dịch đang gắn"** (chỉ xóa giao dịch khi người dùng tích chọn rõ ràng).
  - Nếu thiết bị đang ngoại tuyến: hiện notice rõ *"Đang ngoại tuyến — thay đổi sẽ được đồng bộ khi có mạng trở lại"*.
- **Nhập tay khi ngoại tuyến / không GPS / Geocoder lỗi:**
  - Cho phép lưu địa điểm **chưa có tọa độ** (`lat = null`, `lng = null`), gắn nhãn **`"Chưa xác định trên bản đồ"`**.
  - Vẫn gắn được giao dịch và hiển thị đầy đủ trong danh sách địa điểm.
  - Khi thiết bị có lại GPS hoặc mạng, giao dịch/địa điểm chưa có tọa độ sẽ tự xuất hiện trong tab **Cần duyệt** kèm nhãn **`"Giao dịch cần ghim lại địa điểm"`**.
- **Cơ chế Kéo thả ghim (Drag Pin) trên bản đồ:**
  - Áp dụng **đồng nhất** cho cả việc ghim lại địa điểm thiếu tọa độ lẫn **mọi luồng gắn địa điểm** (thủ công, chỉnh sửa giao dịch, duyệt điểm dừng) khi không có GPS hoặc khi người dùng đã rời khỏi vị trí thực hiện giao dịch.
  - Cho phép người dùng di chuyển ghim tự do trên bản đồ (kết hợp ô tìm tên/địa chỉ khi có mạng) rồi bấm xác nhận tọa độ. Coi Android `Geocoder` là **nguồn hỗ trợ**, không mặc định luôn có kết quả hoặc luôn chạy offline.

### 4.3. Đặc tả kỹ thuật Lưới Pixel nhỏ vừa đủ (P1.5)

- **Hệ tọa độ:** Ô vuông lưới **Web Mercator**. Mức zoom cơ sở (ví dụ Z19/Z20, xấp xỉ ~35–45m cạnh ô quanh khu vực Việt Nam) được chốt lại sau benchmark thực tế ở GĐ 0; **ghi chú rõ kích thước thực tế trên mặt đất co giãn theo vĩ độ (`cos(lat)`)**.
- **Toán học tọa độ âm & biên:**
  - Dùng phép **chia sàn (`floor`)** khi tính ô cha quadtree (tránh lệch tâm do cắt phần nguyên về 0 với tọa độ âm).
  - Kẹp vĩ độ trong biên Web Mercator (`±85.05112878°`) và chuẩn hóa kinh độ vòng qua kinh tuyến `±180°`.
- **Múi giờ cho `firstVisitedDay`:** Lưu `uint16` số ngày kể từ `2024-01-01` theo **múi giờ địa phương tại thời điểm ghi nhận** (chấp nhận sai lệch ranh giới ngày nếu di chuyển qua múi giờ khác; ghi chú rõ ở phần giải thích Replay).
- **Lọc nhiễu & chống tô sai:** Loại bỏ điểm GPS có độ chính xác (`accuracy`) kém hơn ngưỡng đã kiểm chứng ở GĐ 0. **Ở giai đoạn đầu chỉ mở ô từ điểm đo đủ tin cậy, không tự nội suy qua các khoảng trống lớn**; hiển thị rõ trên UI rằng lớp pixel là dữ liệu vị trí ước tính.

### 4.4. Ranh giới 34 tỉnh Việt Nam & Đánh giá Google Play (P1.1, P1.6)

- **Ranh giới hành chính:** Danh mục và mã 34 tỉnh/TP Việt Nam tham chiếu **Quyết định 19/2025/QĐ-TTg** (hiệu lực 01/07/2025). Danh sách/mã **không** tự cung cấp đầy đủ polygon hình học. Nếu GĐ 2+ bổ sung nhận diện tỉnh tự động từ GPS, bắt buộc chốt trước: nguồn polygon, phiên bản, ngày hiệu lực, giấy phép phân phối trong `.ezplugin`, và quy tắc xử lý dữ liệu tự đánh dấu theo đơn vị cũ (63 tỉnh trước đây).
- **Chính sách Google Play & Gradle Flavor:** Việc bỏ `ACCESS_BACKGROUND_LOCATION` ở GĐ 0–2 chỉ **giảm phạm vi quyền khai báo**, **không** mặc định bảo đảm vượt qua duyệt Google Play nếu `FinaMapTrackingService` (foreground service) vẫn tiếp tục ghi khi app thu nhỏ hoặc khóa màn hình. Trước mọi đợt phát hành lên Play, cần:
  - Rà soát chính sách foreground service & vị trí nền hiện hành của Google Play.
  - Kiểm tra merged manifest của từng flavor (`github` vs `play`) và toàn bộ track APK/AAB trên Play Console.
  - Nếu tách flavor thực sự, quy định rõ `applicationId`, chữ ký phát hành và tác động lên dữ liệu/cập nhật người dùng.

---

## 5. Quy tắc Tài chính MVP (P1.3)

**Đã xác minh trong mã nguồn:**
- Bảng `Transactions` (`budget/lib/database/tables.dart` `L60-L66`, `L295-L365`) có `income`, `amount`, `paid`, `skipPaid`, `type` (`upcoming`, `subscription`, `repetitive`, `credit`, `debt`), `pairedTransactionFk` — **chưa có trường hoàn tiền riêng**.
- `PluginLedgerReadService` (`budget/lib/v2_features/plugins/services/plugin_ledger_read_service.dart` `L16-L19`) sử dụng quy tắc `paid && !skipPaid` và loại `_isTransferPair`.

**Quy tắc chốt cho MVP (đối chiếu nhất quán với báo cáo chính của app ở Gate C):**
- Chỉ tính **tổng chi gộp đã xác nhận**: `!tx.income && tx.paid && !tx.skipPaid`.
- **Loại trừ:** giao dịch chuyển khoản nội bộ (`pairedTransactionFk` không rỗng), giao dịch cho vay/đi vay (`credit` / `debt`), điều chỉnh số dư, và giao dịch đã xóa.
- **Đa tiền tệ & làm tròn:** quy đổi về tiền tệ chính của EZWallet theo **tỷ giá hiện tại của app**, thống nhất quy tắc làm tròn với màn hình thống kê chính.
- **Minh bạch trên UI:** ghi chú rõ *"Tổng chi gộp — MVP chưa tự trừ các khoản hoàn tiền"*. *(Hoàn tiền một phần/khác ngày/khác tiền tệ chỉ xem xét sau khi có mô hình dữ liệu hoàn tiền rõ ràng).*

---

## 6. Tận dụng kho Icon sẵn có (`0 KB` tài nguyên icon/logo thêm)

> *Lưu ý phạm vi:* **"0 KB thêm tài nguyên"** **chỉ nói về việc tái sử dụng kho icon/logo sẵn có**, không áp dụng cho tổng dung lượng code, thư viện (`flutter_map`, `latlong2`), tài nguyên ranh giới hay kích thước APK tăng thêm của tính năng FinaMap.

- **Tầng 1 — Logo thương hiệu chuỗi:** `BrandCatalogService` (`budget/lib/v2_core/brands/brand_catalog.dart` + **721 file `.webp` đã xác minh** tại `budget/assets/brands/img/`), hiển thị qua `BrandIconWidget` và lưu `brandId` trên `SavedPlace`.
- **Tầng 2 — Icon danh mục quán lẻ:** Bắt buộc render qua widget **`EzCategoryGraphic`** (`budget/lib/core/theme/ez_icon.dart` `L81-L130`) thay vì gọi trực tiếp `CategoryIconResolver`, để tự động ăn theo `AssetPackRuntime.activeIconPack` (`EzLucide`, `Material Symbols`, `Classic Color`, `Pro 3D`...). Kiểm thử hiển thị trên từng loại pack ở GĐ 1.
- **Tầng 3 — HUD & điều khiển:** `EzLucide` đơn sắc theo `budget/PLUGIN_DESIGN_GUIDE.md` (không emoji, không màu hex hardcode, `tabular-nums`, đường phân cách `0.75px`, tương thích đủ 5 theme). Gom cụm pin khi `zoom < 14`.

---

## 7. Ma trận Nhà cung cấp Bản đồ & POI

> *Chi phí vận hành:* Có thể đạt **0đ ở quy mô nhỏ** nếu đáp ứng điều kiện và quota miễn phí của nhà cung cấp; cần xác minh lại điều khoản & API key trước khi phát hành và chuẩn bị phương án khi hết quota/lỗi dịch vụ.

| Nhà cung cấp | Vai trò | Giấy phép / API Key & Quota | Attribution bắt buộc | Dữ liệu gửi ra ngoài | Giới hạn gọi & Fallback |
|---|---|---|---|---|---|
| **Local Saved Places + Nhập tay + Drag Pin** | Nguồn ưu tiên 0 & fallback cuối | Cục bộ, không quota | Không cần | Không gửi đi đâu | Khả dụng khi mất mạng; hỗ trợ lưu không tọa độ (*"Chưa xác định trên bản đồ"*) |
| **Android Native `Geocoder`** | Nguồn hỗ trợ reverse-geocoding | API hệ điều hành Android | Theo nền tảng | Tọa độ (do OS xử lý) | Background thread + timeout; **không mặc định luôn chạy offline hay luôn có kết quả** |
| **CARTO Basemaps (Positron / Dark Matter)** | Tile bản đồ nền Light/Dark | Yêu cầu **API key**; hạn mức miễn phí theo chính sách CARTO (xác minh lại ở Gate D) | **Bắt buộc** attribution CARTO & OpenStreetMap | Tile `(z, x, y)` và IP | Cache đĩa LRU 50 MB theo điều khoản; phương án đổi URL tile hoặc nền tối giản khi lỗi/hết quota |
| **OSM Overpass API** | Gợi ý POI bán kính ~150m khi mở chọn địa điểm | ODbL; giới hạn tải công cộng | **Bắt buộc** OpenStreetMap contributors | Tọa độ & bán kính 150m | Chỉ gọi **on-demand** (cấm gọi theo từng điểm GPS); cache đĩa ~50m; timeout + backoff; giới hạn số lần chuyển mirror (cấm lặp vô hạn) |
| **Photon (Komoot)** | Tìm tên quán tiếng Việt có/không dấu | Dịch vụ cộng đồng OSM (kiểm tra giới hạn ở Gate D) | **Bắt buộc** OSM / Photon | Từ khóa + tọa độ ưu tiên (nếu có quyền) | Debounce `>= 400ms`, rate limit, hủy request cũ; lỗi thì fallback local + Drag Pin / nhập tay |
| **Nominatim công cộng** | Fallback cuối (cân nhắc giữ/bỏ ở Gate D) | Usage policy: **tối đa 1 req/giây toàn ứng dụng** | **Bắt buộc** User-Agent + attribution OSM | Từ khóa hoặc `(lat, lng)` | **Cấm autocomplete**, **cấm gọi hàng loạt theo điểm GPS**; nếu không kiểm soát được tổng lưu lượng toàn app thì bỏ hẳn khỏi production |

---

## 8. Lộ trình 4 Giai đoạn & 4 Cổng Kiểm chứng Giai đoạn 0

### Giai đoạn 0 — Kiểm chứng kỹ thuật (bắt buộc vượt qua trước GĐ 1)

| Cổng | Kịch bản kiểm chứng bắt buộc | Điều kiện ĐẠT |
|---|---|---|
| **Gate A — Đồng bộ** | 1. Hai máy thêm dữ liệu khác nhau khi offline.<br>2. Hai máy cùng sửa 1 địa điểm (`pl:`).<br>3. Một máy xóa, máy kia sửa khi chưa biết lệnh xóa (xác nhận LWW theo HLC).<br>4. Xóa toàn bộ trên A khi B có shard epoch cũ chưa từng sync.<br>5. Máy mới + máy cũ chạy cả compaction và dọn changelog rồi đồng bộ lại.<br>6. Crash/lỗi giả lập giữa ghi dữ liệu, ghi changelog và đóng băng/mở bucket mới.<br>7. Restore backup cũ sau khi đã xóa. | Kết quả khớp đúng quy tắc đã chốt; không mất dữ liệu ngoài ý muốn và không nhân đôi qua sync lặp. |
| **Gate B — Quyền riêng tư & Backup** | 1. Tắt sync FinaMap trước khi tạo dữ liệu.<br>2. Tạo địa điểm và lịch sử.<br>3. Chạy mọi đường Delta Sync và Backup thông thường.<br>4. Kiểm tra thực tế dữ liệu nào đã lên Drive.<br>5. Backup trên A (đang bật ghi) → restore trên B.<br>6. Kiểm tra `settings.dart`, `noBackupFilesDir`, merged manifest Android Auto Backup. | Hành vi thực tế khớp hoàn toàn mô tả cho người dùng; máy B không tự bật ghi vị trí sau restore. |
| **Gate C — Tài chính** | Bộ dữ liệu mẫu gồm: chi thường, chuyển khoản nội bộ, thu nhập, điều chỉnh số dư, giao dịch chưa thanh toán (`upcoming`/`repetitive`), cho vay/nợ (`credit`/`debt`), hoàn tiền một phần, 2 loại tiền & thay đổi tỷ giá, giao dịch bị xóa/đổi địa điểm. | Tổng hiển thị giải thích được từng đồng và nhất quán quy tắc EZWallet. |
| **Gate D — Provider & Android** | 1. Kiểm tra điều khoản provider, API key, quota, attribution.<br>2. Test mất mạng, không GPS, chỉ có `COARSE_LOCATION`, Drag Pin.<br>3. Kiểm tra merged manifest từng flavor.<br>4. Kiểm tra foreground service khi app thu nhỏ và máy khóa.<br>5. Đo pin, RAM, APK, thời gian khởi động & FPS trên thiết bị thật (đồng thời đo kích thước nén bucket pixel thực tế). | Bộ provider/quyền khả thi; chốt được ngưỡng bucket `<= 44–48 KiB`, mức zoom cơ sở lưới pixel và giới hạn quota plugin. |

### Giai đoạn 1 — MVP: Bản đồ Chi tiêu (`FinaMap`)
- Mở rộng `PluginKind.featureModule` (`budget/lib/v2_features/plugins/models/plugin_manifest.dart`), `plugin_package_validator.dart`, `plugin_dao.dart` (Transactional Outbox + điều chỉnh giới hạn key cho `fina-map` chính thức), `FeatureModuleRuntime` (máy trạng thái 5 mức).
- Tab động kéo-thả dùng hằng số index kế tiếp sau `19` (ở commit tham chiếu là `20`) trên `FadeIndexedStack` bọc `LazyIndexedStack` (`budget/lib/widgets/navigationFramework.dart`); cập nhật `navBarIconsData.dart`, `customize_nav_bar_page.dart`, `extended_utilities_page.dart`, `tablet_floating_nav_shell.dart`, `plugins_hub_page.dart`.
- Màn hình `FinaMapPage` bản đồ nền (có attribution), danh sách địa điểm, gợi ý vị trí khi mở app (nếu cấp quyền foreground), nhập tay không tọa độ (*"Chưa xác định trên bản đồ"*), **Drag Pin** trên bản đồ, tab **Cần duyệt** hiển thị **`"Giao dịch cần ghim lại địa điểm"`**.
- Gắn 1 hoặc nhiều giao dịch đã có sau khi người dùng xác nhận; xóa địa điểm (hỏi xóa kèm giao dịch, notice offline); tự dọn địa điểm khi xóa hết giao dịch gắn kèm.
- Hiển thị tổng chi gộp đã xác nhận (kèm ghi chú chưa tự trừ hoàn tiền), icon 2 tầng (`BrandCatalogService` + `EzCategoryGraphic` + `EzLucide`), công tắc Delta Sync riêng + cảnh báo Backup `.sqlite` + 4 nút kiểm soát dữ liệu riêng biệt + trạng thái `missing_files`.
- **Chưa làm ở GĐ 1:** theo dõi nền, lưới pixel/replay, dwell, Voice, OCR, tạo hàng loạt, `% diện tích m²`.

### Giai đoạn 2 — Bản đồ Khám phá Pixel
- Ghi vị trí khi mở tab FinaMap hoặc khi người dùng chủ động bắt đầu phiên ghi (`FinaMapTrackingService` với `foregroundServiceType="location"`, thông báo cố định & nút dừng rõ ràng).
- `PixelGridEngine` (đặc tả Mục 4.3), bucket append-only `px:<finamapDeviceId>:e<epoch>:y<YYYY>:<part>`, `clearEpoch` khi xóa lịch sử.
- **Replay mở ô pixel theo ngày** (`firstVisitedDay`, `1x / 3x / 10x`, mô tả rõ không phải đường đi theo phút).
- Đánh dấu thủ công **34 tỉnh/TP Việt Nam (QĐ 19/2025/QĐ-TTg)** & danh sách quốc gia (tách bạch nguồn GPS vs tự đánh dấu; hoãn `% diện tích m²`).
- Đo lại pin, FPS, RAM và dung lượng trên máy yếu & máy phổ thông.

### Giai đoạn 3 — Tự động hóa chọn lọc *(chỉ sau khi GĐ 1–2 ổn định thực tế)*
- **Liên kết bền vững Thông báo ngân hàng:** Đã xác minh `FinanceNotificationListener.kt` chỉ lọc theo app gửi & làm sạch nội dung; `native_queue_bridge.dart` sinh `pendingId` mới và ACK `queueId` ngay. Thiết kế bảng ánh xạ bền vững **`queueId → pendingId → transactionPk`** lưu xong **trước khi** gọi `ackPendingNotifications`; xử lý trùng/đến muộn/rollback khi lưu liên kết lỗi. Mặc định chỉ gợi ý, không tự gắn vào chuyển khoản/thu nhập/giao dịch online.
- **Voice & OCR tùy chọn:** Trích xuất địa điểm là bước bổ sung, **không chặn ghi giao dịch**, **không phá fast-path offline** của `VoiceTransactionParser`; gửi danh sách quán quen lên AI chỉ khi người dùng bật opt-in và được thông báo. Hiện notice *"Chưa ghi nhận được địa điểm - Hãy nhập nơi bạn giao dịch"* khi Voice có tên quán nhưng chưa khớp.
- **Dwell clustering, Tạo giao dịch hàng loạt & Heatmap nâng cao** (quy định rõ rollback hay xử lý từng dòng khi 1 dòng lỗi).
- **Theo dõi nền tùy chọn (chỉ trên flavor `github`):** Đánh giá lại giá trị, pin, riêng tư và chính sách trước khi triển khai.

---

## 9. Bảng đối chiếu mã nguồn đã xác minh (Commit `42336a35a889e93df7c4fbcd3720d6a48405c61a`)

| Phân hệ | Đường dẫn tương đối trong repo | Ghi chú đã xác minh |
|---|---|---|
| Đồng bộ LWW | `budget/lib/v2_data/sync/ledger_snapshot.dart` (`L72-L79`, `L135-L156`) | `winsOver` & `applyOps` áp dụng LWW theo `(hlcTimestamp, opId)` |
| Đồng bộ Delta & Compact | `budget/lib/v2_data/sync/delta_sync_engine.dart` (`L320-L365`, `L541-L550`) | Compact ghi snapshot và xóa file changelog đã compact |
| Backfill, Snapshot & `missing_files` | `budget/lib/v2_data/db/drift_delta_store.dart` (`L200-L219`, `L610-L623`, `L2187-L2233`) | Duyệt toàn bộ `PluginStorageEntries`; đánh dấu `missing_files` trên máy mới |
| Ghi changelog & `deviceId` | `budget/lib/v2_data/sync/v2_changelog_recorder.dart` (`L12-L23`, `L63-L95`) | Lấy từ `clientID`; bắt/bỏ qua lỗi ghi changelog |
| Backup `.sqlite` Drive | `budget/lib/widgets/accountAndBackup.dart` (`L379-L420`) | Upload toàn bộ file `.sqlite` |
| Backup `SharedPreferences` | `budget/lib/struct/settings.dart` (`L187-L205`, `L599-L669`) | Loại trừ một số key (gồm `clientID`), xuất phần còn lại vào backup |
| Kho & quota plugin | `budget/lib/v2_data/plugins/plugin_tables.dart`, `budget/lib/v2_data/plugins/plugin_dao.dart` (`L170-L242`) | Giới hạn `64 KiB`/value UTF-8, `100` key, `2 MiB`/plugin; ghi changelog ngoài transaction |
| Manifest & gỡ plugin | `budget/lib/v2_features/plugins/models/plugin_manifest.dart` (`L13-L30`), `budget/lib/v2_features/plugins/services/plugin_manager.dart` (`L411-L423`) | Chưa có `feature_module`/quyền vị trí; đã hỗ trợ `uninstall(..., deleteData: ...)` |
| Đọc sổ plugin | `budget/lib/v2_features/plugins/services/plugin_ledger_read_service.dart` (`L16-L19`) | Quy tắc tham khảo `paid && !skipPaid`, loại chuyển khoản có cặp |
| Bảng `Transactions` | `budget/lib/database/tables.dart` (`L60-L66`, `L295-L365`) | `schemaVersionGlobal = 50`; chưa có cột hoàn tiền riêng |
| Queue thông báo | `budget/android/app/src/main/kotlin/com/sangditoive/ezwallet/FinanceNotificationListener.kt` (`L69-L90`), `budget/lib/v2_data/parsers/native_queue_bridge.dart` (`L265-L287`, `L373-L393`) | Sinh `pendingId` mới và ACK `queueId` ngay |
| Icon Pack & Logo | `budget/lib/core/theme/ez_icon.dart` (`L81-L130`), `budget/lib/core/theme/category_icon_resolver.dart`, `budget/assets/brands/img/` | Phải dùng `EzCategoryGraphic` để ăn theo pack; có 721 file `.webp` |
| Điều hướng | `budget/lib/widgets/navigationFramework.dart` (`L389-L416`, `L1170-L1189`), `budget/lib/v2_features/settings_auto/customize_nav_bar_page.dart` | `FadeIndexedStack` bọc `LazyIndexedStack`; 8 tab tùy chỉnh; index kế tiếp hiện là `20` |
| Voice fast-path | `budget/lib/v2_core/voice/voice_transaction_parser.dart` (`L312-L361`) | Nhánh bỏ qua AI khi phân tích local đủ rõ |
| Cấu hình Android | `budget/android/app/build.gradle` (`L32-L45`, `L101-L111`), `budget/android/app/src/main/AndroidManifest.xml` | `minSdk 23`, `targetSdk 34`, đã có sẵn `androidx.work:work-runtime-ktx:2.9.0` |

---

## 10. Chỉ tiêu cần đo kiểm & Kiểm thử bắt buộc

### 10.1. Chỉ tiêu cần đo kiểm (không coi là kết quả đã chứng minh)
- Kích thước APK tăng thêm so với baseline khi tích hợp `flutter_map`, `latlong2` và dữ liệu ranh giới.
- Thời gian mở app (cold start) và bộ nhớ RAM (trước khi mở tab, sau khi mở tab — lưu ý `LazyIndexedStack` giữ widget sau lần mở đầu).
- FPS thực tế trên máy yếu & máy phổ thông khi pan/zoom với nhiều ô pixel, cụm pin và logo thương hiệu.
- Kích thước byte UTF-8 thực tế của bucket pixel sau `RLE/delta + gzip + base64 + JSON wrapper` (kiểm chứng ngưỡng `<= 44–48 KiB`).
- Mức tiêu thụ pin của phiên ghi chủ động (GĐ 2) và theo dõi nền (nếu làm ở GĐ 3).
- Độ trễ, tỷ lệ lỗi và lượng request thực tế của các provider POI.

### 10.2. Danh sách kiểm thử bắt buộc
1. **Đồng bộ & Dữ liệu:** Hai máy thêm/sửa khác nhau khi offline; cùng sửa một địa điểm; xóa vs sửa (kiểm chứng LWW theo HLC); xóa toàn bộ lịch sử trên A khi B có shard `epoch` cũ; máy mới + máy cũ chạy compaction & dọn changelog; lỗi/crash giữa transaction ghi dữ liệu + outbox changelog và khi đóng băng bucket; restore backup cũ sau khi xóa; đồng bộ lặp lại không mất/nhân đôi; `missing_files` trên máy mới.
2. **Quyền, Backup & Vòng đời Plugin:** Tắt sync FinaMap trước khi tạo dữ liệu và kiểm tra thực tế mọi đường Delta Sync + Backup `.sqlite`; bật ghi trên A → backup → restore trên B → B không tự bật ghi; từ chối quyền, chỉ cấp vị trí tương đối, thu hồi quyền trong Settings; tắt plugin khi đang ghi; reboot/force-stop/tiết kiệm pin; gỡ plugin với `deleteData = false` và `true`; kiểm tra 5 trạng thái vòng đời và render icon trên từng loại Icon Pack.
3. **Độ đúng Tài chính & Quy tắc Địa điểm:** Chuyển khoản nội bộ, thu nhập, điều chỉnh số dư, giao dịch chưa thanh toán, cho vay/nợ, hoàn tiền một phần, đa tiền tệ & đổi tỷ giá; xóa giao dịch cuối cùng của địa điểm (tự động xóa địa điểm); xóa địa điểm (không tích vs tích xóa kèm giao dịch, khi online & offline); lưu địa điểm không tọa độ → hiện `"Giao dịch cần ghim lại địa điểm"` ở tab Cần duyệt → kéo ghim (Drag Pin) xác nhận; *(GĐ 3)* thông báo đến muộn/trùng và ánh xạ bền vững trước ACK, tạo hàng loạt lỗi 1 dòng.
4. **Hiệu năng, Provider & Riêng tư:** Test mất mạng, hết quota tile/POI, provider timeout (backoff không lặp vô hạn, nhập tay & Drag Pin luôn dùng được); kiểm tra logcat & crash report xác minh không xuất hiện tọa độ thô, tên quán, địa chỉ hay nội dung giao dịch nhạy cảm trong log thông thường; kiểm tra hiển thị đủ 5 theme theo `budget/PLUGIN_DESIGN_GUIDE.md`.
