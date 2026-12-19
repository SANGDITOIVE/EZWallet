# CHANGELOG.md — Pro Experience (`feature/pro-experience`)

> **Nhánh:** `feature/pro-experience` (chưa merge `main`, chưa release APK).  
> **Cập nhật:** 2026-12-19  
> **Phụ thuộc mới:** `0` (dùng API gốc Flutter + thư viện có sẵn).  
> **Đụng chạm DB / sync / parser thông báo / widget màn hình chính:** Không.

---

## Tổng hợp thay đổi theo Phase

### Phase 0 — Khảo sát & Nạp lõi (`5c24606`)
- Xuất [AUDIT.md](AUDIT.md) kiểm kê 5 theme nền Classic, `127` file có màu hard-code, `77` điểm gọi `HapticFeedback.*`, `6` vị trí `BackdropFilter`, toàn bộ màn hình và widget tương tác chạm.
- Nạp 8 file nền tảng vào `lib/core/{haptics,motion,theme}/`.
- Sửa tương thích Flutter `3.19.6` (`_ProModalBottomSheetRoute` thay cho `sheetAnimationStyle`).
- **Tách cờ Reduce Motion khỏi haptics** theo yêu cầu riêng (`MotionSettings.respectSystemReduceMotion` chỉ áp dụng cho animation; haptics chỉ phụ thuộc công tắc Haptics & cường độ).

### Phase 1 — Design Tokens (`5c24606`)
- Tạo [DESIGN_TOKENS.md](DESIGN_TOKENS.md) và ảnh swatch [design_tokens_swatch.png](design_tokens_swatch.png).
- Chỉnh `ProTokens.dark` và `ProTokens.light` đạt chuẩn **WCAG AA (`>= 4.5:1`)** trên toàn bộ 5 bề mặt (`bgBase`, `bgElevated`, `surface`, `surfaceHigh`, `surfacePressed`) và soft badge (`incomeSoft`, `expenseSoft`, `warningSoft`, `infoSoft`).
- Thêm `lib/core/theme/app_style.dart` (`AppStyle`, `AppBrightness`, `ProSettingKeys`).

### Phase 2 — Hạ tầng Theme & Công tắc Settings (`28b0d28`)
- Thêm 7 key cài đặt vào `SharedPreferences` (`appStyle: "classic"`, `appBrightness: "system"`, `proMotionEnabled: true`, `proHapticsEnabled: false`, `proHapticIntensity: "normal"`, `proHapticsPromptDismissed: false`, `proHapticsMigratedV1: false`).
- Migration một lần: nếu 1 trong 4 cờ haptic cũ bật thì tự bật `proHapticsEnabled = true` ở mức `light`, ngược lại giữ `false`.
- Tách biệt hoàn toàn **Pro** (nền đơn sắc OKX, bỏ qua 5 background theme & `accentColor` của Classic) khỏi **Classic** (giữ nguyên toàn bộ 5 theme nền + Solid Color).
- Thêm thẻ chọn `Classic | Pro`, prompt gợi ý bật rung nhẹ lần đầu chọn Pro, bộ chọn `Hệ thống / Sáng / Tối`, công tắc Motion/Haptics và cường độ `Tắt / Nhẹ / Chuẩn` trong `appearance_gallery_block.dart`.
- Đồng bộ `SystemUiOverlayStyle`, `V2ThemeHost`, `CustomColorTheme`, và bổ sung theme thiếu cho `getDarkTheme()`.

### Phase 3 — Haptic System (`5234085`)
- Chuyển toàn bộ **75** lời gọi `HapticFeedback.*` còn lại trên 33 file qua `HapticService.instance.play(...)` (0 lời gọi trực tiếp ngoài `lib/core/haptics/`).
- Sửa bug rung lặp khi bottom sheet chạm đỉnh Android (`openBottomSheet.dart`), rung đúp khi pull-to-refresh (`pullDownToRefreshSync.dart`), và thêm `Haptic.snap` cho `onReorderEnd` trên 7 màn hình kéo-thả.
- Bổ sung `Haptic.warning` cho nút xác nhận xoá trong `openDeletePopup` (`openPopup.dart`).

### Phase 4 — Motion System (`7bf0926`)
- Sửa leak `CurvedAnimation` trong `_ProRouteTransition` và `ProTransactionTransition`.
- Thêm `SpringPressFeedback` (`Listener`-based, không cướp gesture, giữ nguyên kích thước) gắn vào `Tappable`, `AddFAB`, nút `+` trên `BottomNavBar`.
- Thêm `_NavTabBounce` (`1.0 -> 1.1 -> 1.0`) khi chọn tab trên thanh điều hướng dưới.

