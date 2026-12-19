# AUDIT.md — Phase 0: Khảo sát mã nguồn EZWallet cho "Pro Experience"

> **Ngày khảo sát:** 2026-12-19  
> **Trạng thái:** Chỉ khảo sát + nạp 8 file `lib/core/` (chưa ghép vào app, chưa sửa mã app hiện có, chưa push/release lên `main`).  
> **Môi trường:** Flutter `3.19.6` (stable), Dart `3.3.4`, branch git hiện tại: `main` (`6091869`).  
> **Tổng file Dart khảo sát (trừ `*.g.dart`):** `307` file trong `finance_app/budget/lib/`.

---

## 0. Kết quả nạp 8 file `lib/core/` & sửa lỗi ban đầu

Đã tải đủ 8 file từ thư mục Google Drive `EZwallet_gemini` và đặt đúng theo header `// Path:` trong `finance_app/budget/`:

| File | Đường dẫn | Thay đổi sau khi đặt |
|---|---|---|
| `haptic_service.dart` | `lib/core/haptics/haptic_service.dart` | **Tách cờ Reduce Motion**: xoá `respectSystemReduceMotion` khỏi `HapticSettings`, xoá tham số `BuildContext? context` và kiểm tra `MediaQuery.disableAnimationsOf(context)` trong `HapticService.play()`, bỏ import `package:flutter/widgets.dart`. |
| `motion_tokens.dart` | `lib/core/motion/motion_tokens.dart` | Xoá import thừa `package:flutter/physics.dart` (`unnecessary_import`). **Giữ** `respectSystemReduceMotion` trên `MotionSettings` (chỉ áp dụng cho animation). |
| `pressable.dart` | `lib/core/motion/pressable.dart` | Bỏ `context: context` khi gọi `hapticsOf(context).play(...)` (2 chỗ). |
| `motion_primitives.dart` | `lib/core/motion/motion_primitives.dart` | Bỏ `context: context` khi gọi `hapticsOf(context).play(...)` (2 chỗ: `ShakeError`, `ProSuccessCheck`). |
| `motion_navigation.dart` | `lib/core/motion/motion_navigation.dart` | Sửa lỗi Flutter 3.19.6 (`sheetAnimationStyle` chưa tồn tại trước Flutter 3.22) bằng `_ProModalBottomSheetRoute<T> extends ModalBottomSheetRoute<T>` override `transitionDuration`/`reverseTransitionDuration` và cập nhật duration sau `super.createAnimationController()`. Bỏ `context: context` khi gọi `.play(...)` (2 chỗ). |
| `motion_controls.dart` | `lib/core/motion/motion_controls.dart` | Không cần sửa. |
| `pro_tokens.dart` | `lib/core/theme/pro_tokens.dart` | Không cần sửa. |
| `pro_surface_decoration.dart` | `lib/core/theme/pro_surface_decoration.dart` | Không cần sửa. |

- **Kết quả `flutter analyze --no-pub lib/core`:** `No issues found! (ran in 2.1s)` (trước khi sửa có 1 error `undefined_named_parameter` cho `sheetAnimationStyle` và 1 info `unnecessary_import`).
- **Lưu ý nhỏ về `motion_navigation.dart`:** Trên Flutter 3.19.6, `_ModalBottomSheet` cố định `_modalBottomSheetCurve = decelerateEasing`, không ghi đè curve được nếu không chép lại `ModalBottomSheetRoute`. Khi nào nâng Flutter >= 3.22 có thể quay lại `sheetAnimationStyle`.
- **Xác nhận tách Reduce Motion khỏi Haptics:** Quét toàn bộ `lib/core/**/*.dart` xác nhận `respectSystemReduceMotion` và `MediaQuery.disableAnimationsOf` **chỉ còn** trong `lib/core/motion/motion_tokens.dart`. Haptics hiện chỉ phụ thuộc `HapticSettings.enabled` và `HapticSettings.intensity`. *(Lưu ý: Master Prompt dòng 25 và mục 4 có ghi "khi tắt Reduce Motion thì không rung"; đã ưu tiên yêu cầu mới nhất của bạn là tách cờ Reduce Motion khỏi haptics.)*

---

## 1. Cấu trúc dự án, Dependencies, State Management, Theme & Settings

### 1.1 `pubspec.yaml` (`finance_app/budget/pubspec.yaml`)
- **Phiên bản app:** `5.9.4+2446` (lưu ý quy tắc release trong `AGENTS.md`: luôn build universal APK, không `--split-per-abi`).
- **Dart SDK:** `>= 3.0.0`.
- **Thư viện animation / UI đáng chú ý đã có sẵn:**
  - `animations: ^2.0.11`
  - `simple_animations: ^5.0.2`, `sa3_liquid: ^1.0.1`
  - `shimmer: ^3.0.0`, `confetti: ^0.7.0`, `animated_fractionally_sized_box: ^2.0.1`
  - `fl_chart: ^0.68.0`
  - `flutter_displaymode: ^0.6.0` (chỉnh tần số quét cao `setHighRefreshRate()`)
  - `gradient_borders: ^1.0.1`
  - `system_theme: ^3.0.0`
  - `sliding_sheet` (local modified package), `implicitly_animated_reorderable_list` (local modified package)
  - `easy_localization: ^3.0.7`
