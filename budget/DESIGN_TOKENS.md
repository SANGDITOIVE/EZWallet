# DESIGN_TOKENS.md — Phase 1: Pro Experience Design Tokens

> **Nguồn chân lý duy nhất:** [`lib/core/theme/pro_tokens.dart`](lib/core/theme/pro_tokens.dart)  
> **Ảnh bảng màu (swatch):** [`design_tokens_swatch.png`](design_tokens_swatch.png)  
> **Nguyên tắc:** Giữ 0 dependency mới (pure Flutter APIs). Toàn bộ chữ thường đạt WCAG **>= 4.5:1** trên mọi bề mặt (`bgBase`, `bgElevated`, `surface`, `surfaceHigh`, `surfacePressed`, và badge nền mờ `*Soft`).

---

## 1. Bảng màu Pro Dark (OKX OLED) vs Pro Light (Clean Soft 3D)

| Nhóm | Token | Pro Dark | Pro Light | Ghi chú / Thay đổi WCAG |
|---|---|---|---|---|
| **Nền** | `bgBase` | `#000000` | `#F4F5F7` | Nền gốc (OLED pure black / xám lạnh nhẹ) |
| | `bgElevated` | `#0A0A0B` | `#ECEEF2` | Track chìm (segmented, progress, ô nhập) |
| | `bgElevated2` | `#121215` | `#FFFFFF` | Bottom sheet / Dialog |
| **Bề mặt** | `surface` | `#141416` | `#FFFFFF` | Nền thẻ chuẩn |
| | `surfaceHigh` | `#1C1C20` | `#FAFAFB` | Đỉnh gradient thẻ 3D nhẹ |
| | `surfacePressed` | `#232329` | `#F0F1F4` | Trạng thái nhấn (`Pressable`) |
| **Viền** | `borderSubtle` | `#26262B` | `#E8E9ED` | Viền 1dp mảnh, divider `0.75dp` |
| | `borderStrong` | `#35353D` | `#D4D6DE` | Viền nhấn / hover |
| | `borderGlow` | `white @ 8%` | `white @ 80%` | Highlight mép trên 1dp |
| **Chữ** | `textPrimary` | `#FFFFFF` | `#0B0B0F` | Chữ chính, số dư lớn |
| | `textSecondary` | `#B0B0BA` *(tăng từ `#A1A1AA`)* | `#4E4E5A` *(đậm từ `#5B5B66`)* | Chữ phụ, tạo tách bậc rõ với `textTertiary` |
| | `textTertiary` | `#898994` *(tăng từ `#71717A`)* | `#676773` *(đậm từ `#8A8A96`)* | Metadata, label nhỏ — đạt `>= 4.5:1` mọi bề mặt |
| | `textOnAccent` | `#000000` | `#FFFFFF` | Chữ trên nút chính |
| **Accent** | `accent` | `#FFFFFF` | `#0B0B0F` | Tương phản cao kiểu OKX (đảo theo mode) |
| | `accentSoft` | `white @ 12%` | `#0B0B0F @ 8%` | Nền tab / chip đang chọn |
| | `accentGlow` | `white @ 15%` | `#0B0B0F @ 10%` | Focal glow (chỉ Net Worth / CTA) |
| **Ngữ nghĩa** | `income` | `#2BD67B` | `#0A7848` *(đậm từ `#0FA968`)* | Thu nhập (`incomeSoft`: 12% Dark / 10% Light) |
| | `expense` | `#FF5470` | `#C81E45` *(đậm từ `#E5365A`)* | Chi tiêu (`expenseSoft`: 12% Dark / 10% Light) |
| | `warning` | `#F5A524` | `#A35200` *(đậm từ `#D97706`)* | Cảnh báo >= 80% ngân sách |
| | `info` | `#38BDF8` | `#0369A1` *(đậm từ `#0284C7`)* | Chuyển tiền, thông tin |

---

## 2. Xác minh tương phản WCAG (chữ thường >= 4.5:1)

| Token | Pro Dark (min trên 5 bề mặt) | Pro Light (min trên 5 bề mặt) | Soft Badge Light |
|---|---|---|---|
| `textPrimary` | `15.4+:1` (`18.40` trên `surface`) | `16.91+:1` (`19.64` trên `surface`) | — |
| `textSecondary` | `7.27:1` (`8.56` trên `surface`) | `7.06:1` (`8.20` trên `surface`) | — |
| `textTertiary` | `4.52:1` (`5.32` trên `surface`) | `4.80:1` (`5.58` trên `surface`) | — |
| `income` | `8.90+:1` (`9.64` trên `surface`) | `4.77:1` (`5.54` trên `surface`) | `4.82:1` (`#E6F2ED`) |
| `expense` | `5.46+:1` (`5.92` trên `surface`) | `4.85:1` (`5.63` trên `surface`) | `4.78:1` (`#FAE8EC`) |
| `warning` | `8.32+:1` (`9.02` trên `surface`) | `4.80:1` (`5.58` trên `surface`) | `4.86:1` (`#F6EEE6`) |
| `info` | `7.93+:1` (`8.59` trên `surface`) | `5.11:1` (`5.93` trên `surface`) | `5.13:1` (`#E6F0F6`) |

