import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/features/settings/pages/settings_control_center.dart';
import 'package:budget/features/settings/registry/settings_registry.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/aboutPage.dart';
import 'package:budget/pages/editWalletsPage.dart';
import 'package:budget/pages/onboarding/feature_scene_media.dart';
import 'package:budget/pages/onboarding/onboarding_motion_media.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_features/plugins/pages/plugins_hub_entry.dart';
import 'package:budget/v2_features/receipt_ocr/ocr_scanner_page.dart';
import 'package:budget/v2_features/stocks/pages/securities_wallet_detail_page.dart';
import 'package:flutter/material.dart';

class _DiscoveryFeatureSpec {
  const _DiscoveryFeatureSpec({
    required this.scene,
    required this.kickerVi,
    required this.kickerEn,
    required this.titleVi,
    required this.titleEn,
    required this.detailVi,
    required this.detailEn,
    required this.openLabelVi,
    required this.openLabelEn,
    required this.onOpen,
    this.noteVi,
    this.noteEn,
  });

  final OnboardingMediaScene scene;
  final String kickerVi;
  final String kickerEn;
  final String titleVi;
  final String titleEn;
  final String detailVi;
  final String detailEn;
  final String openLabelVi;
  final String openLabelEn;
  final String? noteVi;
  final String? noteEn;
  final void Function(BuildContext context) onOpen;
}

final List<_DiscoveryFeatureSpec> _kDiscoveryFeatures = [
  _DiscoveryFeatureSpec(
    scene: OnboardingMediaScene.voice,
    kickerVi: 'Giọng nói',
    kickerEn: 'Voice',
    titleVi: 'Nói là ghi.',
    titleEn: 'Just say it.',
    detailVi:
        'Đọc một câu ngắn, EZWallet tự tách số tiền và danh mục để bạn kiểm tra rồi lưu.',
    detailEn:
        'Speak a short sentence and EZWallet extracts the amount and category before saving.',
    noteVi: 'Cần tải gói giọng nói offline ~28–38 MB.',
    noteEn: 'Requires ~28–38 MB offline voice pack.',
    openLabelVi: 'Mở cài đặt giọng nói',
    openLabelEn: 'Open voice settings',
    onOpen: (context) => openSettingsHub(context, SettingHub.aiAssistant),
  ),
  _DiscoveryFeatureSpec(
    scene: OnboardingMediaScene.notifications,
    kickerVi: 'Thông báo',
    kickerEn: 'Bank alerts',
    titleVi: 'Ngân hàng báo, EZWallet ghi.',
    titleEn: 'Bank pings, EZWallet logs.',
    detailVi:
        'Biến động số dư được đưa vào hàng chờ duyệt ngay trên máy, không gửi ra ngoài.',
    detailEn:
        'Transfer alerts are queued locally for your quick approval with no external tracking.',
    noteVi: 'Chỉ hỗ trợ trên Android.',
    noteEn: 'Available on Android only.',
    openLabelVi: 'Thiết lập tự động đọc',
    openLabelEn: 'Set up auto-capture',
    onOpen: (context) => openSettingsHub(context, SettingHub.automation),
  ),
  _DiscoveryFeatureSpec(
    scene: OnboardingMediaScene.receipt,
    kickerVi: 'Hóa đơn',
    kickerEn: 'Receipts',
    titleVi: 'Chụp là xong.',
    titleEn: 'Snap it.',
    detailVi:
        'Quét hóa đơn mua sắm, biên lai chuyển khoản hoặc ảnh lệnh khớp chứng khoán.',
    detailEn:
        'Scan shopping receipts, bank transfer slips, or stock order confirmations.',
    noteVi: 'Quét nâng cao bằng AI cần API key riêng.',
    noteEn: 'Advanced AI scanning requires your own API key.',
    openLabelVi: 'Mở máy quét',
    openLabelEn: 'Open scanner',
    onOpen: (context) => OcrScannerPage.open(context),
  ),
  _DiscoveryFeatureSpec(
    scene: OnboardingMediaScene.multiWallet,
    kickerVi: 'Nhiều ví',
    kickerEn: 'Multi-wallet',
    titleVi: 'Mỗi khoản một ví.',
    titleEn: 'A wallet for everything.',
    detailVi:
        'Tách riêng tiền mặt, ngân hàng, tiết kiệm và theo dõi tổng tài sản ròng rõ ràng.',
    detailEn:
        'Separate cash, bank, and savings wallets while viewing net worth altogether.',
    openLabelVi: 'Quản lý ví',
    openLabelEn: 'Manage wallets',
    onOpen: (context) => pushRoute(context, EditWalletsPage()),
  ),
  _DiscoveryFeatureSpec(
    scene: OnboardingMediaScene.stocks,
    kickerVi: 'Chứng khoán',
    kickerEn: 'Stocks',
    titleVi: 'Cổ phiếu cũng có ví.',
    titleEn: 'Stocks get a wallet too.',
    detailVi:
        'Quản lý tiền khả dụng, danh mục cổ phiếu đang nắm giữ và lãi/lỗ ngay cạnh chi tiêu.',
    detailEn:
        'Track available cash, stock holdings, and realized or unrealized P&L beside spending.',
    openLabelVi: 'Mở ví chứng khoán',
    openLabelEn: 'Open stock wallet',
    onOpen: (context) =>
        pushRoute(context, const SecuritiesWalletDetailPage()),
  ),
  _DiscoveryFeatureSpec(
    scene: OnboardingMediaScene.plugins,
    kickerVi: 'Tiện ích',
    kickerEn: 'Plugins',
    titleVi: 'Cần gì cài nấy.',
    titleEn: 'Add what you need.',
    detailVi:
        'Cài thêm công cụ chia tiền, tính lãi kép, lương net và sổ vàng ngay trong ứng dụng.',
    detailEn:
        'Install verified extras from the official catalog while keeping your ledger isolated.',
    noteVi: 'Chỉ hỗ trợ trên Android.',
    noteEn: 'Available on Android only.',
    openLabelVi: 'Mở kho tiện ích',
    openLabelEn: 'Open plugin hub',
    onOpen: (context) => pushRoute(context, const PluginsHubPage()),
  ),
];