- **Chưa có:** `flutter_animate`, `lottie`, `rive`, `vibration` (phù hợp định hướng ưu tiên API Flutter có sẵn).
- **Fonts đã đóng gói:** `Inter` (mặc định, đủ dấu tiếng Việt), `RobotoCondensed`, `Inconsolata`, `Icons`, và các font cũ (`Avenir`, `DMSans`, `Metropolis` — tự động remap về `Inter` trong `lib/struct/settings.dart:36-51`).

### 1.2 Cấu trúc thư mục `lib/`
- `lib/main.dart`: entry point, bootstrap `SharedPreferences`, Drift DB, `ProviderScope`, `MaterialApp`, `AppBackground`, `DistortionWaveHost`, `SplashIntroOverlay`.
- `lib/colors.dart`: `AppColors` (`ThemeExtension`), `getColor()`, `getLightTheme()`, `getDarkTheme()`, `getColorScheme()`, `getEffectiveThemeMode()`, `getSystemUiOverlayStyle()`, `CustomColorTheme`.
- `lib/database/`: Drift SQLite (`tables.dart`, `tables.g.dart`, `schema_versions.dart`, `platform/`). **Bất khả xâm phạm.**
- `lib/struct/`: `settings.dart`, `defaultPreferences.dart`, `navBarIconsData.dart`, `currencyFunctions.dart`, `syncClient.dart`, `upcomingTransactionsFunctions.dart`, v.v.
- `lib/pages/`: ~52 màn hình gốc kế thừa từ Cashew (bao gồm `lib/pages/homePage/` với 13 file).
- `lib/widgets/`: ~95 widget dùng chung (`bottomNavBar.dart`, `navigationFramework.dart`, `openBottomSheet.dart`, `openPopup.dart`, `tappable.dart`, `pullDownToRefreshSync.dart`, `selectAmount.dart`, `transactionEntry/`, `framework/`, `util/`).
- `lib/v2_core/`: `ai/`, `auth/`, `brands/`, `config/`, `localization/`, `responsive/`, `theme/` (`app_background_themes.dart`, `app_theme_tokens.dart`, `notion_tokens.dart`, `v2_theme.dart`), `update/`, `widgets/` (`app_background.dart`, `app_frosted_header.dart`, `distortion_wave.dart`, `liquid_glass.dart`, `splash_intro_overlay.dart`).
- `lib/v2_data/`: parser thông báo native, sync delta, changelog recorder. **Bất khả xâm phạm.**
- `lib/v2_features/`: `charts/` (10 file), `home/` (`ezwallet_tabs.dart`, `quick_add_bar.dart`, `v2_shell_screen.dart`), `import/`, `inbox_swipe/` (5 file), `more/` (`extended_utilities_page.dart`), `receipt_ocr/` (8 file), `settings_auto/` (`android_permissions_page.dart`, `appearance_gallery_block.dart`, `customize_nav_bar_page.dart`), `widgets/` (home screen widgets).
- `lib/core/`: **mới thêm 8 file** (chưa được import ở bất kỳ file nào bên ngoài `lib/core/`).

### 1.3 State Management
Ứng dụng đang dùng **3 cơ chế song song**:
1. **Map toàn cục + `SharedPreferences`:** `appStateSettings` (`lib/struct/settings.dart:29`) + hàm `updateSettings()` (`lib/struct/settings.dart:293`) + rebuild toàn `MaterialApp` qua `appStateKey.currentState?.refreshAppState()` (`lib/main.dart:115,133`).
2. **Riverpod (`flutter_riverpod: ^2.5.1`):** `ProviderScope` ở `lib/main.dart:98`, dùng chủ yếu cho các module V2 (auth, sync, OCR, inbox swipe, charts, in-app update, `v2ThemeModeProvider`).
3. **Provider (`provider: ^6.1.2`):** khai báo trong `pubspec.yaml`, còn tồn tại cục bộ ở một số phần cũ.

### 1.4 Nơi khai báo `ThemeData`
- `lib/colors.dart:681` — `getLightTheme()` (gắn `extensions: [AppColors, AppThemeTokens]`, `scaffoldBackgroundColor: Colors.transparent`, `useMaterial3: true`, `typography: Typography.material2014()`).
- `lib/colors.dart:790` — `getDarkTheme()` (gắn `extensions: [AppColors, AppThemeTokens]`).
- `lib/colors.dart:650` — `generateThemeDataWithExtension()`.
- `lib/colors.dart:615` — `CustomColorTheme` (ghi đè `Theme` cục bộ theo `accentColor`).
- `lib/v2_core/theme/v2_theme.dart:283,311` — `V2Theme.light()` và `V2Theme.amoledDark()` (dùng riêng bởi `V2ThemeHost` trong `lib/v2_features/home/v2_shell_screen.dart:105`).
- `lib/main.dart:157-164` — `MaterialApp` dùng `themeAnimationDuration: 300ms`, `themeAnimationCurve: Curves.easeInOut`, `themeMode: getEffectiveThemeMode()`.

