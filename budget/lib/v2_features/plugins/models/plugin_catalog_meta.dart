import 'package:flutter/material.dart';

enum PluginStoreCategory {
  all('Tất cả'),
  iconPack('Gói Icon'),
  fontPack('Gói Font'),
  decor('Đồ họa & 3D'),
  daily('Hằng ngày'),
  plan('Kế hoạch'),
  wealth('Tài sản');

  const PluginStoreCategory(this.label);
  final String label;
}

@immutable
class PluginUsageGuide {
  final String intro;
  final List<String> steps;

  const PluginUsageGuide({
    required this.intro,
    required this.steps,
  });
}

@immutable
class PluginCatalogMetaEntry {
  final PluginStoreCategory category;
  final IconData fallbackIcon;
  final String shortTagline;
  final List<String> whatChanges;
  final String? usageNote;
  final PluginUsageGuide? guide;
  final bool hiddenInCatalog;

  const PluginCatalogMetaEntry({
    required this.category,
    required this.fallbackIcon,
    this.shortTagline = '',
    this.whatChanges = const <String>[],
    this.usageNote,
    this.guide,
    this.hiddenInCatalog = false,
  });
}

/// Presentation-only metadata for official EZWallet plugins.
/// Kept outside `registry.json` to preserve schemaVersion = 1 compatibility.
class PluginCatalogMeta {
  const PluginCatalogMeta._();

  static const String _previewBaseUrl =
      'https://raw.githubusercontent.com/SANGDITOIVE/EZWallet/main/plugins/previews';

