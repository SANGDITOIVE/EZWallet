import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/demoModeManager.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

enum LegalDocType { privacyPolicy, termsOfUse }

/// Publisher details embedded verbatim per owner specification.
abstract final class EzWalletPublisherInfo {
  static const String publisherName = 'SANGDITOIVE';
  static const String brandLabel =
      "GINGER's Lab (thương hiệu của người phát hành SANGDITOIVE)";
  static const String brandLabelEn =
      "GINGER's Lab (brand of publisher SANGDITOIVE)";
  static const String contactEmail = 'lequangdai.spc@gmail.com';
  static const String regionVi = 'Hà Nội, Việt Nam';
  static const String regionEn = 'Hanoi, Vietnam';
  static const String policyVersion = PolicyConsentPrefs.currentPolicyVersion;
}

/// Opens the embedded offline Privacy Policy or Terms of Use screen.
Future<void> openLegalDocPage(
  BuildContext context,
  LegalDocType type, {
  bool? forceVietnamese,
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => LegalDocPage(
        initialType: type,
        forceVietnamese: forceVietnamese,
      ),
    ),
  );
}

class LegalDocPage extends StatefulWidget {
  const LegalDocPage({
    super.key,
    required this.initialType,
    this.forceVietnamese,
  });

  /// Overrides whether the internal draft notice is displayed.
  /// Defaults to `kDebugMode` so release builds never show "BẢN NHÁP".
  @visibleForTesting
  static bool? showDraftOverride;

  final LegalDocType initialType;
  final bool? forceVietnamese;

  @override
  State<LegalDocPage> createState() => _LegalDocPageState();
}

class _LegalDocPageState extends State<LegalDocPage> {
  late LegalDocType _activeType = widget.initialType;
  bool? _viOverride;
  List<GlobalKey> _sectionKeys = <GlobalKey>[];

  @override
  void initState() {
    super.initState();
    _viOverride = widget.forceVietnamese;
  }

  void _ensureKeys(int count) {
    if (_sectionKeys.length != count) {
      _sectionKeys = List<GlobalKey>.generate(count, (_) => GlobalKey());
    }
  }