### 1.5 Nơi lưu cài đặt
- **Lưu cục bộ chính (không đụng DB chính):** `SharedPreferences` key `'userSettings'` (chuỗi JSON của `appStateSettings`), đọc/ghi trong `lib/struct/settings.dart:56,184,304,366`.
- **Backup tuỳ chọn vào DB:** `backupSettings()` (`lib/struct/settings.dart:464`) ghi `userSettings` JSON vào bảng `AppSettings`. Khi làm Phase 2 nên giữ toàn bộ key mới trong `appStateSettings` / `SharedPreferences` (và khai báo mặc định trong `lib/struct/defaultPreferences.dart`) để tự tương thích mà không cần đổi schema DB.
- **Các key liên quan theme/motion/haptics hiện có (`lib/struct/defaultPreferences.dart`):**
  - Theme & nền: `"theme"` (`"system"`), `"accentColor"` (`0xFF0075DE`), `"accentSystemColor"` (`false`), `"appBackgroundTheme"` (`"none"`), `"materialYou"` (`false`), `"forceFullDarkBackground"` (`false`), `"disableShadows"` (`false`), `"increaseTextContrast"` (`false`), `"widgetTheme"` (`"system"`).
  - Animation: `"numberCountUpAnimation"` (`true`), `"appAnimations"` (`AppAnimations.all.index`), `"animationSpeed"` (`1.0` — áp dụng qua `timeDilation` tại `lib/struct/settings.dart:156`), `"batterySaver"` (`false`).
  - Haptics (đều mặc định `false`): `"numberPadHapticFeedback"`, `"savingHapticFeedback"`, `"closeNavigationHapticFeedback"`, `"tabNavigationHapticFeedback"`.

---

## 2. Năm theme hiện có & Hệ thống nền (Background)

Định nghĩa tại `lib/v2_core/theme/app_background_themes.dart`, token tại `lib/v2_core/theme/app_theme_tokens.dart`, render bởi `AppBackground` (`lib/v2_core/widgets/app_background.dart`, đặt ở đáy `Stack` trong `lib/main.dart:175`), giao diện chọn tại `AppearanceGalleryBlock` (`lib/v2_features/settings_auto/appearance_gallery_block.dart`, nhúng trong `lib/pages/settingsPage.dart:439`).

| # | `storageKey` | Tên (VI / EN) | Brightness | `bgBase` → Stops | `accent` | Cách lưu |
|---|---|---|---|---|---|---|
| 0 | `none` | Màu tĩnh / Solid Color | Theo `theme` | Light `#F6F5F4` / Dark `#0E121B` hoặc `#000000` (`forceFullDarkBackground`) | `accentColor` (mặc định `#0075DE`) | `appBackgroundTheme = "none"` |
| 1 | `aurora` | Cực quang / Aurora | `dark` | `#0E1424` → `#12182A` → `#161C2E` | `#3CE3B4` | `appBackgroundTheme = "aurora"` |
| 2 | `lightRays` | Tia nắng / Champagne | `light` | `#FCF9F2` → `#F7F1E2` → `#F2E9D6` | `#965D00` | `appBackgroundTheme = "lightRays"` |
| 3 | `grainGradient` | Hoàng hôn / Warm Sunset | `light` | `#FCF8F5` → `#F7EEE8` → `#F2E5DD` | `#B34729` | `appBackgroundTheme = "grainGradient"` |
| 4 | `ditherGradient` | Retro Dither / Lavender Mist | `light` | `#F8F7FC` → `#EFEDF7` → `#E8E4F3` | `#5E3FD9` | `appBackgroundTheme = "ditherGradient"` |
| 5 | `leafShade` | Bóng lá / Mint Sage | `light` | `#F5FBF8` → `#ECF5F0` → `#E4EFEA` | `#0C755B` | `appBackgroundTheme = "leafShade"` |

### Các điểm lỗi / không đồng bộ tìm thấy
1. **`getEffectiveThemeMode()` ép `ThemeMode` khi chọn bất kỳ theme nền nào** (`lib/colors.dart:345-354`): nếu `activeSpec != null`, hàm trả cứng `ThemeMode.dark` (`aurora`) hoặc `ThemeMode.light` (4 theme còn lại), bỏ qua thiết lập `system/light/dark` của người dùng.
2. **Đổi `ThemeSettingsDropdown` âm thầm tắt theme nền** (`lib/pages/settingsPage.dart:703-709`): chọn Sáng/Tối/Hệ thống tự reset `appBackgroundTheme` về `'none'`.
3. **2 hàm `SystemUiOverlayStyle` khác nhau**: `tokens.systemUiOverlayStyle` (`lib/v2_core/theme/app_theme_tokens.dart:60-71`) dùng `systemNavigationBarColor: Colors.transparent`, còn `getSystemUiOverlayStyle()` (`lib/colors.dart:549-578`) tính màu thanh điều hướng đặc qua `getBottomNavbarBackgroundColor()`.
4. **`CustomColorTheme` lệch giữa `ColorScheme` và `AppThemeTokens`** (`lib/colors.dart:615-648`): sinh `ColorScheme.fromSeed` mới nhưng chỉ `copyWith(accent:)` lên `AppThemeTokens`.
5. **Tồn tại 4 tầng token song song**: `AppColors` (Cashew legacy), `AppThemeTokens` (active theme), `V2Colors` (`v2_theme.dart`), `NotionColors` (`notion_tokens.dart`), cộng thêm `ProTokens` mới thêm. Dễ gây lệch màu giữa trang cũ (`lib/pages/`) và trang mới (`lib/v2_features/`).
6. **`v2ThemeModeProvider` tách rời hoàn toàn** (`lib/v2_features/home/v2_shell_screen.dart:29`): mặc định cứng `ThemeMode.light`, không đọc `appStateSettings["theme"]`.
7. **`AppBackground.includeGrain` không được sử dụng** (`lib/v2_core/widgets/app_background.dart:12`).
8. **`waveOrigin` trong `AppearanceGalleryBlock` bị bỏ không** (`lib/v2_features/settings_auto/appearance_gallery_block.dart:56,71,324,536`): tham số được truyền vào nhưng không kích hoạt `DistortionWaveHost`.
9. **77 lời gọi `HapticFeedback.*` trực tiếp ngoài `HapticService`** (chi tiết ở mục 3.2), bao gồm `V2Motion` (`v2_theme.dart:23-25`), `AppearanceGalleryBlock` (`57, 72`), `openBottomSheet.dart:201` (có nguy cơ rung lặp khi sheet chạm đỉnh trên Android), `pullDownToRefreshSync.dart:118,130` (rung `heavyImpact` 2 lần cho 1 lượt kéo).
10. **Cảnh báo `getDarkTheme()` thiếu `inputDecorationTheme` / `segmentedButtonTheme` / `filledButtonTheme`** so với `getLightTheme()` (`lib/colors.dart:721-777` vs `790-841`) — nên đồng bộ ở Phase 2/5.