  static const Map<String, PluginCatalogMetaEntry> _entries = {
    'icon-pack-classic-color': PluginCatalogMetaEntry(
      category: PluginStoreCategory.iconPack,
      fallbackIcon: Icons.palette_outlined,
      shortTagline: 'Bộ 277 icon danh mục màu sắc cổ điển đầy đủ.',
      whatChanges: [
        'Thay icon danh mục ở tab Giao dịch, Tổng quan chi tiêu, Biểu đồ tròn và Ngân sách.',
        'Áp dụng cho cả danh mục cũ lẫn danh mục vector mới (Ăn uống, Cà phê, Di chuyển...).',
        'Mở tab Chọn icon khi sửa danh mục để xem và chọn toàn bộ 277 icon màu.',
      ],
      usageNote:
          'Chỉ bật tối đa 1 gói Icon danh mục cùng lúc. Có thể bật/tắt nhanh ở tab Trạng thái.',
    ),
    'icon-pack-material-symbols': PluginCatalogMetaEntry(
      category: PluginStoreCategory.iconPack,
      fallbackIcon: Icons.category_outlined,
      shortTagline: 'Bộ icon Material Symbols bo tròn cho toàn bộ danh mục.',
      whatChanges: [
        'Đổi đồng loạt icon danh mục từ EzLucide nét mảnh sang Material Symbols bo tròn hiện đại.',
        'Giữ nguyên màu sắc theo giao diện (xanh nõn chuối trên nền tối, đen trên nền sáng).',
        'Tự động đồng bộ trên Giao dịch, Tổng quan chi tiêu, Biểu đồ tròn và Ngân sách.',
      ],
      usageNote:
          'Chỉ bật tối đa 1 gói Icon danh mục cùng lúc. Khi bật sẽ tự thay thế gói Icon đang dùng.',
    ),
    'icon-pack-pro-3d': PluginCatalogMetaEntry(
      category: PluginStoreCategory.decor,
      fallbackIcon: Icons.view_in_ar_rounded,
      shortTagline: 'Bộ 18 hình nổi 3D dành cho thẻ tiện ích và màn hình chính.',
      whatChanges: [
        'Nâng cấp huy hiệu tiêu đề "Tiện ích mở rộng" từ icon phẳng sang huy hiệu 3D nổi.',
        'Thay hình minh họa thẻ "Tổng quan chi tiêu" và màn hình trạng thái trống.',
        'Thêm ánh sáng chiều sâu 3D ở nền các thẻ biểu đồ (tự đổi bản Sáng / Tối).',
      ],
      usageNote:
          'Là gói Đồ họa độc lập — có thể bật kết hợp cùng Gói Icon danh mục và Trang Trí Lễ Hội ở tab Trạng thái.',
    ),
    'icon-pack-festive-fun': PluginCatalogMetaEntry(
      category: PluginStoreCategory.decor,
      fallbackIcon: Icons.celebration_outlined,
      shortTagline: 'Phụ kiện mũ tiệc và mũ Giáng sinh trang trí tên trên Trang chủ.',
      whatChanges: [
        'Đặt mũ lễ hội ngay trên góc trái lời chào ở màn hình Trang chủ (điện thoại).',
        'Hoạt động trên cả giao diện Pro, Pocket lẫn giao diện mặc định.',
        'Từ 15/12 đến 30/12 hiện Mũ Giáng sinh; các ngày còn lại hiện Mũ tiệc ngay khi bật.',
      ],
      usageNote:
          'Là gói Trang trí độc lập — có thể bật kết hợp cùng gói Icon hoặc Đồ họa 3D ở tab Trạng thái.',
    ),
    'font-pack-dm-sans': PluginCatalogMetaEntry(
      category: PluginStoreCategory.fontPack,
      fallbackIcon: Icons.text_fields_rounded,
      shortTagline: 'Font chữ tối giản chuẩn ứng dụng tài chính.',
      whatChanges: [
        'Áp dụng font DM Sans gọn gàng, dễ đọc cho số dư và danh sách giao dịch.',
        'Tự đồng bộ 2 chiều với mục Cài đặt > Phông chữ và sao lưu Google Drive.',
      ],
      usageNote:
          'Lưu ý: DM Sans tối ưu chữ số & ký tự Latin; dấu tiếng Việt tự động dự phòng bằng Inter.',
    ),
    'font-pack-metropolis': PluginCatalogMetaEntry(
      category: PluginStoreCategory.fontPack,
      fallbackIcon: Icons.text_fields_rounded,
      shortTagline: 'Font chữ đô thị sắc nét cho mật độ thông tin cao.',
      whatChanges: [
        'Áp dụng font Metropolis hiện đại, cân đối cho các thẻ số liệu dày.',
        'Tự đồng bộ 2 chiều với mục Cài đặt > Phông chữ và sao lưu Google Drive.',
      ],
      usageNote:
          'Lưu ý: Metropolis tối ưu chữ số & ký tự Latin; dấu tiếng Việt tự động dự phòng bằng Inter.',
    ),
    'font-pack-roboto-condensed': PluginCatalogMetaEntry(
      category: PluginStoreCategory.fontPack,
      fallbackIcon: Icons.text_fields_rounded,
      shortTagline: 'Font chữ hẹp ngang tối ưu cho bảng số liệu dài.',
      whatChanges: [
        'Áp dụng font Roboto Condensed cho phép hiển thị các con số lớn không bị xuống dòng.',
        'Hỗ trợ đầy đủ dấu tiếng Việt trên toàn bộ màn hình và tiện ích mở rộng.',
        'Tự đồng bộ 2 chiều với mục Cài đặt > Phông chữ và sao lưu Google Drive.',
      ],
      usageNote:
          'Gợi ý tốt nhất cho tiếng Việt & số tiền lớn (hàng chục triệu đến hàng tỷ đồng).',
    ),
    'fina-map': PluginCatalogMetaEntry(
      category: PluginStoreCategory.daily,
      fallbackIcon: Icons.map_outlined,
      shortTagline: 'Bản đồ chi tiêu, kéo ghim (Drag Pin) và khám phá ô pixel 34 tỉnh/TP VN.',
      whatChanges: [
        'Thêm tab FinaMap trong Tiện ích mở rộng (kéo-thả được ra thanh menu dưới).',
        'Thêm mục Gắn địa điểm diễn ra giao dịch ở form thêm giao dịch, Quick Add và Tab Duyệt.',
        'Đồng bộ Delta Sync có công tắc riêng; dữ liệu vị trí lưu theo từng thực thể và ô pixel cục bộ.',
      ],
      usageNote:
          'Mặc định đồng bộ đa thiết bị được bật khi kích hoạt; có thể tắt riêng trong Cài đặt FinaMap. Sao lưu toàn bộ .sqlite vẫn gồm DB cục bộ.',
      guide: PluginUsageGuide(
        intro:
            'FinaMap gắn chi tiêu với từng địa điểm thực tế và mở khóa bản đồ ô pixel theo hành trình khám phá của bạn.',
        steps: [
          'Mở tab FinaMap từ Tiện ích mở rộng (hoặc kéo ra thanh menu chính) và xem 4 mục: Bản đồ, Địa điểm, Cần duyệt, Khám phá.',
          'Chạm giữ hoặc kéo ghim trên bản đồ (Drag Pin) để lưu địa điểm; hỗ trợ nhập tay khi ngoại tuyến.',
          'Chia sẻ link trực tiếp từ Google Maps để tự động nhận diện tọa độ chính xác và gắn vào quán.',
          'Gắn 1 hoặc nhiều giao dịch vào cùng một địa điểm để xem tổng chi gộp đã xác nhận và phát lại hành trình theo ngày.',
          'Mở Cài đặt FinaMap để quản lý ghi hành trình, tiến độ 34 tỉnh/TP VN, ẩn số tiền hoặc bật/tắt Delta Sync riêng.',
        ],
      ),
    ),
    'ai-copilot': PluginCatalogMetaEntry(
      category: PluginStoreCategory.daily,
      fallbackIcon: Icons.blur_circular_rounded,
      shortTagline: 'Theo dõi mức chi hôm nay, rà soát dữ liệu, khớp số dư và hỏi đáp.',
      whatChanges: [
        'Thêm thẻ Trợ lý trên Trang chủ và widget Android 4×2 (sáng/tối).',
        'Thêm mục Trợ lý trong Tiện ích mở rộng (kéo được ra thanh dưới).',
        'Thêm lối tắt Dữ liệu và Phân tích ở Giao dịch, Biểu đồ, Mục tiêu.',
      ],
      usageNote:
          'Dùng chung khóa AI trong Cài đặt. Vẫn xem số liệu trên máy khi ngoại tuyến và hỗ trợ đồng bộ với Drive.',
      guide: PluginUsageGuide(
        intro:
            'Trợ lý tính số liệu ngay trên máy, chỉ gửi thông tin tóm tắt đã ẩn ghi chú khi bạn hỏi AI.',
        steps: [
          'Thêm khóa AI tại Cài đặt > Trợ lý AI nếu muốn trò chuyện tự do.',
          'Mở tab Hôm nay để xem mức còn tiêu, hóa đơn và chọn trợ lý cần dùng.',
          'Vào tab Trò chuyện để hỏi nhanh về chi tiêu, ví, cổ phiếu hoặc mục tiêu.',
          'Mở tab Dữ liệu để tìm mục trùng lặp theo nhóm và khớp số dư ví, luôn có xem trước và Hoàn tác.',
          'Bấm biểu tượng Cài đặt trợ lý góc trên để chỉnh mức chi tối đa hoặc đồng bộ với Drive.',
        ],
      ),
    ),
    'split-bill-group': PluginCatalogMetaEntry(
      category: PluginStoreCategory.daily,
      fallbackIcon: Icons.receipt_long_rounded,
      shortTagline: 'Chia hóa đơn đi ăn và quyết toán chuyến đi.',
      guide: PluginUsageGuide(
        intro:
            'Chia tiền & Quỹ nhóm giúp bạn chia hóa đơn đi ăn theo từng món và quyết toán chi tiêu nhóm nhanh gọn.',
        steps: [
          'Chọn tab Chia hóa đơn (một bữa) hoặc Quỹ chuyến đi (nhiều khoản).',
          'Thêm tên thành viên và nhập các món hoặc khoản chi.',
          'Xem bảng ai trả ai ít lượt chuyển khoản nhất ở cuối trang.',
          'Bấm Ghi phần của tôi hoặc Sao chép bảng chia khi hoàn tất.',
        ],
      ),
    ),
    'impulse-buy-blocker': PluginCatalogMetaEntry(
      category: PluginStoreCategory.daily,
      fallbackIcon: Icons.hourglass_bottom_rounded,
      shortTagline: 'Đổi giá ra giờ làm việc trước khi bấm mua.',
      guide: PluginUsageGuide(
        intro:
            'Chặn mua sắm cảm tính giúp bạn đổi giá món đồ ra số giờ làm việc và tạo khoảng nghỉ trước khi chốt đơn.',
        steps: [
          'Nhập thu nhập tháng (hoặc bấm Lấy thu nhập từ sổ) và số giờ làm.',
          'Nhập tên, giá món đồ muốn mua để xem phải làm bao nhiêu giờ.',
          'Chọn thời gian chờ (24h–7 ngày) rồi bấm Giữ lại để suy nghĩ.',
          'Hết giờ chờ, chọn Bỏ qua (giữ tiền) hoặc Vẫn mua & ghi sổ.',
        ],
      ),
    ),
    'vehicle-utility-tracker': PluginCatalogMetaEntry(
      category: PluginStoreCategory.daily,
      fallbackIcon: Icons.local_gas_station_rounded,
      shortTagline: 'Theo dõi xăng xe theo ODO và tiền điện 6 bậc.',
      guide: PluginUsageGuide(
        intro:
            'Xăng xe & Tiền điện EVN giúp bạn tính mức tiêu hao xăng theo ODO, nhắc thay nhớt và tính hóa đơn điện 6 bậc.',
        steps: [
          'Ở tab Xăng & ODO, nhập số km hiện tại, tiền xăng và số lít rồi bấm Lưu lần đổ.',
          'Bấm Đã thay nhớt mỗi khi bảo dưỡng để theo dõi chu kỳ km.',
          'Chuyển sang Điện 6 bậc, nhập chỉ số cũ và mới để tính tiền điện kèm 8% VAT.',
          'Bấm Lưu tháng & ghi sổ để lưu lịch sử và ghi giao dịch.',
        ],
      ),
    ),
    'compound-fire-planner': PluginCatalogMetaEntry(
      category: PluginStoreCategory.plan,
      fallbackIcon: Icons.trending_up_rounded,
      shortTagline: 'Mô phỏng lãi kép và mốc tự do tài chính.',
      guide: PluginUsageGuide(
        intro:
            'Lãi kép & Tự do Tài chính giúp bạn mô phỏng tốc độ tăng trưởng tài sản và ước tính mốc tự do tài chính.',
        steps: [
          'Bấm Lấy từ sổ để điền nhanh số dư và mức tiết kiệm thực tế, hoặc tự nhập.',
          'Điều chỉnh lãi suất kỳ vọng, số năm và tỷ lệ rút tiền (3.5%–4.5%).',
          'Xem biểu đồ tăng trưởng và số năm đạt mốc tự do tài chính.',
          'Bấm Lưu kịch bản để so sánh nhiều phương án khác nhau.',
        ],
      ),
    ),
    'loan-installment-lab': PluginCatalogMetaEntry(
      category: PluginStoreCategory.plan,
      fallbackIcon: Icons.balance_rounded,
      shortTagline: 'Tính lãi thực trả góp và lộ trình trả nợ sớm.',
      guide: PluginUsageGuide(
        intro:
            'So sánh vay & Trả góp giúp bạn tính lịch trả nợ, bóc tách lãi thực của gói trả góp 0% và lên kế hoạch trả sớm.',
        steps: [
          'Chọn tab Tính vay để xem tiền trả hàng tháng theo dư nợ giảm dần hoặc lãi phẳng.',
          'Chuyển sang Trả góp 0% và nhập phí chuyển đổi để biết lãi suất thực.',
          'Mở tab Trả sớm và bấm Đồng bộ sổ nợ để tính số tiền lãi tiết kiệm được.',
          'Bấm Ghi kỳ trả tháng này nếu muốn tạo giao dịch vào sổ.',
        ],
      ),
    ),
    'vn-salary-tax-calc': PluginCatalogMetaEntry(
      category: PluginStoreCategory.plan,
      fallbackIcon: Icons.badge_outlined,
      shortTagline: 'Quy đổi lương Gross–Net và thuế TNCN.',
      guide: PluginUsageGuide(
        intro:
            'Tính lương Gross–Net & Thuế giúp bạn quy đổi lương thực nhận chuẩn Việt Nam, tính bảo hiểm và thuế TNCN.',
        steps: [
          'Chọn chiều Gross sang Net hoặc Net sang Gross.',
          'Nhập mức lương, vùng đóng bảo hiểm và số người phụ thuộc.',
          'Xem bảng chi tiết BHXH, BHYT, BHTN, thuế TNCN và lương thực nhận.',
          'Bấm So với chi tiêu để đối chiếu sổ, hoặc Ghi nhận lương tháng.',
        ],
      ),
    ),
    'financial-health-wrapped': PluginCatalogMetaEntry(
      category: PluginStoreCategory.plan,
      fallbackIcon: Icons.monitor_heart_outlined,
      shortTagline: 'Chấm điểm tài chính và tổng kết tháng.',
      guide: PluginUsageGuide(
        intro:
            'Sức khỏe Tài chính giúp bạn chấm điểm tình hình thu chi theo thang 100 và xem tổng kết tháng trực quan.',
        steps: [
          'Mở tiện ích để tự động tổng hợp dữ liệu thu chi, ví và ngân sách.',
          'Xem điểm sức khỏe tài chính và 4 trụ cột đánh giá.',
          'Kéo xuống xem tổng kết tháng và so sánh với tháng trước.',
          'Bấm Tính lại sau khi cập nhật sổ, hoặc bấm Phân tích nếu đã cài AI.',
        ],
      ),
    ),
    'gold-savings-vault': PluginCatalogMetaEntry(
      category: PluginStoreCategory.wealth,
      fallbackIcon: Icons.workspace_premium_outlined,
      shortTagline: 'Theo dõi vàng SJC/9999 và lãi tiết kiệm.',
      guide: PluginUsageGuide(
        intro:
            'Sổ Vàng & Tiết Kiệm giúp bạn theo dõi lời/lỗ các lô vàng SJC, 9999 và tính lãi sổ tiết kiệm ngân hàng.',
        steps: [
          'Ở tab Danh mục vàng, bấm Cập nhật giá vàng (hoặc Sửa giá tay khi ngoại tuyến).',
          'Nhập loại vàng, số lượng (chỉ/lượng) và giá mua rồi bấm Lưu lô vàng.',
          'Chuyển sang Sổ tiết kiệm để nhập tiền gửi, kỳ hạn và lãi suất.',
          'Theo dõi tổng giá trị, lời/lỗ và tỷ trọng so với tổng tài sản.',
        ],
      ),
    ),
    'crypto-price-tracker': PluginCatalogMetaEntry(
      category: PluginStoreCategory.wealth,
      fallbackIcon: Icons.show_chart_rounded,
      shortTagline: 'Xem giá crypto USD/VND và biến động 24h.',
      guide: PluginUsageGuide(
        intro:
            'Theo dõi giá Crypto giúp bạn xem nhanh giá USD/VND và biến động 24h của các đồng coin quan tâm.',
        steps: [
          'Chọn đơn vị hiển thị USD hoặc VND ở thanh trên cùng.',
          'Bấm Quản lý để thêm hoặc bỏ các đồng coin trong danh sách theo dõi.',
          'Bấm vào một đồng coin để xem chi tiết và lưu ghi chú riêng.',
        ],
      ),
    ),
    'offline-sandbox-demo': PluginCatalogMetaEntry(
      category: PluginStoreCategory.daily,
      fallbackIcon: Icons.checklist_rounded,
      shortTagline: 'Ghi chú cá nhân lưu trên máy.',
      hiddenInCatalog: true,
      guide: PluginUsageGuide(
        intro:
            'Sổ tay Offline giúp bạn ghi nhanh danh sách việc cần làm ngay trên máy mà không cần kết nối mạng.',
        steps: [
          'Nhập nội dung vào ô trên cùng rồi bấm Thêm.',
          'Chạm vào ô tròn bên trái mỗi mục để đánh dấu đã xong.',
          'Bấm Dọn mục xong để làm gọn danh sách.',
        ],
      ),
    ),
    'decor-ginger-cat': PluginCatalogMetaEntry(
      category: PluginStoreCategory.decor,
      fallbackIcon: Icons.pets_rounded,
      shortTagline: 'Mèo GINGER tương tác với lời chào trên Trang chủ.',
      whatChanges: [
        'Mèo GINGER xuất hiện và tương tác với lời chào trên màn hình Trang chủ.',
        'Hoạt động kết hợp mượt mà cùng Trang Trí Lễ Hội và các bộ icon khác.',
        'Có thể bật hoặc tắt bất kỳ lúc nào tại tab Trạng thái.',
      ],
      usageNote:
          'Gói trang trí đặc biệt từ GINGER\'s Lab — không làm ảnh hưởng tới các bộ icon hoặc font đang dùng.',
      hiddenInCatalog: true,
    ),
  };

