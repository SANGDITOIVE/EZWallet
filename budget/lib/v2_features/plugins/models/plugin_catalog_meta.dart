import 'package:flutter/material.dart';

enum PluginStoreCategory {
  all('Tất cả'),
  daily('Hằng ngày'),
  plan('Kế hoạch'),
  wealth('Tài sản'),
  iconPack('Gói Icon'),
  fontPack('Gói Font');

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
  final PluginUsageGuide? guide;
  final bool hiddenInCatalog;

  const PluginCatalogMetaEntry({
    required this.category,
    required this.fallbackIcon,
    this.shortTagline = '',
    this.guide,
    this.hiddenInCatalog = false,
  });
}

/// Presentation-only metadata for official EZWallet plugins.
/// Kept outside `registry.json` to preserve schemaVersion = 1 compatibility.
class PluginCatalogMeta {
  const PluginCatalogMeta._();

  static const Map<String, PluginCatalogMetaEntry> _entries = {
    'icon-pack-classic-color': PluginCatalogMetaEntry(
      category: PluginStoreCategory.iconPack,
      fallbackIcon: Icons.palette_outlined,
      shortTagline: 'Bộ 277 icon danh mục màu sắc cổ điển đầy đủ.',
    ),
    'icon-pack-pro-3d': PluginCatalogMetaEntry(
      category: PluginStoreCategory.iconPack,
      fallbackIcon: Icons.view_in_ar_rounded,
      shortTagline: 'Bộ 18 icon nổi 3D dành cho thẻ tiện ích.',
    ),
    'icon-pack-festive-fun': PluginCatalogMetaEntry(
      category: PluginStoreCategory.iconPack,
      fallbackIcon: Icons.celebration_outlined,
      shortTagline: 'Phụ kiện mũ tiệc và mũ Giáng sinh trang trí trang chủ.',
    ),
    'icon-pack-material-symbols': PluginCatalogMetaEntry(
      category: PluginStoreCategory.iconPack,
      fallbackIcon: Icons.category_outlined,
      shortTagline: 'Bộ icon Material Symbols bo tròn cho toàn bộ danh mục.',
    ),
    'font-pack-avenir': PluginCatalogMetaEntry(
      category: PluginStoreCategory.fontPack,
      fallbackIcon: Icons.text_fields_rounded,
      shortTagline: 'Font chữ hình học thanh lịch (tải rời).',
    ),
    'font-pack-dm-sans': PluginCatalogMetaEntry(
      category: PluginStoreCategory.fontPack,
      fallbackIcon: Icons.text_fields_rounded,
      shortTagline: 'Font chữ tối giản chuẩn ứng dụng tài chính.',
    ),
    'font-pack-metropolis': PluginCatalogMetaEntry(
      category: PluginStoreCategory.fontPack,
      fallbackIcon: Icons.text_fields_rounded,
      shortTagline: 'Font chữ đô thị sắc nét cho mật độ thông tin cao.',
    ),
    'font-pack-roboto-condensed': PluginCatalogMetaEntry(
      category: PluginStoreCategory.fontPack,
      fallbackIcon: Icons.text_fields_rounded,
      shortTagline: 'Font chữ hẹp ngang tối ưu cho bảng số liệu dài.',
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
  };

  static const Set<String> _artSupportedIds = {
    'split-bill-group',
    'compound-fire-planner',
    'impulse-buy-blocker',
    'loan-installment-lab',
    'vn-salary-tax-calc',
    'financial-health-wrapped',
    'vehicle-utility-tracker',
    'gold-savings-vault',
    'crypto-price-tracker',
  };

  static PluginCatalogMetaEntry forId(String pluginId) {
    return _entries[pluginId] ??
        const PluginCatalogMetaEntry(
          category: PluginStoreCategory.daily,
          fallbackIcon: Icons.extension_rounded,
        );
  }

  static PluginStoreCategory categoryOf(String pluginId) =>
      forId(pluginId).category;

  static IconData fallbackIconOf(String pluginId) =>
      forId(pluginId).fallbackIcon;

  static bool isHiddenInCatalog(String pluginId) =>
      forId(pluginId).hiddenInCatalog;

  static String? artAssetPathOf(String pluginId) {
    if (!_artSupportedIds.contains(pluginId)) return null;
    return 'assets/plugins/art/$pluginId.webp';
  }

  static PluginUsageGuide guideFor(
    String pluginId, {
    required String pluginName,
    String description = '',
  }) {
    final registered = forId(pluginId).guide;
    if (registered != null) return registered;
    final cleanDesc = description.trim();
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
