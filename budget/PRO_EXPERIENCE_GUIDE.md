# PRO_EXPERIENCE_GUIDE.md — Hướng dẫn mở rộng Theme & Motion Preset

Tài liệu ngắn gọn mô tả cách thêm **Theme Preset** (màu/đổ bóng/gradient) hoặc **Motion Preset** mới vào hệ thống `lib/core/` mà không ảnh hưởng đến 5 theme Classic hay logic nghiệp vụ.

---

## 1. Thêm một Theme Preset mới (dựa trên `ProTokens`)

1. **Khai báo bảng màu** trong `lib/core/theme/pro_tokens.dart`:
   - Tạo `static const ProTokens myPresetDark = ProTokens(...)` và `myPresetLight = ProTokens(...)`.
   - Bắt buộc điền đầy đủ 5 nhóm bề mặt (`bgBase`, `bgElevated`, `bgElevated2`, `surface`, `surfaceHigh`, `surfacePressed`), viền (`borderSubtle`, `borderStrong`, `borderGlow`), chữ (`textPrimary`, `textSecondary`, `textTertiary`, `textOnAccent`), ngữ nghĩa tài chính (`income`, `expense`, `warning`, `info` + bản `Soft`), `categoryPalette` (10 màu đồng bộ), bóng 2 lớp (`shadowAmbient`, `shadowKey`), và 4 gradient (`gradCard`, `gradHero`, `gradButton`, `gradChartFill`).
2. **Kiểm tra tương phản WCAG AA (`>= 4.5:1`)**:
   - Thêm một test vào `test/pro_experience_phase1_2_test.dart` xác nhận `textPrimary`, `textSecondary`, `textTertiary`, `income`, `expense`, `warning`, `info` đều đạt `>= 4.5:1` trên cả 5 surface và soft badge.
3. **Đăng ký vào `AppStyle` & `colors.dart`**:
   - Thêm giá trị enum mới trong `lib/core/theme/app_style.dart` (`AppStyle.parse` / `storageValue`).
   - Cập nhật `getActiveProTokens(Brightness brightness)` trong `lib/colors.dart` để trả `myPresetDark`/`myPresetLight` tương ứng.
   - *(Không cần sửa bất kỳ widget nào đã đọc `context.pro` hoặc `context.maybePro` — mọi màn hình và biểu đồ sẽ tự động nội suy mượt qua `ProTokens.lerp`.)*
4. **Thêm thẻ chọn trong Settings**:
   - Thêm 1 `_StylePreviewCard` trong `lib/v2_features/settings_auto/appearance_gallery_block.dart` gọi `updateSettings(ProSettingKeys.appStyle, ...)`.

---

## 2. Thêm một Motion Preset mới

1. **Khai báo thông số** trong `lib/core/motion/motion_tokens.dart`:
   - Thêm hằng thời lượng (`Duration`) và `SpringDescription` (vd: `springSnappy`, `springCalm`).
   - Có thể thêm enum `MotionPreset { standard, calm, snappy }` trong `MotionSettings` (giữ `respectSystemReduceMotion` tách biệt hoàn toàn với `HapticSettings`).
2. **Điều phối qua `MotionSettings`**:
   - Dùng `resolveDuration(context, base)` để tự nhân hệ số hoặc trả `Duration.zero` khi Reduce Motion hệ thống bật hoặc người dùng tắt Motion.
   - Tránh hard-code `Duration(milliseconds: ...)` hay `Curves.*` trực tiếp trong màn hình; mọi animation mới nên đọc từ `Motion.*`.
3. **Quy tắc an toàn hiệu năng**:
   - Chuyển động ngắn `<= 360ms` (riêng biểu đồ `<= 700ms`).
   - Không chạy animation lặp vô hạn trên danh sách dài (chỉ dùng cho Empty State qua `EmptyStateBreathing`, có tự dừng khi rời màn / background).
   - Mọi `CurvedAnimation` tạo trong `State` phải được `.dispose()` trong `dispose()` và tạo lại nếu `widget.animation` đổi trong `didUpdateWidget()`.
   - `BackdropFilter` rất nặng GPU: chỉ dùng khi `allowProBackdropBlur()` trả `true` và luôn bọc `RepaintBoundary`.

---

## 3. Quy tắc Haptic (tách biệt khỏi Reduce Motion)

- **Tuyệt đối không gọi `HapticFeedback.*` trực tiếp** ngoài `lib/core/haptics/haptic_service.dart` (có test tĩnh chặn hồi quy trong `test/pro_experience_phase3_4_test.dart`).
- Dùng `ProExperienceScope.hapticsOf(context).play(Haptic.*)` (hoặc `HapticService.instance.play(...)` khi không có `BuildContext`).
- Mọi nhịp rung đều đi qua throttle `>= 40ms` và tự hạ 1 bậc ở chế độ `light`.