  static const Set<String> _artSupportedIds = {
    'fina-map',
    'ai-copilot',
    'split-bill-group',
    'compound-fire-planner',
    'impulse-buy-blocker',
    'loan-installment-lab',
    'vn-salary-tax-calc',
    'financial-health-wrapped',
    'vehicle-utility-tracker',
    'gold-savings-vault',
    'crypto-price-tracker',
    'icon-pack-classic-color',
    'icon-pack-material-symbols',
    'icon-pack-pro-3d',
    'icon-pack-festive-fun',
    'font-pack-dm-sans',
    'font-pack-metropolis',
    'font-pack-roboto-condensed',
  };

  static const Set<String> _fullColorArtIds = {
    'ai-copilot',
    'icon-pack-classic-color',
    'icon-pack-pro-3d',
    'icon-pack-festive-fun',
    'decor-ginger-cat',
  };

  static const Set<String> _previewSupportedIds = {
    'fina-map',
    'ai-copilot',
    'icon-pack-classic-color',
    'icon-pack-material-symbols',
    'icon-pack-pro-3d',
    'icon-pack-festive-fun',
    'font-pack-dm-sans',
    'font-pack-metropolis',
    'font-pack-roboto-condensed',
  };

  static const Set<String> _assetPackIds = {
    'icon-pack-classic-color',
    'icon-pack-material-symbols',
    'icon-pack-pro-3d',
    'icon-pack-festive-fun',
    'font-pack-dm-sans',
    'font-pack-metropolis',
    'font-pack-roboto-condensed',
    'decor-ginger-cat',
  };