---

## 3. Kiểm kê màu / bóng / gradient / viền hard-code & `HapticFeedback`

### 3.1 Tổng quan toàn repo (`307` file Dart, trừ `*.g.dart` và `lib/core/`)
- **Tổng số file có hard-code:** `127` file.
- **Tổng số lần xuất hiện (tính cả `lib/core/`):** `Colors.*` = `680`, `Color(0x...)` = `649`, `Border` = `139`, `LinearGradient` = `46`, `BoxShadow` = `28`.

#### Top 30 file hard-code nhiều nhất (không tính `lib/core/`)

| Tổng | File | Chi tiết (Hex / Named / Border / Shadow / Gradient) | Dòng mẫu |
|---:|---|---|---|
| 175 | `lib/v2_features/more/extended_utilities_page.dart` | 152 / 11 / 10 / 1 / 1 | Hex: `81,83,88`; Named: `57,668,676`; Border: `284,447,576`; Grad: `649`; Shadow: `666` |
| 127 | `lib/colors.dart` | 14 / 113 / 0 / 0 / 0 | Named: `17,42,45,46,59`; Hex: `71,75,304,411,422,436` |
| 78 | `lib/v2_features/receipt_ocr/ocr_scanner_page.dart` | 26 / 41 / 10 / 0 / 1 | Hex: `590,644,664`; Named: `668,677,684`; Border: `643,717,750`; Grad: `811` |
| 70 | `lib/v2_core/theme/app_background_themes.dart` | 70 / 0 / 0 / 0 / 0 | Định nghĩa token 5 theme nền (`49..183`) |
| 69 | `lib/v2_features/settings_auto/customize_nav_bar_page.dart` | 42 / 20 / 6 / 1 / 0 | Hex: `271..281`; Named: `296,311,647`; Border: `361,450,682`; Shadow: `991` |
| 65 | `lib/v2_features/widgets/widgets_gallery_page.dart` | 51 / 7 / 6 / 0 / 1 | Hex: `111,113,115`; Named: `111,325,398`; Border: `186,223,327`; Grad: `340` |
| 63 | `lib/v2_features/settings_auto/appearance_gallery_block.dart` | 22 / 30 / 8 / 3 / 0 | Hex: `33..38`; Named: `138,139,213`; Border: `149,212,335`; Shadow: `345,632,706` |
| 59 | `lib/v2_core/widgets/liquid_glass.dart` | 13 / 36 / 0 / 5 / 5 | Named: `169,176,177`; Shadow: `193,198,238`; Hex: `209..216`; Grad: `266,283,443` |
| 46 | `lib/v2_core/brands/brand_widgets.dart` | 3 / 38 / 5 / 0 / 0 | Named: `32,37,38`; Border: `35,101,232`; Hex: `411,412` |
| 43 | `lib/v2_features/home/quick_add_bar.dart` | 8 / 28 / 4 / 2 / 1 | Named: `47,154,160`; Hex: `149,167,413`; Border: `151,248,415`; Shadow: `159,166`; Grad: `330` |
| 39 | `lib/widgets/bottomNavBar.dart` | 15 / 18 / 1 / 1 / 4 | Hex: `195,272..278`; Named: `195,298,300`; Grad: `267,294,355,738`; Border: `370`; Shadow: `377` |
| 28 | `lib/pages/addTransactionPage.dart` | 1 / 21 / 6 / 0 / 0 | Named: `546,1166,1172`; Hex: `1160`; Border: `1730,1848,1948` |
| 28 | `lib/v2_features/inbox_swipe/inbox_swipe_page.dart` | 11 / 12 / 5 / 0 / 0 | Named: `34,197,281`; Hex: `36,282,287`; Border: `294,360,414` |
| 27 | `lib/v2_core/theme/app_theme_tokens.dart` | 20 / 6 / 0 / 1 / 0 | Định nghĩa token (`47,48,53,90..122`) |
| 26 | `lib/v2_core/theme/notion_tokens.dart` | 23 / 1 / 2 / 0 / 0 | Định nghĩa token (`13..18,163,166,181`) |
| 21 | `lib/v2_core/theme/v2_theme.dart` | 16 / 3 / 1 / 1 / 0 | Định nghĩa token (`78..83,292,320,374,381`) |
| 19 | `lib/v2_core/widgets/distortion_wave.dart` | 16 / 3 / 0 / 0 / 0 | Hex: `303..323`; Named: `1309,1319,1441` |
| 18 | `lib/pages/premiumPage.dart` | 2 / 15 / 0 / 0 / 1 | Named: `65,96,199`; Grad: `1244`; Hex: `1287,1288` |
| 17 | `lib/v2_features/inbox_swipe/tinder_card_swiper.dart` | 7 / 8 / 2 / 0 / 0 | Named: `175,178,182`; Hex: `177,179,180`; Border: `192,331` |
| 17 | `lib/widgets/selectColor.dart` | 0 / 11 / 5 / 0 / 1 | Named: `63,66,153`; Border: `315,323,366`; Grad: `510` |
| 14 | `lib/v2_features/inbox_swipe/quick_edit_sheet.dart` | 7 / 4 / 3 / 0 / 0 | Hex: `146,147,152`; Named: `149,151,199`; Border: `180,275,313` |
| 11 | `lib/struct/defaultCategories.dart` | 0 / 11 / 0 / 0 / 0 | Màu mặc định danh mục (`12,22,32,42,52,62...`) |
| 11 | `lib/v2_features/inbox_swipe/review_popup.dart` | 2 / 7 / 2 / 0 / 0 | Named: `34,39,42`; Hex: `37,44`; Border: `51,146` |
| 11 | `lib/widgets/selectCategoryImage.dart` | 0 / 7 / 4 / 0 / 0 | Border: `203,544,770`; Named: `204,209,372` |
| 11 | `lib/widgets/slidingSelectorIncomeExpense.dart` | 4 / 5 / 1 / 0 / 1 | Named: `61,70,71`; Grad: `74`; Hex: `79,84,87,92`; Border: `95` |
| 11 | `lib/widgets/transactionEntry/transactionEntry.dart` | 0 / 10 / 1 / 0 / 0 | Named: `677,694,730,845`; Border: `976` |
| 10 | `lib/pages/homePage/homePageNetWorth.dart` | 7 / 2 / 1 / 0 / 0 | Hex: `34..39`; Border: `120`; Named: `123,130` |
| 9 | `lib/pages/addObjectivePage.dart` | 0 / 6 / 3 / 0 / 0 | Border: `416,537,654`; Named: `435,526,540` |
| 9 | `lib/v2_core/widgets/image_generation_effect.dart` | 5 / 2 / 1 / 1 / 0 | Hex: `270..272,347,528`; Border: `349`; Shadow: `354` |
| 9 | `lib/v2_features/charts/category_drilldown_sheet.dart` | 8 / 0 / 1 / 0 / 0 | Hex: `11..16`; Border: `170` |