---

## 3. Bảng màu Category (10 màu đồng bộ)

| # | Nhóm | Pro Dark | Pro Light |
|---|---|---|---|
| 0 | Sky | `#38BDF8` | `#0369A1` |
| 1 | Emerald | `#2BD67B` | `#0A7848` |
| 2 | Amber | `#F5A524` | `#A35200` |
| 3 | Rose | `#FF5470` | `#C81E45` |
| 4 | Violet | `#A78BFA` | `#7C3AED` |
| 5 | Teal | `#2DD4BF` | `#0F766E` |
| 6 | Orange | `#FB923C` | `#C2410C` |
| 7 | Blue | `#60A5FA` | `#1D4ED8` |
| 8 | Pink | `#F472B6` | `#BE185D` |
| 9 | Slate | `#94A3B8` | `#475569` |

---

## 4. Công thức bề mặt "3D nhẹ", bóng & gradient

Triển khai tại [`lib/core/theme/pro_surface_decoration.dart`](lib/core/theme/pro_surface_decoration.dart):

1. **Gradient ~160°**: `Alignment(-0.34, -1.0) → Alignment(0.34, 1.0)` (`surfaceHigh → surface`). Thẻ Hero (Net Worth): `#222228 → #141416` (Dark) / `#FFFFFF → #F4F5F8` (Light).
2. **Viền 1dp sáng cạnh trên**: `_TopEdgeBorderPainter` chuyển sắc từ `borderGlow` ở đỉnh xuống `borderSubtle` ở đáy — không làm thay đổi kích thước/padding.
3. **Bóng 2 lớp**:
   - Light: `shadowAmbient` (`0, 1`, blur `2`, `rgba(16,24,40,0.06)`) + `shadowKey` (`0, 8`, blur `24`, `rgba(16,24,40,0.08)`).
   - Dark: `shadowAmbient` (`0, 2`, blur `6`, `black @ 40%`) + `shadowKey` (`0, 10`, blur `24`, spread `-4`, `black @ 60%`).
   - Glow mờ `accentGlow`: **chỉ** bật cho tiêu điểm (Net Worth, nút chính, tab đang chọn).
4. **Hàng giao dịch (danh sách dài 1000+ mục)**: phẳng (`ProFlatRowDecoration.dividerBottom`), chỉ đường kẻ `0.75dp`, không bóng/gradient.
5. **Kính mờ (`BackdropFilter`)**: chỉ bật nhẹ (`sigma 8–12`, bọc `RepaintBoundary`) trên **Pro Bottom Nav pill** và **Pro Bottom Sheet**; tự động tắt khi `batterySaver == true`.

---

## 5. Cầu nối `ProTokens` ↔ `AppThemeTokens` ↔ `AppColors` (Classic không đổi 100%)

- **`AppStyle.classic` (mặc định):** `getActiveThemeTokens()` / `getColorScheme()` / `getLightTheme()` / `getDarkTheme()` giữ nguyên hành vi 5 nền (`aurora`, `lightRays`, `grainGradient`, `ditherGradient`, `leafShade`) và `none` (màu tĩnh + `accentColor`). `ProTokens` **không** được gắn vào `ThemeData.extensions` (hoặc `context.maybePro == null`) để widget cũ dễ phân biệt Classic vs Pro.
- **`AppStyle.pro`:** Tách biệt hoàn toàn khỏi 5 nền Classic và `accentColor` (chuyển lại Classic sẽ khôi phục nguyên `appBackgroundTheme` và `accentColor` đã lưu):
  - `getEffectiveThemeMode()` bỏ qua `AppBackgroundThemes.activeSpec`, luôn tôn trọng `appBrightness` (`system` / `light` / `dark`).
  - `proTokensToAppThemeTokens(ProTokens)` chuyển đổi `ProTokens` → `AppThemeTokens` (canvas đơn sắc `#000000` / `#F4F5F7`, `blobColors: const []`, đồng bộ `systemUiOverlayStyle` trong suốt).
  - `ThemeData.extensions` gắn `[AppColors, AppThemeTokens, ProTokens]` để toàn bộ app hiện có lẫn component mới trong `lib/core/` đều nhận màu đồng bộ và `lerp` mượt 250–300ms khi đổi sáng/tối hoặc Classic↔Pro.
- **Lý do giữ 0 dependency mới:** 8 file `lib/core/` đã hoàn thiện toàn bộ Motion/Haptic/Surface bằng API Flutter thuần (`CustomPainter`, `SpringSimulation`, `HapticFeedback`) → tăng dung lượng APK ~0 KB, không cần xin thêm quyền `VIBRATE`, tương thích tuyệt đối Flutter `3.19.6`. (Đã chừa sẵn `CustomVibrationAdapter` nếu sau này cần thử waveform trên Android.)