  static const Map<String, PluginCatalogMetaEntry> _englishEntries = {
    'ai-copilot': PluginCatalogMetaEntry(
      category: PluginStoreCategory.daily,
      fallbackIcon: Icons.blur_circular_rounded,
      shortTagline: 'Track daily spending, review data, check balances, and chat.',
      whatChanges: [
        'Adds the Assistant card on Home and a 4×2 Android widget (light/dark).',
        'Adds the Assistant tab in Extensions (can be dragged to the bottom bar).',
        'Adds Data and Insights shortcuts in Transactions, Charts, and Goals.',
      ],
      usageNote:
          'Shares the AI key from Settings. Works on-device offline and syncs with Drive.',
      guide: PluginUsageGuide(
        intro:
            'Assistant computes numbers on-device and only sends a summary with notes hidden when you ask AI.',
        steps: [
          'Add an AI key in Settings > AI Assistant to chat freely.',
          'Open Today to see what you can still spend, bills, and assistants.',
          'Go to Chat to ask about spending, wallets, stocks, or goals.',
          'Open Data to spot duplicates and check wallet balances with preview and Undo.',
          'Tap the settings icon at the top to set your monthly limit or Drive sync.',
        ],
      ),
    ),
  };

  static const Map<String, String> _englishNames = {
    'ai-copilot': 'Assistant',
  };

