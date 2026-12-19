# PROGRESS.md — Tiến độ triển khai "Pro Experience" (Phases 0–6)

> **Nhánh git:** `feature/pro-experience` (chưa merge `main`, chưa build/release APK theo thỏa thuận `/grill-me`).  
> **Cập nhật:** 2026-12-19 (sau Batch 3: Phase 5 + Phase 6).  
> **Môi trường kiểm thử:** Flutter `3.19.6`, Dart `3.3.4`, Windows PowerShell 5.1. *(Chưa kết nối thiết bị Android thật / emulator nên ảnh chụp 1080×2340 và đo FPS cuộn 1000+ giao dịch ở profile mode sẽ thực hiện ở bước QA thực tế.)*

---

## 1. Tổng quan trạng thái các Phase

| Phase | Nội dung | Trạng thái | Ghi chú |
|---|---|---|---|
| Phase 0 | Khảo sát & nạp 8 file `lib/core/` | Xong (`5c24606`) | `AUDIT.md`, tách cờ Reduce Motion khỏi haptics |
| Phase 1 | `ProTokens` (WCAG AA), `DESIGN_TOKENS.md`, swatch | Xong (`5c24606`) | Light & Dark đạt `>= 4.5:1` trên mọi surface + badge |
| Phase 2 | Hạ tầng `AppStyle`/`AppBrightness`, `ProExperienceScope`, Settings | Xong (`28b0d28`) | Lưu trong SharedPreferences; 0 đổi schema DB |
| Phase 3 | Hợp nhất 75 lời gọi `HapticFeedback.*` qua `HapticService` | Xong (`5234085`) | Sửa spam bottom sheet, duplicate pull-to-refresh, thêm `snap` reorder |
| Phase 4 | Fix leak `CurvedAnimation`, `SpringPressFeedback`, `_NavTabBounce` | Xong (`7bf0926`) | Test tĩnh xác nhận 0 direct `HapticFeedback.*` ngoài `lib/core/haptics/` |
| Phase 5 | Component Core đọc `ProTokens` (Classic giữ nguyên) | Xong (Batch 3) | Chi tiết mục 2 |
| Phase 6 | Áp dụng từng màn hình theo thứ tự Master Prompt | Xong (Batch 3) | Chi tiết mục 3 |
| Phase 7 | Tinh chỉnh biểu đồ (3D Pie, Line/Area, Cashflow, Heatmap) | Xong (Batch 4) | `RepaintBoundary`, `gradChartFill`, chấm sáng cuối, heatmap đơn sắc + viền hôm nay |
| Phase 8 | QA & nghiệm thu (`CHANGELOG.md`, hướng dẫn mở rộng) | Xong phần code/test (Batch 4) | Còn chờ QA thủ công trên thiết bị Android thật |

---

## 2. Phase 5 — Component Core (Classic không đổi, không đổi kích thước)

