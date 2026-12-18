# QA Screenshots v1 — FinanceOS Zero-Token Hub

Thư mục này chứa bộ ảnh nghiệm thu Phase 8 (`kehoach.md` Mục 5.2) và bản ghi smoke test MCP thực tế qua giao thức `stdio`.

## Nhóm A — Ảnh chụp tự động từ Flutter Golden Tests (9/9 Đã tạo & Rà soát trực quan)

Chạy bằng `flutter test --no-pub --update-goldens -r expanded test/v2/phase8_golden_screenshots_test.dart`:

| STT | Tệp ảnh | Màn hình & Trạng thái kiểm chứng |
| :--- | :--- | :--- |
| 01 | `01_home_light.png` | Tổng quan Light mode (`390x844`), font `Inter` tiếng Việt chuẩn, số liệu tabular, badge hàng đợi (4). |
| 02 | `02_home_dark.png` | Tổng quan AMOLED Dark (`#000000`, `390x844`), độ tương phản cao trên nền đen thuần. |
| 03 | `03_tinder_swipe_idle.png` | Chồng thẻ Tinder đứng yên (`390x844`), thẻ gộp `Cặp Chuyển khoản` (`BIDV ↔ MoMo`, 500.000đ). |
| 04 | `04_tinder_swipe_drag.png` | Chồng thẻ Tinder đang kéo nghiêng sang phải (`+120px`), hiện con dấu `NHẬP` cùng các thẻ `OCR`/`MCP` phía dưới. |
| 05 | `05_quick_edit_sheet.png` | Bottom Sheet Chỉnh nhanh (`Chuyển khoản`, công tắc `Hoàn tiền`, danh mục/ví, nút `Lưu thay đổi` ghim đáy). *Lưu ý:* do hộp thoại Modal của Material che mép dưới màn hình, hành vi `SnackBar` Hoàn tác 4 giây được kiểm chứng riêng trong `phase4_tinder_inbox_test.dart`. |
| 07 | `07_charts_overview.png` | Toàn bộ 5 biểu đồ chuẩn kế toán (`430x2320`): Dòng tiền, Donut cơ cấu, Budget Bullet (burn rate), Heatmap ngày & Tài sản ròng. |
| 08 | `08_charts_drilldown.png` | Drill-down danh mục `Ăn uống` (`412x892`), tổng chân trang khớp tuyệt đối với lát cắt Donut (`875.000 ₫`, gồm trừ hoàn tiền 45.000đ). |
| 10 | `10_tablet_landscape.png` | Bố cục 2 cột Master–Detail trên Tablet ngang (`960x640`) kèm `NavigationRail`. |
| 11 | `11_desktop_window.png` | Giao diện Máy tính (`1440x900`) gồm `NavigationRail` mở rộng + Tổng quan + Biểu đồ Dòng tiền thu gọn + Hàng đợi quẹt. |

## Bằng chứng MCP Server (CLI `stdio` JSON-RPC)

* [`mcp_stdio_smoke.txt`](mcp_stdio_smoke.txt): Kết quả chạy thật `node dist/src/index.js` qua JSON-RPC (`initialize` → `tools/list` → `tools/call` `add_expense` 65.000đ → `get_spending_summary`), xác nhận cả 6 tool hoạt động và payload JSON `< 1.5 KB`.

## Nhóm B — Ảnh cần chụp trên Thiết bị Android & Terminal thực tế (0/3 — Chờ phần cứng & OAuth)

Chưa thể tạo tự động trong môi trường sandbox (hiện có 0 thiết bị ADB và chưa có Google OAuth Client ID):

1. **`06_ocr_result_card.png`**:
   - Bật **Airplane Mode** trên điện thoại Android đã cài `app-release.apk`.
   - Mở Thư viện ảnh -> **Share** 1 ảnh hóa đơn tiếng Việt vào ứng dụng.
   - Chụp màn hình kết quả OCR trên tab Duyệt bằng:
     ```bash
     adb exec-out screencap -p > docs/qa_screenshots/v1/06_ocr_result_card.png
     ```
2. **`09_settings_oneui_drive.png`**:
   - Vào tab **Khác** (Cài đặt Tự động hóa & Đồng bộ) sau khi cấp Restricted Settings, Notification Access và Pin Unrestricted (Samsung One UI) + đăng nhập Google Drive.
   - Chụp bằng:
     ```bash
     adb exec-out screencap -p > docs/qa_screenshots/v1/09_settings_oneui_drive.png
     ```
3. **`12_mcp_terminal_proof.png`**:
   - Cấu hình `GOOGLE_CLIENT_ID` và `GOOGLE_REFRESH_TOKEN` thật cho `mcp_server/`, gọi `add_expense` và `get_spending_summary` qua Gemini CLI / Antigravity đặt cạnh màn hình app đã sync Drive và chụp màn hình đối chiếu khớp từng đồng VNĐ.