  static String displayNameOf(
    String pluginId,
    String fallbackName, {
    bool isVi = true,
  }) {
    if (!isVi) {
      final enName = _englishNames[pluginId];
      if (enName != null) return enName;
    }
    return fallbackName;
  }

  static PluginCatalogMetaEntry forId(String pluginId, {bool isVi = true}) {
    if (!isVi) {
      final enEntry = _englishEntries[pluginId];
      if (enEntry != null) return enEntry;
    }
    return _entries[pluginId] ??
        const PluginCatalogMetaEntry(
          category: PluginStoreCategory.daily,
          fallbackIcon: Icons.extension_rounded,
        );
  }

  static String shortTaglineOf(String pluginId, {bool isVi = true}) =>
      forId(pluginId, isVi: isVi).shortTagline;

  static List<String> whatChangesOf(String pluginId, {bool isVi = true}) =>
      forId(pluginId, isVi: isVi).whatChanges;

  static String? usageNoteOf(String pluginId, {bool isVi = true}) =>
      forId(pluginId, isVi: isVi).usageNote;

  static PluginStoreCategory categoryOf(String pluginId) =>
      forId(pluginId).category;

  static IconData fallbackIconOf(String pluginId) =>
      forId(pluginId).fallbackIcon;

  static bool isHiddenInCatalog(String pluginId) =>
      forId(pluginId).hiddenInCatalog;