| Component | File | Hành vi Classic | Hành vi Pro (Dark & Light) |
|---|---|---|---|
| Input theme Light/Dark | `lib/colors.dart` | Giữ `tokens.surface` | Đồng bộ `bgElevated` (sunken track) cho cả Light & Dark |
| Shadow helper | `lib/functions.dart` (`boxShadowGeneral`) | Light: `[]`; Dark: bóng mềm cũ | Cả Light & Dark: `[shadowAmbient, shadowKey]` |
| Bottom nav pill | `lib/widgets/bottomNavBar.dart` | Liquid Glass + lens magnification | `surfaceHigh` + `BackdropFilter(sigma 10)` bọc `RepaintBoundary` **chỉ** khi `allowProBackdropBlur() == true`; viền trên `borderGlow`; pill `accentSoft` + chấm `accent`; nút `+` dùng `gradButton` + `textOnAccent` + focal glow (Dark); sửa dispose `_pillAnimation`; xoá import thừa `notion_tokens.dart` & `flutter/services.dart` |
| FAB (`AddFAB`, `FAB`) | `lib/widgets/fab.dart` | `LiquidGlassCircle` / `LiquidGlassSurface` | Primary: `gradButton` + `textOnAccent` + 2-layer shadow + dark glow; Outlined: trong suốt + viền `borderStrong` + `textPrimary`; xoá import thừa `flutter/services.dart` |
| Bottom sheet | `lib/widgets/openBottomSheet.dart` | Nền đặc cũ, 300ms | `bgElevated2` + viền trên `borderGlow` + `BackdropFilter(sigma 10)` bọc `RepaintBoundary` **chỉ** khi `allowProBackdropBlur() == true` + `ProBlurSheetMarker`; duration tôn trọng `proMotionEnabled` / Reduce Motion |
| Sheet frame | `lib/widgets/framework/popupFramework.dart` | Nền `getPopupBackgroundColor` | Trong suốt khi nằm trong `ProBlurSheetMarker` để không che blur layer |
| Primary / Secondary Button | `lib/widgets/button.dart` | Nền đặc theo `colorScheme` | `gradButton` + `textOnAccent` + 2-layer shadow (+ glow mờ Dark); disabled: `surfacePressed` + `textTertiary` |
| Outlined card container | `lib/widgets/outlinedButtonStacked.dart` | Viền 2dp đặc cũ | `gradCard` + viền 1dp `borderSubtle`/`borderStrong` + `accentSoft` khi filled + 2-layer shadow |
| Segmented / Tabs | `lib/widgets/slidingSelectorIncomeExpense.dart`, `lib/widgets/incomeExpenseTabSelector.dart` | Liquid Glass / tab bar cũ | Track chìm `bgElevated` + `borderSubtle`; thumb nổi `gradCard` + `borderGlow` + `shadowAmbient` + `Haptic.select` |
| Chips | `lib/widgets/selectChips.dart` | Nền trắng mờ cũ | Unselected `surfaceHigh` + `borderSubtle`; selected `accentSoft` + `borderStrong` |
| Ô nhập liệu | `lib/widgets/textInput.dart` | `canvasContainer` không viền | Sunken `bgElevated` + viền `borderSubtle`; viền focus `accent` (1.25dp) |
| Dropdown | `lib/widgets/dropdownSelect.dart` | `lightDarkAccent` cũ | Track `bgElevated` + `borderSubtle`, menu `bgElevated2`, chữ `textPrimary`; xoá import thừa `flutter/services.dart` |
| Avatar category | `lib/widgets/categoryIcon.dart` | Giữ màu category | Giữ nguyên màu nhận diện, thêm ring `borderGlow` 1dp + `shadowAmbient` nhẹ |
| Switch | `lib/widgets/settingsContainers.dart` (`PlatformSwitch`) | `CupertinoSwitch` / `Switch` | Dùng `ProSwitch` (spring thumb + `Haptic.toggle`) |
| Dialog / Delete confirm | `lib/widgets/openPopup.dart` | Dialog cũ, không rung nút xoá | `bgElevated2` + viền `borderSubtle` + 2-layer shadow; nút chính `accent`/`textOnAccent`, nút phụ `surfaceHigh`/`textPrimary`; transition tôn trọng Motion; `openDeletePopup` phát `Haptic.warning` khi xác nhận xoá |
| Snackbar | `lib/widgets/globalSnackbar.dart` | Nền `lightDarkAccent` cũ | `bgElevated2` + viền `borderSubtle` + 2-layer shadow |
| Progress bar | `lib/widgets/budgetContainer.dart` (`BudgetProgress`) | Track `lightDarkAccent` cũ | Track `bgElevated`; >= 80% đổi màu `warning`, >= 100% đổi màu `expense` |
| Wallet card | `lib/widgets/walletEntry.dart` | Nền đặc cũ | `gradCard` + viền `borderSubtle`/`borderStrong` + 2-layer shadow |

---

## 3. Phase 6 — Áp dụng theo màn hình (theo đúng thứ tự Master Prompt)