#### Ghi chú riêng cho Home & Charts
- `lib/pages/homePage/`: tương đối sạch vì đã dùng `getColor()`/`appTokens` (`homePage.dart:277,664`, `homePageHeatmap.dart:266,336,403`, `homePageLineGraph.dart:60,63`, `homePageNetWorth.dart:34-39,120,123,130`, `homePagePieChart.dart:177`, `homePageUsername.dart:70`, `homeTransactions.dart:42`).
- `lib/v2_features/charts/`: `pie_chart_3d.dart` (`145,176,201,255`), `category_drilldown_sheet.dart` (`11-16,170`), `spending_heatmap_card.dart` (`88,136,148,163`), `charts_dashboard_page.dart` (`252,420`), `net_worth_trend_card.dart` (`199`), `budget_bullet_card.dart` (`115`).
- `lib/pages/transactionsSearchPage.dart`: `316,421`.

### 3.2 Toàn bộ 34 file gọi `HapticFeedback.*` trực tiếp (`77` vị trí ngoài `lib/core/`)
- `lib/functions.dart` (`1239, 1268`)
- `lib/pages/addCategoryPage.dart` (`795`)
- `lib/pages/budgetPage.dart` (`1339`)
- `lib/pages/debugPage.dart` (`776, 780, 784, 788, 792`)
- `lib/pages/editAssociatedTitlesPage.dart` (`173`)
- `lib/pages/editBudgetPage.dart` (`196`)
- `lib/pages/editCategoriesPage.dart` (`182`)
- `lib/pages/editHomePage.dart` (`476` — thiếu haptic lúc thả `onReorderEnd`)
- `lib/pages/editObjectivesPage.dart` (`183`)
- `lib/pages/editWalletsPage.dart` (`219`)
- `lib/pages/homePage/homePage.dart` (`145`)
- `lib/pages/settingsPage.dart` (`1772, 1818` — `NumberPadHapticFeedbackSetting`, `savingHapticFeedback`)
- `lib/v2_core/brands/brand_widgets.dart` (`219, 561`)
- `lib/v2_core/theme/v2_theme.dart` (`23, 24, 25`)
- `lib/v2_features/home/quick_add_bar.dart` (`125, 184, 201, 218, 231`)
- `lib/v2_features/more/extended_utilities_page.dart` (`40, 45, 264, 524`)
- `lib/v2_features/receipt_ocr/ocr_scanner_page.dart` (`292, 329, 498`)
- `lib/v2_features/settings_auto/appearance_gallery_block.dart` (`57, 72`)
- `lib/v2_features/settings_auto/customize_nav_bar_page.dart` (`137, 162, 178, 189, 205, 213, 804, 951`)
- `lib/v2_features/widgets/widgets_gallery_page.dart` (`76, 166`)
- `lib/widgets/bottomNavBar.dart` (`468, 511, 817`)
- `lib/widgets/budgetHistoryLineGraph.dart` (`438, 442`)
- `lib/widgets/dropdownSelect.dart` (`194, 306`)
- `lib/widgets/fab.dart` (`69, 78`)
- `lib/widgets/framework/pageFramework.dart` (`341, 357, 381, 906`)
- `lib/widgets/lineGraph.dart` (`351, 355`)
- `lib/widgets/navigationFramework.dart` (`413`)
- `lib/widgets/openBottomSheet.dart` (`201`)
- `lib/widgets/pullDownToRefreshSync.dart` (`118, 130`)
- `lib/widgets/selectAmount.dart` (`297, 299, 359, 1042, 1427, 1455`)
- `lib/widgets/selectCategory.dart` (`437`)
- `lib/widgets/tappable.dart` (`47`)
- `lib/widgets/transactionEntry/swipeToSelectTransactions.dart` (`50, 58`)
- `lib/widgets/util/contextMenu.dart` (`84`)