  static bool isFullColorArt(String pluginId) =>
      _fullColorArtIds.contains(pluginId);

  static String? artAssetPathOf(String pluginId) {
    if (pluginId == 'decor-ginger-cat') {
      return 'assets/images/ginger_lab_cat.png';
    }
    if (!_artSupportedIds.contains(pluginId)) return null;
    return 'assets/plugins/art/$pluginId.webp';
  }

  static String? previewImageUrlOf(String pluginId) {
    if (!_previewSupportedIds.contains(pluginId)) return null;
    return '$_previewBaseUrl/$pluginId.webp';
  }

  static bool isAssetPackId(String pluginId) =>
      _assetPackIds.contains(pluginId);

  static PluginUsageGuide guideFor(
    String pluginId, {
    required String pluginName,
    String description = '',
    bool isVi = true,
  }) {
    final registered = forId(pluginId, isVi: isVi).guide;
    if (registered != null) return registered;
    final cleanDesc = description.trim();
    if (!isVi) {
      return PluginUsageGuide(
        intro: cleanDesc.isNotEmpty
            ? '$pluginName helps you $cleanDesc'
            : '$pluginName is an extension running directly inside EZWallet.',
        steps: const [
          'Enter the required values directly on the main screen.',
          'Use the three-dot menu at the top to reload or check permissions.',
          'Every action that writes to your ledger asks for confirmation first.',
        ],
      );
    }
    return PluginUsageGuide(
      intro: cleanDesc.isNotEmpty
          ? '$pluginName giúp bạn $cleanDesc'
          : '$pluginName là tiện ích mở rộng chạy độc lập ngay trong EZWallet.',
      steps: const [
        'Nhập các thông số cần thiết trực tiếp trên màn hình chính.',
        'Dùng menu ba chấm góc trên để tải lại hoặc xem quyền của tiện ích.',
        'Mọi thao tác ghi vào sổ thu chi đều hỏi lại bạn trước khi lưu.',
      ],
    );
  }
}