| Thứ tự | Màn hình / nhóm | File đã sửa | Thay đổi Pro chính | Classic / Pro khác biệt có kiểm soát |
|---|---|---|---|---|
| 1 | **Home** | `lib/pages/homePage/homePage.dart`, `lib/pages/homePage/homePageNetWorth.dart`, `lib/widgets/transactionsAmountBox.dart`, `lib/widgets/countNumber.dart` | Net Worth: `ProElevatedSurface(isHero: true, enableFocalGlow: true)` + `AnimatedAmountText` (count-up VND) + fallback palette `pro.categoryPalette`; pill "Xem tổng tài sản" dùng `accentSoft`/`textPrimary`. Home sections bọc `StaggeredEntrance(onceKey: 'home_section_$sectionKey')` chạy **đúng 1 lần**. Summary boxes dùng `ProElevatedSurface` + `AnimatedAmountText`. `CountUp`/`CountNumber` tôn trọng `ProExperienceScope.shouldAnimate`. | Classic giữ nguyên 5 theme nền + không đổi animation. Các block Home khác (`Budgets`, `Objectives`, `Upcoming`, `CreditDebts`, `LineGraph`, `PieChart`, `Heatmap`, `Username`) tự kế thừa token từ `getAppColors()` + core components. |
| 2 | **Transactions** (+ empty, lọc, tìm kiếm) | `lib/widgets/transactionEntry/transactionEntry.dart`, `lib/widgets/noResults.dart`, `lib/pages/transactionsSearchPage.dart` | Hàng giao dịch **phẳng** (không bóng, không gradient, không animation cuộn), thêm hairline `pro.borderSubtle` 0.75dp khi chưa chọn. Empty state bọc `EmptyStateBreathing` (1.0 ↔ 1.02, 3s, tự dừng khi background/rời màn/Reduce Motion). `AppliedFilterChip` dùng `surfaceHigh`/`borderSubtle` + sửa leak `_animationControllerSearch.dispose()`. | Số tiền tự dùng `incomeAmount`/`expenseAmount` từ `ProTokens` qua `getAppColors()`. |
| 3 | **Form thêm thu/chi/chuyển** | `lib/v2_features/home/quick_add_bar.dart`, `lib/pages/addTransactionPage.dart` | Quick add cluster dùng `gradCard` + `borderSubtle` + 2-layer shadow + `pro.expense`/`income`/`info`. Tắt `BackdropFilter` nặng ở `_CurvedFocusCategoryStrip` khi Pro bật (giữ blur chỉ ở Bottom Nav + Bottom Sheet). Ô số tiền bọc `ShakeError` + `Haptic.error` khi nhập sai; lưu thành công hiển thị `ProSuccessCheck` ngắn + `Haptic.success`. `addTransactionPage` catch lỗi phát `Haptic.error`. | Classic giữ nguyên `BackdropFilter` ở strip và flow cũ. |
| 4 | **Loans / Budgets / Objectives** | `lib/pages/creditDebtTransactionsPage.dart`, `lib/widgets/budgetContainer.dart`, `lib/widgets/walletEntry.dart` | Đã kiểm tra: `creditDebtTransactionsPage.dart` không còn màu hard-code (dùng 100% `getColor()`/`Theme`). `BudgetProgress` và `WalletEntry` đã chuyển Pro token ở Phase 5. | Tự kế thừa từ `ProTokens` + `CustomColorTheme` bypass khi Pro bật. |
| 5 | **More / Extended Utilities** & V2 screens | `lib/v2_features/more/extended_utilities_page.dart`, `lib/v2_features/settings_auto/customize_nav_bar_page.dart`, `lib/v2_features/widgets/widgets_gallery_page.dart`, `lib/v2_features/inbox_swipe/inbox_swipe_page.dart` | Refactor 6 private card/button (`_HelpPillButton`, `_SpendingSummaryHeroCard`, `_FinanceSquareCard`, `_PlanTileCard`, `_SettingsSystemCard`, `_SupportActionCard`) trong `extended_utilities_page.dart` (file hard-code lớn nhất: 175 chỗ) sang `ProElevatedSurface`/`gradHero`/`surface`/`borderSubtle`. Đồng bộ 4–5 biến palette của `customize_nav_bar_page`, `widgets_gallery_page`, và `inbox_swipe_page` sang `ProTokens`. | Classic giữ nguyên 100% màu pastel & layout cũ. |
| 6 | **All Spending / About / Settings / Edit Home** | `lib/pages/walletDetailsPage.dart`, `lib/pages/aboutPage.dart`, `lib/pages/settingsPage.dart`, `lib/pages/editHomePage.dart` | Đã kiểm tra quét `Color(0x` / `Colors.`: `walletDetailsPage`, `editHomePage` sạch 100%; `settingsPage` đã xử lý ở Phase 2; `aboutPage` chỉ còn 1 chấm đỏ `Colors.red.withOpacity(0.4)` dòng 714 (mang tính ngữ nghĩa cảnh báo/trái tim). | Tự động thừa hưởng `ProTokens` và `PlatformSwitch`/`ProSwitch`. |
| 7 | **Dialog / Snackbar / Date & Time Pickers** | `lib/widgets/openPopup.dart`, `lib/widgets/globalSnackbar.dart`, `lib/widgets/util/showDatePicker.dart`, `lib/widgets/util/showTimePicker.dart` | `openPopup`, `globalSnackbar`, `showCustomDatePicker` dùng `bgElevated2`/`borderSubtle`/`textPrimary`. Sửa lỗi `showCustomTimePicker` ghi đè `ThemeData.light()/dark()` khi `materialYou == false` làm mất `ProTokens`. | Classic giữ nguyên hành vi Material 2/3 theo `materialYou`. |