### 3.3 Vị trí `BackdropFilter` hiện có (`6` chỗ / `5` file — lưu ý hiệu năng GPU)
- `lib/widgets/framework/pageFramework.dart` (`1302, 1319`)
- `lib/v2_core/theme/v2_theme.dart` (`398`)
- `lib/v2_core/widgets/app_frosted_header.dart` (`28`)
- `lib/v2_core/widgets/liquid_glass.dart` (`111`)
- `lib/v2_features/home/quick_add_bar.dart` (`401`)

---

## 4. Kiểm kê Widget có tương tác chạm

| Loại widget | Tổng chỗ | Số file | File tiêu biểu (dòng đầu) | Gắn Motion / Haptic đề xuất |
|---|---:|---:|---|---|
| `Tappable` | 184 | 80 | `addTransactionPage.dart` (1620), `addObjectivePage.dart` (434), `premiumPage.dart` (174), `aboutPage.dart` (68) | Tích hợp `Pressable` / `Haptic.tap` ngay trong `lib/widgets/tappable.dart` |
| `ButtonWidget` (Elevated/Text/Outlined/Filled/Button) | 104 | — | Toàn app | `Pressable` + `Haptic.tap` |
| `IconButton` / `IconButtonScaled` | 63 | 37 | `addTransactionPage.dart` (3560), `billSplitter.dart` (224), `budgetPage.dart` (690) | `PressableScale.icon` + `Haptic.tap` |
| `GestureDetector` | 46 | 28 | `ocr_scanner_page.dart` (611), `appearance_gallery_block.dart` (321), `bottomNavBar.dart` (465) | Bọc `Pressable` hoặc `Haptic.tap`/`select` |
| `InkWell` | 25 | 14 | `extended_utilities_page.dart` (569), `brand_widgets.dart` (216), `quick_add_bar.dart` (229) | Chuyển sang `Pressable` + `Haptic.tap` |
| `Switch` / `SettingsContainerSwitch` | 71 | 22 | `debugPage.dart` (67), `settingsPage.dart` (442, 1764), `editHomePage.dart` (573) | `ProSwitch` + `Haptic.toggle` |
| `Checkbox` | 8 | 4 | `smart_import_preview_sheet.dart` (1101), `addTransactionPage.dart` (1680), `quick_add_bar.dart` (1388), `selectItems.dart` (141) | Scale spring + `Haptic.toggle` |
| `Chip` / `SelectChips` | 27 | 9 | `transactionFilters.dart` (715), `addBudgetPage.dart` (904), `addTransactionPage.dart` (4627), `selectChips.dart` (14) | `Pressable` + `Haptic.select` |
| `Tab` / `TabBar` / `SlidingSelector` | 17 | 8 | `slidingSelectorIncomeExpense.dart` (12), `incomeExpenseTabSelector.dart` (31), `walletDetailsPage.dart` (509), `homePage.dart` (152) | `ProSegmentedControl` + `Haptic.select` |
| `BottomNav` | 3 | 3 | `bottomNavBar.dart` (24), `framework/navigation_bar/navigation_bar.dart` (80), `navigationFramework.dart` (533) | `ProBottomNavPill` + `Haptic.select` |
| `FAB` / `AddButton` | 28 | 16 | `budgetsListPage.dart` (91), `homePageBudgets.dart` (38), `homePageObjectives.dart` (47), `bottomNavBar.dart` (505) | `ProSpeedDialFab` + `Haptic.press` |
| `ListTile` | 5 | 3 | `quick_add_bar.dart` (908, 936), `radioItems.dart` (79, 290), `selectItems.dart` (111) | `Pressable` (nền phẳng) + `Haptic.tap` |
| `Dismissible` | 1 | 1 | `editRowEntry.dart` (450) | `Haptic.warning`/`error` khi xác nhận xoá |
| `Reorderable` | 41 | 13 | `editHomePage.dart` (474), `editCategoriesPage.dart` (180), `editWalletsPage.dart` (219), `editBudgetPage.dart` (194) | Nhấc: `Haptic.press`; thả: `Haptic.snap` |
| `BottomSheet` (`openBottomSheet` / `showModalBottomSheet` / `showSlidingBottomSheet`) | 277 | 99 | `addTransactionPage.dart` (427), `editHomePage.dart` (89), `settingsPage.dart` (196), `openBottomSheet.dart` (201) | `showProModalBottomSheet` + `Haptic.snap` (sửa chỗ rung lặp dòng 201) |
| `Dialog` (`openPopup` / `showDialog` / `AlertDialog`) | 144 | 72 | `importCSV.dart` (110), `accountAndBackup.dart` (252), `editCategoriesPage.dart` (553) | Vào bằng spring mềm; nút xoá: `Haptic.warning` |
| `DateTimePicker` / `SelectDateRange` | 43 | 14 | `addTransactionPage.dart` (2407), `selectDateRange.dart` (5), `showDatePicker.dart` (19) | Đồng bộ `ProTokens` + `Haptic.select` |
| `RefreshIndicator` / `PullDownToRefreshSync` | 7 | 4 | `pullDownToRefreshSync.dart` (38, 118, 130), `homePage.dart` (270), `pageFramework.dart` (806) | `ProRefreshIndicator`, chỉ rung `Haptic.select` 1 lần qua ngưỡng |