### Phase 5 — Component Core (`3d11cd9`)
- Nâng cấp toàn bộ component cốt lõi đọc `ProTokens` khi Pro bật (Classic giữ nguyên): `BottomNavBar`, `AddFAB`/`FAB`, `openBottomSheet` (`ProBlurSheetMarker`), `PopupFramework`, `Button`, `OutlinedContainer`, `SlidingSelectorIncomeExpense`, `IncomeExpenseTabSelector`, `SelectChips`, `TextInput`, `DropdownSelect`, `CategoryIcon`, `PlatformSwitch` (`ProSwitch`), `BudgetProgress`, `WalletEntry`, `GlobalSnackbar`, `openPopup`, `boxShadowGeneral`, `getLightTheme().inputDecorationTheme`.
- Bật `BackdropFilter(sigma 10)` bọc `RepaintBoundary` **chỉ** ở Pro Bottom Nav pill và Pro Bottom Sheet; tự động tắt khi `batterySaver == true` (`allowProBackdropBlur()`).

### Phase 6 — Áp dụng từng màn hình (`93e70a8`)
- **Home:** Hero Net Worth + focal glow + `AnimatedAmountText`, `StaggeredEntrance` chạy đúng 1 lần theo `onceKey`, summary boxes, `CountUp`/`CountNumber` tôn trọng Motion.
- **Transactions:** Hàng phẳng hairline `borderSubtle` (không bóng/gradient/animation cuộn), `EmptyStateBreathing`, `AppliedFilterChip`, sửa leak `_animationControllerSearch.dispose()`.
- **Forms:** Quick Add cluster Pro, tắt `BackdropFilter` nặng ở strip danh mục khi Pro bật, `ShakeError` + `Haptic.error`, `ProSuccessCheck` + `Haptic.success`.
- **More / V2 / Pickers:** Refactor 6 class card trong `extended_utilities_page.dart`, đồng bộ `customize_nav_bar_page.dart`, `widgets_gallery_page.dart`, `inbox_swipe_page.dart`, `showDatePicker.dart`, sửa lỗi mất `ProTokens` trong `showTimePicker.dart`.
- Xuất [PROGRESS.md](PROGRESS.md) liệt kê đầy đủ màn hình và màu hard-code có chủ đích còn lại.

### Phase 7 — Biểu đồ (Batch 4)
- `V2GlassContainer`: dùng `ProElevatedSurface` khi Pro bật.
- `Interactive3DPieChart`: giữ hình học 3D, ánh sáng từ trên-trái, bóng nền mềm, viền mảnh theo mode, bọc `RepaintBoundary`.
- `NetWorthTrendCard`: nét `2.0`, vùng tô `gradChartFill` mờ dần về `0`, lưới mảnh `0.75`, chấm sáng glow ở điểm cuối, bọc `RepaintBoundary`.
- `CashflowChartCard`: màu `pro.income`/`pro.expense`, lưới mảnh, tooltip `bgElevated2`, bọc `RepaintBoundary`.
- `SpendingHeatmapCard`: thang đơn sắc liền mạch theo `pro.accent`, viền sáng ô hôm nay, chữ `textOnAccent` đạt contrast ở mức đậm, bọc `RepaintBoundary`.
- `CategoryDonutCard`: đồng bộ `pro.categoryPalette`.
- `BudgetBulletCard`: track `bgElevated`, gradient fill nhẹ, bọc `RepaintBoundary`.
- Biểu đồ Home cũ (`homePageLineGraph.dart`, `homePagePieChart.dart`, `homePageHeatmap.dart`): bọc `RepaintBoundary`, dùng `ProElevatedSurface`/`gradCard`, viền sáng ô hôm nay ở `HeatMap`.

### Phase 8 — QA & Tài liệu (Batch 4)
- Bổ sung [PRO_EXPERIENCE_GUIDE.md](PRO_EXPERIENCE_GUIDE.md) hướng dẫn thêm Theme preset và Motion preset mới.
- Thêm [pro_experience_phase7_8_test.dart](test/pro_experience_phase7_8_test.dart).
- **Cần kiểm thử thêm trên thiết bị Android thật:** chụp 1080×2340 (Classic | Pro-Dark | Pro-Light) overlay kích thước, đo FPS cuộn 1000+ giao dịch ở profile mode (1 máy yếu + 1 máy 120Hz), kiểm tra cỡ chữ lớn, đo thời gian khởi động & kích thước APK, và xác nhận cảm giác rung thực tế.