---

## 4. Màu hard-code còn lại có chủ đích (ghi nhận rõ)

1. **`lib/v2_features/receipt_ocr/ocr_scanner_page.dart`** — màn camera viewfinder nền đen `#070B14` và focus frame cyan `#38BDF8` để dễ nhìn trên khung hình camera (giữ nguyên có chủ đích).
2. **`lib/v2_features/more/extended_utilities_page.dart`** — các `CustomPainter` minh hoạ vector nhỏ (ví, biểu đồ tròn, nhãn, chuông, bánh răng) giữ bảng màu nhận diện; phần vỏ card/nền/chữ/viền/bóng đã chuyển hết sang `ProTokens`.
3. **`lib/v2_core/theme/app_background_themes.dart`**, **`notion_tokens.dart`**, **`v2_theme.dart`** — định nghĩa bảng màu gốc cho Classic (5 theme nền + Solid Color).
4. **`lib/struct/defaultCategories.dart`** & **`lib/v2_core/brands/brand_widgets.dart`** — màu nhận diện danh mục và logo thương hiệu ngân hàng/ví điện tử.
5. **`lib/pages/aboutPage.dart:714`** — `Colors.red.withOpacity(0.4)` (accent biểu tượng nhỏ).
6. **`lib/widgets/bottomNavBar.dart`** (nhánh Classic) & **`lib/v2_core/widgets/liquid_glass.dart`** — giữ nguyên Liquid Glass cho Classic.

---

## 5. Hạng mục chưa kiểm chứng trên thiết bị thật (cần làm ở Phase 8 / QA)

- **Ảnh chụp màn hình 1080×2340 (Classic | Pro-Dark | Pro-Light)** cho từng màn hình và overlay kiểm tra trùng khớp kích thước/vị trí.
- **Đo FPS profile mode (cuộn 1000+ giao dịch)** và kiểm tra GPU khi bật/tắt `BackdropFilter(sigma 10)` trên bottom nav & bottom sheet (cả máy Android yếu và máy 120Hz).
- **Cỡ chữ hệ thống lớn**, kiểm tra cảm giác rung thực tế trên motor Android.
- **Đo kích thước APK & thời gian khởi động** (hiện không thêm dependency mới nào nên dự kiến tăng ~0MB ngoài code Dart).