  void _scrollToSection(int index) {
    if (index < 0 || index >= _sectionKeys.length) return;
    final ctx = _sectionKeys[index].currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      alignment: 0.08,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pro = context.pro;
    final bool isVi = _viOverride ?? isVietnameseLocale(context);
    final bool isPrivacy = _activeType == LegalDocType.privacyPolicy;
    final bool showDraft = LegalDocPage.showDraftOverride ?? kDebugMode;
    final String title = isPrivacy
        ? (isVi ? 'Chính sách quyền riêng tư' : 'Privacy Policy')
        : (isVi ? 'Điều khoản sử dụng' : 'Terms of Use');

    final List<_LegalSection> sections = isPrivacy
        ? (isVi ? _privacySectionsVi : _privacySectionsEn)
        : (isVi ? _termsSectionsVi : _termsSectionsEn);
    _ensureKeys(sections.length);

    return Scaffold(
      backgroundColor: pro.bgBase,
      appBar: AppBar(
        backgroundColor: pro.bgElevated,
        surfaceTintColor: Colors.transparent,
        foregroundColor: pro.textPrimary,
        title: Text(
          title,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: pro.textPrimary,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: TextButton(
              onPressed: () => setState(() => _viOverride = !isVi),
              child: Text(
                isVi ? 'EN' : 'VI',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: pro.brandLimeText,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<LegalDocType>(
                    showSelectedIcon: false,
                    segments: [
                      ButtonSegment<LegalDocType>(
                        value: LegalDocType.privacyPolicy,
                        label: Text(isVi ? 'Quyền riêng tư' : 'Privacy'),
                      ),
                      ButtonSegment<LegalDocType>(
                        value: LegalDocType.termsOfUse,
                        label: Text(isVi ? 'Điều khoản' : 'Terms'),
                      ),
                    ],
                    selected: {_activeType},
                    onSelectionChanged: (s) =>
                        setState(() => _activeType = s.first),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: pro.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: pro.borderSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (showDraft) ...[
                          Text(
                            isVi
                                ? 'BẢN NHÁP • Phiên bản ${EzWalletPublisherInfo.policyVersion} • Cần rà soát pháp lý'
                                : 'DRAFT • Version ${EzWalletPublisherInfo.policyVersion} • Pending legal review',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: pro.brandLimeText,
                            ),
                          ),
                          const SizedBox(height: 6),
                        ] else ...[
                          Text(
                            isVi
                                ? 'Phiên bản ${EzWalletPublisherInfo.policyVersion}'
                                : 'Version ${EzWalletPublisherInfo.policyVersion}',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: pro.brandLimeText,
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                        Text(
                          isVi
                              ? 'Bản tiếng Việt là bản chính.'
                              : 'If there is any discrepancy, the Vietnamese version prevails. (Trường hợp có khác biệt, bản tiếng Việt được ưu tiên.)',
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.45,
                            color: pro.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isVi
                              ? 'Người phát hành: ${EzWalletPublisherInfo.publisherName}\n'
                                  'Thương hiệu: ${EzWalletPublisherInfo.brandLabel}\n'
                                  'Email: ${EzWalletPublisherInfo.contactEmail}\n'
                                  'Khu vực: ${EzWalletPublisherInfo.regionVi}'
                              : 'Publisher: ${EzWalletPublisherInfo.publisherName}\n'
                                  'Brand: ${EzWalletPublisherInfo.brandLabelEn}\n'
                                  'Email: ${EzWalletPublisherInfo.contactEmail}\n'
                                  'Region: ${EzWalletPublisherInfo.regionEn}',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color: pro.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Table of Contents
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: pro.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: pro.borderSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isVi ? 'Mục lục' : 'Contents',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: pro.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        for (int i = 0; i < sections.length; i++)
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => _scrollToSection(i),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 5,
                                horizontal: 4,
                              ),
                              child: Text(
                                sections[i].heading,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: pro.brandLimeText,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  for (int i = 0; i < sections.length; i++) ...[
                    Padding(
                      key: _sectionKeys[i],
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: pro.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: pro.borderSubtle),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sections[i].heading,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: pro.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              sections[i].body,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.5,
                                color: pro.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LegalSection {
  final String heading;
  final String body;
  const _LegalSection(this.heading, this.body);
}

const List<_LegalSection> _privacySectionsVi = [
  _LegalSection(
    '1. Dữ liệu lưu trên thiết bị',
    'EZWallet được phát triển bởi ${EzWalletPublisherInfo.brandLabel}. '
        'Sổ chi tiêu, ví tiền, ngân sách và danh mục cổ phiếu lưu trực tiếp trên máy của bạn. '
        'Chỉ khi bạn bật đồng bộ Google Drive hoặc dùng tính năng AI, dữ liệu tương ứng mới được gửi đi.',
  ),
  _LegalSection(
    '2. Gửi thống kê ẩn danh (BẬT sẵn)',
    'Tùy chọn "Gửi thống kê ẩn danh" được BẬT SẴN để giúp cải thiện khả năng nhận diện thông báo ngân hàng, tối đa 5 mẫu mỗi ngày. '
        'Dữ liệu tài chính cá nhân (số tiền, số dư, tài khoản, tên người, nội dung chuyển khoản, mã OTP, âm thanh và ảnh hóa đơn) không bao giờ rời khỏi thiết bị.\n'
        'Có thể tắt ngay lập tức trong Cài đặt → Tự động ghi nhận & Thông báo → tắt "Gửi thống kê ẩn danh".',
  ),
  _LegalSection(
    '3. Đồng bộ Google Drive',
    'Khi bạn chủ động đăng nhập và bật đồng bộ, bản sao dữ liệu chỉ lưu trong Google Drive cá nhân của bạn. '
        'Người phát hành không lưu giữ hay truy cập được tệp sao lưu này.',
  ),
  _LegalSection(
    '4. Quyền truy cập & AI',
    'Quyền đọc thông báo chỉ xử lý trên máy để đưa gợi ý vào hàng chờ duyệt. '
        'Máy ảnh, thư viện ảnh và micro chỉ mở khi bạn chủ động quét hóa đơn hoặc nói để ghi.\n'
        'Tính năng AI chỉ chạy bằng khóa API riêng của bạn và gửi thẳng tới nhà cung cấp bạn chọn.',
  ),
  _LegalSection(
    '5. Chế độ dùng thử (Demo)',
    'Chế độ demo dùng dữ liệu mẫu tách biệt hoàn toàn với sổ chi tiêu thật và tạm tắt đồng bộ, đọc thông báo thật và gọi AI. '
        'Khi thoát demo, toàn bộ dữ liệu mẫu được xóa sạch.',
  ),
  _LegalSection(
    '6. Liên hệ',
    'Người phát hành: ${EzWalletPublisherInfo.publisherName}\n'
        'Thương hiệu: ${EzWalletPublisherInfo.brandLabel}\n'
        'Email: ${EzWalletPublisherInfo.contactEmail}\n'
        'Khu vực: ${EzWalletPublisherInfo.regionVi}',
  ),
];

const List<_LegalSection> _privacySectionsEn = [
  _LegalSection(
    '1. Local Data Storage',
    'EZWallet is published by ${EzWalletPublisherInfo.brandLabelEn}. '
        'Your ledger, wallets, budgets, and stock entries stay directly on your device. '
        'Data leaves your device only when you enable Google Drive sync or use AI features.',
  ),
  _LegalSection(
    '2. Share Anonymous Stats (ENABLED BY DEFAULT)',
    '"Share anonymous stats" is ENABLED BY DEFAULT to improve bank alert recognition, capped at 5 patterns per day. '
        'Personal financial data (amounts, balances, account numbers, names, transfer notes, OTPs, audio, and receipt images) never leaves your device.\n'
        'Turn it off anytime in Settings → Auto-capture & Alerts → "Share anonymous stats". Uploads stop immediately.',
  ),
  _LegalSection(
    '3. Google Drive Sync',
    'When you sign in and enable sync, backups are stored directly in your personal Google Drive. '
        'The publisher cannot store or access your backup files.',
  ),
  _LegalSection(
    '4. Permissions & AI',
    'Notification access is processed on-device to place suggestions in your review queue. '
        'Camera, photos, and microphone activate only when you scan a receipt or speak to log.\n'
        'AI features use your own API key and send requests directly to the provider you select.',
  ),
  _LegalSection(
    '5. Isolated Demo Mode',
    'Demo mode uses sample data completely isolated from your real ledger and pauses sync, live alerts, and AI calls. '
        'Exiting demo wipes all sample data cleanly.',
  ),
  _LegalSection(
    '6. Contact',
    'Publisher: ${EzWalletPublisherInfo.publisherName}\n'
        'Brand: ${EzWalletPublisherInfo.brandLabelEn}\n'
        'Email: ${EzWalletPublisherInfo.contactEmail}\n'
        'Region: ${EzWalletPublisherInfo.regionEn}',
  ),
];

const List<_LegalSection> _termsSectionsVi = [
  _LegalSection(
    '1. Chấp nhận điều khoản',
    'Khi sử dụng EZWallet do ${EzWalletPublisherInfo.brandLabel} phát hành, '
        'bạn đồng ý với điều khoản này và Chính sách quyền riêng tư đi kèm.',
  ),
  _LegalSection(
    '2. Miễn trừ tài chính',
    'EZWallet là công cụ ghi chép và theo dõi tài chính cá nhân. '
        'Biểu đồ, tỷ giá, dữ liệu thị trường và mã cổ phiếu mẫu trong demo chỉ để tham khảo, '
        'không phải lời khuyên đầu tư, thuế hay pháp lý.',
  ),
  _LegalSection(
    '3. Trách nhiệm sao lưu',
    'Vì dữ liệu lưu chủ yếu trên máy của bạn, hãy chủ động bật sao lưu Google Drive '
        'hoặc xuất bản dự phòng định kỳ để tránh mất dữ liệu khi đổi máy.',
  ),
  _LegalSection(
    '4. Tiện ích mở rộng & Bên thứ ba',
    'Các tiện ích mẫu chạy trong vùng tách biệt. Khi bạn tự cài tiện ích ngoài hoặc dùng khóa API AI riêng, '
        'bạn tự chịu trách nhiệm về chi phí và điều khoản của nhà cung cấp đó.',
  ),
  _LegalSection(
    '5. Liên hệ',
    'Người phát hành: ${EzWalletPublisherInfo.publisherName}\n'
        'Thương hiệu: ${EzWalletPublisherInfo.brandLabel}\n'
        'Email: ${EzWalletPublisherInfo.contactEmail}\n'
        'Khu vực: ${EzWalletPublisherInfo.regionVi}',
  ),
];

const List<_LegalSection> _termsSectionsEn = [
  _LegalSection(
    '1. Acceptance of Terms',
    'By using EZWallet published by ${EzWalletPublisherInfo.brandLabelEn}, '
        'you agree to these terms and the accompanying Privacy Policy.',
  ),
  _LegalSection(
    '2. Financial Disclaimer',
    'EZWallet is a personal finance tracking tool. '
        'Charts, exchange rates, market data, and demo stock tickers are for reference only '
        'and do not constitute investment, tax, or legal advice.',
  ),
  _LegalSection(
    '3. Backup Responsibility',
    'Because data is stored mainly on your device, enable Google Drive backups '
        'or export periodic copies to prevent loss when switching phones.',
  ),
  _LegalSection(
    '4. Add-ons & Third Parties',
    'Sample add-ons run in isolation. When installing external add-ons or using your own AI API keys, '
        'you are responsible for usage costs and third-party terms.',
  ),
  _LegalSection(
    '5. Contact',
    'Publisher: ${EzWalletPublisherInfo.publisherName}\n'
        'Brand: ${EzWalletPublisherInfo.brandLabelEn}\n'
        'Email: ${EzWalletPublisherInfo.contactEmail}\n'
        'Region: ${EzWalletPublisherInfo.regionEn}',
  ),
];