---

## 5. Kiểm kê toàn bộ màn hình

### 5.1 Điều hướng chính (`lib/widgets/navigationFramework.dart:362-388`)
- Tab gốc (`pages`):
  - `0`: `HomePage` (`lib/pages/homePage/homePage.dart`)
  - `1`: `TransactionsListPage` (`lib/pages/transactionsListPage.dart`)
  - `2`: `BudgetsListPage` (`lib/pages/budgetsListPage.dart`)
  - `3`: `MoreActionsPage` (`lib/pages/settingsPage.dart`)
- Trang mở rộng (`pagesExtended`):
  - `4`: `MoreActionsPage`, `5`: `SubscriptionsPage`, `6`: `NotificationsPage`, `7`: `WalletDetailsPage` (All Spending), `8`: `AccountsPage`, `9`: `EditWalletsPage`, `10`: `EditBudgetPage`, `11`: `EditCategoriesPage`, `12`: `EditAssociatedTitlesPage`, `13`: `AboutPage`, `14`: `ObjectivesListPage`, `15`: `EditObjectivesPage`, `16`: `UpcomingOverdueTransactions`, `17`: `CreditDebtTransactions`, `18`: `SizedBox.shrink()` (inboxReview đã gỡ khỏi tab bar), `19`: `EZwalletAnalyticsTab` (biểu đồ V2).
- Thanh tab mặc định (`defaultPreferences.dart:110-112`): `home`, `transactions`, `allSpending` (+ nút `More`/cấu hình tuỳ biến qua `customize_nav_bar_page.dart`).

### 5.2 Các block màn hình Home (`homePageOrder` trong `defaultPreferences.dart:77-91`)
- `homePageUsername.dart` (banner chào)
- `homePageWalletSwitcher.dart` (chuyển ví) & `homePageWalletList.dart` (danh sách thẻ tài khoản)
- `homePageBudgets.dart` (Budgets)
- `homePageObjectives.dart` (Goals)
- `homePageAllSpendingSummary.dart` (tổng chi/thu)
- `homePageNetWorth.dart` (Net Worth)
- `homePageUpcomingTransactions.dart` (giao dịch sắp tới/quá hạn)
- `homePageCreditDebts.dart` (Loans / công nợ)
- `homePageLineGraph.dart` (đồ thị đường)
- `homePagePieChart.dart` (biểu đồ tròn)
- `homePageHeatmap.dart` (Heatmap / lịch chi tiêu)
- `homeTransactions.dart` (danh sách giao dịch gần đây)

### 5.3 Biểu đồ V2 (`lib/v2_features/charts/`)
- `charts_dashboard_page.dart` (Financial Analytics), `pie_chart_3d.dart` (pie 3D), `category_donut_card.dart` (donut), `cashflow_chart_card.dart` (Cashflow), `budget_bullet_card.dart` (Budgets), `spending_heatmap_card.dart` (Heatmap), `net_worth_trend_card.dart` (Net Worth trend), `category_drilldown_sheet.dart` (bottom sheet chi tiết).