/// In-app Feature Discovery Hub replacing the external GitHub README link on
/// the More tab's `? Trợ giúp` button.
///
/// The scrollable grid renders **only** 1080p WebP posters (0 video decoders).
/// Tapping any card opens a spotlight sheet that plays that single scene's
/// 1080p looping HEVC video with a direct action button.
class FeatureDiscoveryHubPage extends StatelessWidget {
  const FeatureDiscoveryHubPage({super.key});

  static const String _docsUrl =
      'https://github.com/SANGDITOIVE/EZWallet#readme';

  @override
  Widget build(BuildContext context) {
    final bool isVi = isVietnameseLocale(context);
    final ProTokens pro = context.pro;
    final double width = MediaQuery.sizeOf(context).width;
    final int crossAxisCount = width >= 600 ? 3 : 2;

    return Scaffold(
      backgroundColor: pro.bgBase,
      appBar: AppBar(
        backgroundColor: pro.bgBase,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: pro.textPrimary),
        title: Text(
          isVi ? 'Khám phá EZWallet' : 'Explore EZWallet',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: pro.textPrimary,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          IconButton(
            tooltip: isVi ? 'Tài liệu GitHub' : 'GitHub Docs',
            onPressed: () {
              HapticService.instance.play(Haptic.tap);
              openUrl(_docsUrl);
            },
            icon: Icon(Icons.menu_book_outlined, color: pro.textPrimary),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 920),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top hero card using V0 welcome scene (1 decoder)
                  FeatureSceneMedia(
                    scene: OnboardingMediaScene.welcome,
                    height: width >= 600 ? 204 : 176,
                    borderRadius: BorderRadius.circular(20),
                    showBottomScrim: true,
                    scrimOpacity: pro.isDark ? 0.90 : 0.92,
                    borderColor: pro.borderSubtle,
                    alignment: const Alignment(0, -0.15),
                    overlayChild: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isVi ? 'Khám phá EZWallet' : 'Explore EZWallet',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: pro.textPrimary,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isVi
                                ? 'Chạm từng thẻ để xem nhanh video hướng dẫn.'
                                : 'Tap any card to preview a feature in motion.',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: pro.textSecondary,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: pro.pillSelectedBg,
                              foregroundColor: pro.pillSelectedFg,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 10,
                              ),
                              minimumSize: const Size(0, 38),
                              shape: const StadiumBorder(),
                            ),
                            onPressed: () {
                              HapticService.instance.play(Haptic.tap);
                              openOnBoarding(context);
                            },
                            child: Text(
                              isVi ? 'Xem lại giới thiệu' : 'Replay intro',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    isVi ? 'Tính năng nổi bật' : 'Highlights',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: pro.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _kDiscoveryFeatures.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: width >= 600 ? 0.92 : 0.78,
                    ),
                    itemBuilder: (context, index) {
                      final _DiscoveryFeatureSpec item =
                          _kDiscoveryFeatures[index];
                      return _DiscoveryPosterCard(
                        spec: item,
                        isVi: isVi,
                        onTap: () => _openSpotlightSheet(context, item, isVi),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  Center(
                    child: TextButton(
                      onPressed: () {
                        HapticService.instance.play(Haptic.tap);
                        openUrl(_docsUrl);
                      },
                      child: Text(
                        isVi ? 'Tài liệu GitHub' : 'GitHub Docs',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: pro.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openSpotlightSheet(
    BuildContext context,
    _DiscoveryFeatureSpec spec,
    bool isVi,
  ) {
    HapticService.instance.play(Haptic.select);
    final ProTokens pro = context.pro;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: pro.bgElevated2,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => _FeatureSpotlightSheet(spec: spec, isVi: isVi),
    );
  }
}

class _DiscoveryPosterCard extends StatelessWidget {
  const _DiscoveryPosterCard({
    required this.spec,
    required this.isVi,
    required this.onTap,
  });

  final _DiscoveryFeatureSpec spec;
  final bool isVi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ProTokens pro = context.pro;
    final BorderRadius radius = BorderRadius.circular(18);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: FeatureScenePoster(
          scene: spec.scene,
          borderRadius: radius,
          borderColor: pro.borderSubtle,
          showBottomScrim: true,
          scrimOpacity: pro.isDark ? 0.92 : 0.94,
          alignment: const Alignment(0, -0.15),
          overlayChild: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(
                  alignment: Alignment.topRight,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: pro.bgBase.withOpacity(0.55),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: pro.borderSubtle.withOpacity(0.8),
                      ),
                    ),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      size: 16,
                      color: pro.textPrimary,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  isVi ? spec.kickerVi : spec.kickerEn,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: pro.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isVi ? spec.titleVi : spec.titleEn,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: pro.textPrimary,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FeatureSpotlightSheet extends StatelessWidget {
  const _FeatureSpotlightSheet({
    required this.spec,
    required this.isVi,
  });

  final _DiscoveryFeatureSpec spec;
  final bool isVi;

  @override
  Widget build(BuildContext context) {
    final ProTokens pro = context.pro;
    final String? note = isVi ? spec.noteVi : spec.noteEn;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FeatureSceneMedia(
                  scene: spec.scene,
                  height: 248,
                  borderRadius: BorderRadius.circular(20),
                  showBottomScrim: true,
                  scrimOpacity: 0.72,
                  borderColor: pro.borderSubtle,
                  alignment: const Alignment(0, -0.15),
                ),
                const SizedBox(height: 16),
                Text(
                  isVi ? spec.kickerVi : spec.kickerEn,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: pro.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isVi ? spec.titleVi : spec.titleEn,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: pro.textPrimary,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isVi ? spec.detailVi : spec.detailEn,
                  style: TextStyle(
                    fontSize: 14,
                    color: pro.textSecondary,
                    height: 1.45,
                  ),
                ),
                if (note != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    note,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: pro.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: pro.textPrimary,
                            side: BorderSide(color: pro.borderSubtle),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(
                            isVi ? 'Đóng' : 'Close',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 46,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: pro.pillSelectedBg,
                            foregroundColor: pro.pillSelectedFg,
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () {
                            final NavigatorState nav = Navigator.of(context);
                            final BuildContext parentContext = nav.context;
                            nav.pop();
                            spec.onOpen(parentContext);
                          },
                          child: Text(
                            isVi ? spec.openLabelVi : spec.openLabelEn,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
