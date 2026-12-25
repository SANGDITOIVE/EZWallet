import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/demoModeManager.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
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
  static const String addressPhone = 'HANOI - VIETNAM - 84+ 865366368';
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

  final LegalDocType initialType;
  final bool? forceVietnamese;

  @override
  State<LegalDocPage> createState() => _LegalDocPageState();
}

class _LegalDocPageState extends State<LegalDocPage> {
  late LegalDocType _activeType = widget.initialType;
  bool? _viOverride;

  @override
  void initState() {
    super.initState();
    _viOverride = widget.forceVietnamese;
  }

  @override
  Widget build(BuildContext context) {
    final pro = context.pro;
    final bool isVi = _viOverride ?? isVietnameseLocale(context);
    final isPrivacy = _activeType == LegalDocType.privacyPolicy;
    final title = isPrivacy
        ? (isVi ? 'Chính sách quyền riêng tư' : 'Privacy Policy')
        : (isVi ? 'Điều khoản sử dụng' : 'Terms of Use');

    final String langNotice = isVi
        ? ''
        : 'Translation notice: If there is any discrepancy, the Vietnamese version prevails. '
            '(Trường hợp có khác biệt, bản tiếng Việt được ưu tiên.)\n\n';
    final List<_LegalSection> sections = isPrivacy
        ? (isVi ? _privacySectionsVi : _privacySectionsEn)
        : (isVi ? _termsSectionsVi : _termsSectionsEn);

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
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
              children: [
                // Switch tabs between Privacy & Terms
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
                      Text(
                        isVi
                            ? 'Tài liệu này là bản nháp phục vụ thử nghiệm và cần được người có chuyên môn pháp lý rà soát trước khi phát hành chính thức. Bản tiếng Việt là bản chính.'
                            : 'This document is a draft pending legal review. If there is any discrepancy, the Vietnamese version prevails. (Trường hợp có khác biệt, bản tiếng Việt được ưu tiên.)',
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
                                'Khu vực / SĐT: ${EzWalletPublisherInfo.addressPhone}'
                            : 'Publisher: ${EzWalletPublisherInfo.publisherName}\n'
                                'Brand: ${EzWalletPublisherInfo.brandLabelEn}\n'
                                'Email: ${EzWalletPublisherInfo.contactEmail}\n'
                                'Location / Phone: ${EzWalletPublisherInfo.addressPhone}',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: pro.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (langNotice.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      langNotice.trim(),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontStyle: FontStyle.italic,
                        color: pro.textTertiary,
                      ),
                    ),
                  ),
                for (final section in sections) ...[
                  Padding(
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
                            section.heading,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: pro.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            section.body,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.55,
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
    '1. Nguyên tắc lưu trữ dữ liệu',
    'EZWallet được phát triển bởi ${EzWalletPublisherInfo.brandLabel}. '
        'Sổ chi tiêu, ví tiền, ngân sách, mục tiêu tiết kiệm, danh mục cổ phiếu và ghi chú '
        'lưu trực tiếp trên thiết bị của bạn bằng cơ sở dữ liệu SQLite nội bộ. '
        'Chỉ khi bạn bật đồng bộ Google Drive hoặc dùng tính năng AI thì dữ liệu tương ứng mới được gửi đi.',
  ),
  _LegalSection(
    '2. Gửi thống kê ẩn danh (BẬT sẵn)',
    'Tùy chọn "Gửi thống kê ẩn danh" được BẬT SẴN trong bước thiết lập ban đầu. '
        'Khi được bật và máy chủ tiếp nhận (Cloudflare Worker) được cấu hình ở bản phát hành, '
        'EZWallet có thể gửi tối đa 5 thống kê ẩn danh mỗi ngày với cấu trúc:\n'
        '• schemaVersion, appBuild, packageName (tên gói ứng dụng gửi thông báo ngân hàng/ví)\n'
        '• direction (thu/chi), abstractTemplate (mẫu cấu trúc đã thay thế dữ liệu thật), patternHash, ephemeralBucket\n\n'
        'Dữ liệu KHÔNG BAO GIỜ rời khỏi thiết bị: số tiền, số dư, số tài khoản, tên người/đơn vị, '
        'nội dung chuyển khoản, mã OTP/CVV, tệp âm thanh, hình ảnh hóa đơn, email hoặc định danh cá nhân.\n\n'
        'Cách tắt ngay lập tức: mở Cài đặt → Tự động ghi nhận & Thông báo → tắt "Gửi thống kê ẩn danh". '
        'Khi tắt, EZWallet ngừng gửi thống kê ẩn danh ngay lập tức.',
  ),
  _LegalSection(
    '3. Đồng bộ Google Drive & Sao lưu',
    'Nếu bạn chủ động đăng nhập Google và bật đồng bộ, bản sao dữ liệu sẽ được lưu trực tiếp vào '
        'không gian Google Drive cá nhân của bạn (phạm vi drive.file). Nhà phát hành không lưu giữ hay truy cập bản sao lưu này.',
  ),
  _LegalSection(
    '4. Quyền truy cập & Tính năng AI / Giọng nói',
    '• Quyền đọc thông báo (chỉ khi bạn cấp): chỉ xử lý trên thiết bị để đưa gợi ý vào Hộp thư duyệt.\n'
        '• Camera / Thư viện ảnh & Micro: chỉ kích hoạt khi bạn chủ động quét hóa đơn hoặc nhập bằng giọng nói.\n'
        '• Kết nối API AI: chỉ dùng khóa API (API key) do chính bạn cấu hình và gọi trực tiếp tới nhà cung cấp bạn chọn.\n'
        '• Tải mô hình giọng nói & gói quy tắc OTA: mặc định bật "Chỉ tải khi có Wi-Fi" để tiết kiệm dữ liệu di động.',
  ),
  _LegalSection(
    '5. Chế độ Demo tách biệt hoàn toàn',
    'Khi dùng chế độ Preview Demo, EZWallet tạo cơ sở dữ liệu riêng (`demo_db.sqlite`) và tạm khóa '
        'đồng bộ Google Drive, đọc thông báo thật, sao lưu/xuất dữ liệu, gọi AI và gửi tín hiệu ẩn danh. '
        'Khi thoát Demo (hoặc mở lại ứng dụng sau khi bị đóng đột ngột), dữ liệu demo được xóa sạch.',
  ),
  _LegalSection(
    '6. Liên hệ về quyền riêng tư',
    'Mọi thắc mắc hoặc yêu cầu hỗ trợ xin gửi về:\n'
        '• Người phát hành: ${EzWalletPublisherInfo.publisherName}\n'
        '• Thương hiệu: ${EzWalletPublisherInfo.brandLabel}\n'
        '• Email: ${EzWalletPublisherInfo.contactEmail}\n'
        '• Khu vực / SĐT: ${EzWalletPublisherInfo.addressPhone}',
  ),
];

const List<_LegalSection> _privacySectionsEn = [
  _LegalSection(
    '1. Data Storage Principle',
    'EZWallet is published by ${EzWalletPublisherInfo.brandLabelEn}. '
        'Your ledger, wallets, budgets, savings goals, stock portfolio entries, and notes '
        'are stored locally on your device using SQLite. '
        'Corresponding data is sent off-device only when you enable Google Drive sync or AI features.',
  ),
  _LegalSection(
    '2. Share Anonymous Stats (Enabled by Default)',
    'The "Share anonymous stats" option is ENABLED BY DEFAULT during onboarding. '
        'When enabled and the Cloudflare Worker endpoint is configured for a build, EZWallet may '
        'send at most 5 anonymous stats per day containing only:\n'
        '• schemaVersion, appBuild, packageName (notification source package)\n'
        '• direction (income/expense), abstractTemplate (sanitized structural pattern), patternHash, ephemeralBucket\n\n'
        'NEVER sent off-device: amounts, balances, account numbers, names, transfer notes, '
        'OTP/CVV codes, audio recordings, receipt images, emails, or personal identifiers.\n\n'
        'How to opt out immediately: go to Settings → Auto-capture & Alerts → turn off "Share anonymous stats". '
        'Uploads stop immediately once disabled.',
  ),
  _LegalSection(
    '3. Google Drive Sync & Backups',
    'If you choose to sign in with Google and enable sync, backups are stored directly in your own '
        'Google Drive space (drive.file scope). The publisher does not hold or access your backup files.',
  ),
  _LegalSection(
    '4. Permissions, AI & Voice Features',
    '• Notification access (optional): processed on-device to stage items into your Review Inbox.\n'
        '• Camera / Photos & Microphone: activated only when you scan a receipt or use voice input.\n'
        '• AI APIs: executed only with API keys you supply directly to the provider you choose.\n'
        '• Offline voice models & OTA rule packs: "Wi-Fi only downloads" is enabled by default.',
  ),
  _LegalSection(
    '5. Isolated Preview Demo Mode',
    'Preview Demo runs in a dedicated database (`demo_db.sqlite`) and disables Drive sync, '
        'real notification capture, backups/exports, real AI calls, and anonymous signal uploads. '
        'Exiting Demo (or relaunching after an abrupt kill) removes the demo database cleanly.',
  ),
  _LegalSection(
    '6. Privacy Contact',
    'Publisher: ${EzWalletPublisherInfo.publisherName}\n'
        'Brand: ${EzWalletPublisherInfo.brandLabelEn}\n'
        'Email: ${EzWalletPublisherInfo.contactEmail}\n'
        'Location / Phone: ${EzWalletPublisherInfo.addressPhone}',
  ),
];

const List<_LegalSection> _termsSectionsVi = [
  _LegalSection(
    '1. Chấp nhận điều khoản',
    'Khi sử dụng EZWallet do ${EzWalletPublisherInfo.brandLabel} phát hành, bạn đồng ý với '
        'các điều khoản sử dụng này và Chính sách quyền riêng tư đi kèm.',
  ),
  _LegalSection(
    '2. Mục đích sử dụng & Miễn trừ tài chính',
    'EZWallet là công cụ ghi chép và theo dõi tài chính cá nhân. Số liệu phân tích, tỷ giá, '
        'dữ liệu thị trường chứng khoán và nội dung trong chế độ Demo (bao gồm các mã cổ phiếu hư cấu) '
        'chỉ mang tính chất tham khảo/minh họa — KHÔNG phải lời khuyên đầu tư, thuế hay pháp lý.',
  ),
  _LegalSection(
    '3. Trách nhiệm sao lưu dữ liệu',
    'Vì dữ liệu được lưu chủ yếu trên thiết bị của bạn, bạn nên chủ động bật sao lưu Google Drive '
        'hoặc xuất file dự phòng định kỳ để tránh mất dữ liệu khi đổi máy hoặc gỡ ứng dụng.',
  ),
  _LegalSection(
    '4. Plugin mở rộng & Dịch vụ bên thứ ba',
    'Các plugin mẫu hoạt động trong vùng cô lập (sandbox). Khi bạn tự cài đặt plugin ngoài hoặc '
        'nhập khóa API AI của riêng mình, bạn tự chịu trách nhiệm về nội dung, chi phí và tuân thủ điều khoản của bên thứ ba đó.',
  ),
  _LegalSection(
    '5. Liên hệ',
    'Người phát hành: ${EzWalletPublisherInfo.publisherName}\n'
        'Thương hiệu: ${EzWalletPublisherInfo.brandLabel}\n'
        'Email: ${EzWalletPublisherInfo.contactEmail}\n'
        'Khu vực / SĐT: ${EzWalletPublisherInfo.addressPhone}',
  ),
];

const List<_LegalSection> _termsSectionsEn = [
  _LegalSection(
    '1. Acceptance of Terms',
    'By using EZWallet published by ${EzWalletPublisherInfo.brandLabelEn}, you agree to '
        'these Terms of Use and the accompanying Privacy Policy.',
  ),
  _LegalSection(
    '2. Purpose & Financial Disclaimer',
    'EZWallet is a personal finance tracking utility. Charts, exchange rates, market data, '
        'and Preview Demo records (including fictional stock tickers) are for informational/illustrative '
        'purposes only and do NOT constitute investment, tax, or legal advice.',
  ),
  _LegalSection(
    '3. Backup Responsibility',
    'Because data is primarily stored locally on your device, please enable Google Drive backups '
        'or export periodic backups to prevent data loss when switching devices or uninstalling.',
  ),
  _LegalSection(
    '4. Plugins & Third-Party Services',
    'Sample plugins run in an isolated sandbox. If you install third-party plugins or provide your '
        'own AI API keys, you are responsible for their content, usage costs, and third-party terms.',
  ),
  _LegalSection(
    '5. Contact',
    'Publisher: ${EzWalletPublisherInfo.publisherName}\n'
        'Brand: ${EzWalletPublisherInfo.brandLabelEn}\n'
        'Email: ${EzWalletPublisherInfo.contactEmail}\n'
        'Location / Phone: ${EzWalletPublisherInfo.addressPhone}',
  ),
];
