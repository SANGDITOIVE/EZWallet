<h1 align="center"><b>EZwallet</b></h1>

<p align="center">
  <b>Ứng dụng quản lý tài chính cá nhân thông minh, tối giản và ưu tiên quyền riêng tư</b><br />
  <i>Smart, minimalist, privacy-first personal finance &amp; expense tracker</i>
</p>

<p align="center">
  <a href="https://github.com/SANGDITOIVE/EZWallet/releases/latest">
    <img alt="GitHub Release" src="https://img.shields.io/github/v/release/SANGDITOIVE/EZWallet?style=for-the-badge&color=0075DE">
  </a>
  <a href="https://github.com/SANGDITOIVE/EZWallet">
    <img alt="Author" src="https://img.shields.io/badge/Author-SANGDITOIVE-111827?style=for-the-badge">
  </a>
</p>

<p align="center">
  <b>Tác giả / Author:</b> <a href="https://github.com/SANGDITOIVE">SANGDITOIVE</a> &nbsp;•&nbsp;
  <b>Android Package ID:</b> <code>com.sangditoive.ezwallet</code>
</p>

---

## Giới thiệu / Overview

**EZwallet** là ứng dụng quản lý thu chi và tài chính cá nhân được thiết kế và phát triển bởi **SANGDITOIVE**. Ứng dụng tập trung vào tốc độ ghi chép giao dịch, tự động nhận diện biến động số dư ngân hàng ngay trên thiết bị (không cần gửi dữ liệu lên máy chủ bên thứ ba), giao diện tối giản hiện đại và khả năng sao lưu – đồng bộ an toàn qua Google Drive cá nhân.

---

## Tải xuống / Download

- **Android APK (chính thức):** Tải phiên bản mới nhất tại [GitHub Releases](https://github.com/SANGDITOIVE/EZWallet/releases/latest).
- Ứng dụng hỗ trợ **tự động kiểm tra và cập nhật trong ứng dụng (In-App Update)** trực tiếp từ GitHub Releases.

---

## Tính năng nổi bật / Key Features

### ⚡ Ghi chép giao dịch siêu tốc
- Thêm nhanh **Chi tiêu**, **Thu nhập**, **Chuyển khoản** và **Quét hóa đơn** chỉ trong vài chạm.
- Hỗ trợ nhiều ví/tài khoản, nhiều loại tiền tệ và tự động quy đổi tỷ giá.
- Danh mục tùy chỉnh linh hoạt, ghi nhớ tiêu đề giao dịch và tìm kiếm/lọc mạnh mẽ.

### 🔔 Tự động đọc thông báo ngân hàng (Local & Zero-Token)
- Tự động phân tích thông báo biến động số dư từ các ngân hàng & ví điện tử ngay trên thiết bị.
- Mọi giao dịch phát hiện đều đi qua hàng đợi duyệt nhanh để bạn xác nhận trước khi ghi sổ.
- Hoàn toàn xử lý cục bộ, không gửi tin nhắn hay dữ liệu ngân hàng ra máy chủ ngoài.

### 📊 Ngân sách, Mục tiêu & Biểu đồ trực quan
- Thiết lập ngân sách theo tháng, tuần, ngày hoặc chu kỳ tùy chỉnh.
- Quản lý khoản vay / cho vay, giao dịch định kỳ, đăng ký gói dịch vụ và mục tiêu tiết kiệm.
- Biểu đồ phân tích dòng tiền và cơ cấu chi tiêu trực quan theo thời gian thực.

### ☁️ Sao lưu & Đồng bộ an toàn
- Đồng bộ **Delta Sync** an toàn qua tài khoản **Google Drive cá nhân** của bạn.
- Hỗ trợ xuất/nhập dữ liệu CSV và sao lưu cơ sở dữ liệu cục bộ bất cứ lúc nào.

### 🔒 Bảo mật & Cá nhân hóa
- Khóa ứng dụng bằng sinh trắc học (vân tay / khuôn mặt).
- Giao diện Sáng / Tối, tùy chỉnh màu nhấn và bố cục màn hình chính theo sở thích.

---

## Quyền riêng tư / Privacy {#privacy}

- Toàn bộ dữ liệu tài chính của bạn được lưu trữ cục bộ trên thiết bị bằng cơ sở dữ liệu SQLite (Drift).
- EZwallet **không** thu thập, **không** theo dõi và **không** bán dữ liệu cá nhân của người dùng.
- Khi bạn bật tính năng sao lưu/đồng bộ Google Drive, dữ liệu chỉ được lưu trực tiếp trong thư mục riêng trên Google Drive cá nhân của chính bạn.
- Quyền đọc thông báo (Notification Listener) chỉ được dùng cục bộ trên thiết bị để trích xuất thông tin giao dịch ngân hàng và không bao giờ gửi nội dung thông báo ra ngoài.

---

## Dành cho nhà phát triển / Developer Notes

### Yêu cầu môi trường
- Flutter SDK (khuyến nghị phiên bản trong `.flutter-version`)
- Android SDK & JDK 17

### Chạy kiểm tra & phân tích mã nguồn
```bash
cd budget
flutter analyze --no-pub
flutter test
```

### Đóng gói Android Release APK
```powershell
.\budget\scripts\build_release_apk.ps1 -VersionName "X.Y.Z" -VersionCode <BUILD> -Changelog "Mô tả thay đổi"
```

---

## Tác giả / Author

Phát triển và duy trì bởi **SANGDITOIVE**.

- GitHub: [https://github.com/SANGDITOIVE/EZWallet](https://github.com/SANGDITOIVE/EZWallet)
- Báo lỗi & góp ý: [GitHub Issues](https://github.com/SANGDITOIVE/EZWallet/issues)