### 5.4 Các màn hình chức năng còn lại
- **Edit Home:** `lib/pages/editHomePage.dart`
- **Transactions / Search / Filters:** `transactionsListPage.dart`, `transactionsSearchPage.dart`, `transactionFilters.dart`, `widgets/transactionEntries.dart`, `widgets/transactionEntry/*`, `widgets/dateDivider.dart`, `widgets/monthSelector.dart`, `widgets/noResults.dart`
- **Thêm/Sửa giao dịch & Chuyển tiền:** `addTransactionPage.dart`, `addButton.dart`, `v2_features/home/quick_add_bar.dart`, `widgets/selectCategory.dart`, `widgets/selectAmount.dart`
- **Ngân sách / Mục tiêu / Khoản vay / Định kỳ:** `budgetPage.dart`, `budgetsListPage.dart`, `pastBudgetsPage.dart`, `addBudgetPage.dart`, `editBudgetPage.dart`, `editBudgetLimitsPage.dart`, `sharedBudgetSettings.dart`, `objectivePage.dart`, `objectivesListPage.dart`, `addObjectivePage.dart`, `editObjectivesPage.dart`, `creditDebtTransactionsPage.dart`, `subscriptionsPage.dart`, `upcomingOverdueTransactionsPage.dart`, `billSplitter.dart`
- **Ví / Danh mục / Tiêu đề / Tỷ giá:** `accountsPage.dart`, `walletDetailsPage.dart`, `addWalletPage.dart`, `editWalletsPage.dart`, `addCategoryPage.dart`, `editCategoriesPage.dart`, `addAssociatedTitlePage.dart`, `editAssociatedTitlesPage.dart`, `exchangeRatesPage.dart`
- **More / Extended Utilities / Widgets / V2:** `v2_features/more/extended_utilities_page.dart`, `v2_features/inbox_swipe/*`, `v2_features/receipt_ocr/ocr_scanner_page.dart`, `v2_features/import/smart_import_preview_sheet.dart`, `v2_features/settings_auto/*`, `v2_features/widgets/widgets_gallery_page.dart`, `v2_features/home/v2_shell_screen.dart`
- **Cài đặt / Khác:** `settingsPage.dart`, `aboutPage.dart`, `detailedChangelogPage.dart`, `notificationsPage.dart`, `autoTransactionsPageEmail.dart`, `addEmailTemplate.dart`, `premiumPage.dart`, `onBoardingPage.dart`, `activityPage.dart`, `debugPage.dart`
- **Overlay toàn cục:** `widgets/openBottomSheet.dart`, `widgets/openPopup.dart`, `widgets/openSnackbar.dart`, `widgets/globalSnackbar.dart`, `widgets/globalLoadingProgress.dart`, `v2_core/update/in_app_update_dialog.dart`, `v2_core/widgets/splash_intro_overlay.dart`

---

## 6. Kiểm tra quyền `VIBRATE` trong AndroidManifest.xml

- File: `finance_app/budget/android/app/src/main/AndroidManifest.xml` (283 dòng).
- **Chưa có** `<uses-permission android:name="android.permission.VIBRATE"/>`.
- Hiện tại `HapticService` dùng `HapticFeedback` có sẵn của Flutter (không cần quyền `VIBRATE`). **Chỉ thêm quyền này nếu sau này tích hợp gói `vibration`**.

---

## 7. Phát hiện bổ sung cần xử lý ở Phase 1 (WCAG Contrast của `ProTokens`)

Đã đo tương phản WCAG cho bảng màu hiện có trong `lib/core/theme/pro_tokens.dart` (chưa sửa file ở Phase 0):

| Cặp màu | Tỉ lệ | Trạng thái (chuẩn 4.5:1 chữ thường) |
|---|---:|---|
| Dark `textPrimary` / `bgBase`, `surface` | `21.00:1` / `18.40:1` | Đạt |
| Dark `textSecondary` / `surface`, `surfaceHigh` | `7.18:1` / `6.63:1` | Đạt |
| Dark `textTertiary` (`#71717A`) / `surface` | `3.81:1` | Chỉ đạt chữ lớn (`>= 3:1`) |
| Dark `income` / `expense` / `warning` / `info` | `9.64` / `5.92` / `9.02` / `8.59:1` | Đạt |
| Light `textPrimary` / `bgBase`, `surface` | `18.01:1` / `19.64:1` | Đạt |
| Light `textSecondary` / `surface`, `bgBase` | `6.70:1` / `6.14:1` | Đạt |
| Light `textTertiary` (`#8A8A96`) / `surface` | `3.41:1` | Chỉ đạt chữ lớn |
| **Light `income` (`#0FA968`) / `#FFFFFF`** | **`3.05:1`** | **Chưa đạt 4.5:1 cho số tiền/chữ thường** |
| **Light `expense` (`#E5365A`) / `#FFFFFF`** | **`4.19:1`** | **Hơi thiếu 4.5:1** |
| **Light `warning` (`#D97706`) / `#FFFFFF`** | **`3.19:1`** | **Chưa đạt 4.5:1** |
| **Light `info` (`#0284C7`) / `#FFFFFF`** | **`4.10:1`** | **Hơi thiếu 4.5:1** |

*(Ở Phase 1 nên chỉnh đậm hơn nhóm màu Light semantic + `textTertiary` cả 2 mode nếu dùng cho chữ nhỏ < 18px.)*

---

## 8. Đề xuất bước tiếp theo (chờ "OK")

1. **Tạo nhánh `feature/pro-experience`** tách khỏi `main` để giữ `main` sạch trong suốt quá trình tích hợp.
2. **Phase 1 (`DESIGN_TOKENS.md`):** Chốt bảng màu Light/Dark đạt tương phản `>= 4.5:1` cho chữ thường, định nghĩa rõ cầu nối `ProTokens` ↔ `AppThemeTokens` ↔ `AppColors` (giữ nguyên Classic 100%).
3. **Phase 2:** Bổ sung `AppStyle { classic, pro }` + công tắc Motion/Haptics + cường độ rung vào `AppearanceGalleryBlock`/`SettingsPage` (lưu `SharedPreferences`, không đụng DB), sửa dứt điểm 3 lỗi đồng bộ nền (`getEffectiveThemeMode`, `ThemeSettingsDropdown`, `SystemUiOverlayStyle`).
4. **Không đụng:** `lib/database/`, `lib/v2_data/`, parser thông báo, home widgets, layout/kích thước block cũ.
