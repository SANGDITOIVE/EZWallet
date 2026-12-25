import 'package:budget/core/theme/pro_assets.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/demoModeManager.dart';
import 'package:budget/database/generatePreviewData.dart';
import 'package:budget/database/initializeDefaultDatabase.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/legalDocsPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/languageMap.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_core/network/wifi_only_download_prefs.dart';
import 'package:budget/v2_core/widgets/distortion_wave.dart';
import 'package:budget/v2_data/parsers/auto_rule_consent_prefs.dart';
import 'package:budget/v2_features/widgets/widget_snapshot_service.dart';
import 'package:budget/widgets/currencyPicker.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class _FeatureSlideSpec {
  final String assetFileName;
  final String titleVi;
  final String titleEn;
  final String subtitleVi;
  final String subtitleEn;
  final IconData icon;
  final List<String> pillsVi;
  final List<String> pillsEn;
  final String Function(ProAssets assets) fallbackAsset;

  const _FeatureSlideSpec({
    required this.assetFileName,
    required this.titleVi,
    required this.titleEn,
    required this.subtitleVi,
    required this.subtitleEn,
    required this.icon,
    required this.pillsVi,
    required this.pillsEn,
    required this.fallbackAsset,
  });
}

final List<_FeatureSlideSpec> _kFeatureSlides = [
  _FeatureSlideSpec(
    assetFileName: 'feature_smart_capture.png',
    titleVi: 'Ghi nhanh đa nguồn & Hộp thư duyệt',
    titleEn: 'Smart Capture & Swipe Inbox',
    subtitleVi:
        'Nhập bằng giọng nói tiếng Việt, quét hóa đơn OCR và tự bắt thông báo ngân hàng vào Hộp thư duyệt quẹt thẻ trước khi lưu.',
    subtitleEn:
        'Capture via voice, receipt OCR, and bank notifications into a review inbox before posting to your ledger.',
    icon: Icons.mic_rounded,
    pillsVi: const ['Giọng nói', 'Quét hóa đơn', 'Thông báo'],
    pillsEn: const ['Voice', 'Receipt OCR', 'Notifications'],
    fallbackAsset: (a) => a.bentoCashflow,
  ),
  _FeatureSlideSpec(
    assetFileName: 'feature_multi_wallet.png',
    titleVi: 'Quản lý đa ví linh hoạt',
    titleEn: 'Multi-Wallet Management',
    subtitleVi:
        'Theo dõi đồng thời ví Tiền mặt, tài khoản Ngân hàng và danh mục Chứng khoán với biểu đồ giá ngoại tuyến.',
    subtitleEn:
        'Track Cash, Bank accounts, and Securities portfolios together with cached offline price charts.',
    icon: Icons.account_balance_wallet_rounded,
    pillsVi: const ['Tiền mặt', 'Ngân hàng', 'Chứng khoán'],
    pillsEn: const ['Cash', 'Bank', 'Securities'],
    fallbackAsset: (a) => a.heroNetWorth,
  ),
  _FeatureSlideSpec(
    assetFileName: 'feature_budget_goals.png',
    titleVi: 'Ngân sách, Định kỳ & Mục tiêu',
    titleEn: 'Budgets, Recurring & Goals',
    subtitleVi:
        'Kiểm soát chi tiêu theo danh mục, theo dõi đăng ký hàng tháng và tích lũy từng bước cho mục tiêu tiết kiệm.',
    subtitleEn:
        'Keep spending on track by category, monitor monthly subscriptions, and progress toward savings goals.',
    icon: Icons.savings_rounded,
    pillsVi: const ['Ngân sách', 'Định kỳ', 'Mục tiêu'],
    pillsEn: const ['Budgets', 'Recurring', 'Goals'],
    fallbackAsset: (a) => a.bannerOverview,
  ),
  _FeatureSlideSpec(
    assetFileName: 'feature_analytics.png',
    titleVi: 'Phân tích biểu đồ & Báo cáo',
    titleEn: 'Analytics & Cashflow Reports',
    subtitleVi:
        'Biểu đồ thu chi, phân bổ danh mục và xu hướng tài sản ròng rõ ràng trên cả điện thoại và máy tính bảng.',
    subtitleEn:
        'Clear cashflow breakdowns, category shares, and net worth trends tuned for phone and tablet.',
    icon: Icons.pie_chart_rounded,
    pillsVi: const ['Thu chi', 'Danh mục', 'Tài sản ròng'],
    pillsEn: const ['Cashflow', 'Categories', 'Net Worth'],
    fallbackAsset: (a) => a.bentoDonut,
  ),
  _FeatureSlideSpec(
    assetFileName: 'feature_plugins_sync.png',
    titleVi: 'Tiện ích mở rộng chạy trên máy',
    titleEn: 'Add-ons that run on device',
    subtitleVi:
        'Cài thêm tiện ích khi cần, chạy tách biệt và không đọc dữ liệu sổ chi tiêu của bạn.',
    subtitleEn:
        'Install extras only when you want them, isolated from your personal ledger.',
    icon: Icons.shield_rounded,
    pillsVi: const ['Tiện ích', 'Tách biệt', 'Riêng tư'],
    pillsEn: const ['Add-ons', 'Isolated', 'Private'],
    fallbackAsset: (a) => a.badgeEz,
  ),
];

class OnBoardingPage extends StatelessWidget {
  const OnBoardingPage({
    Key? key,
    this.popNavigationWhenDone = false,
    this.showPreviewDemoButton = true,
    this.initialStep = 0,
  }) : super(key: key);

  final bool popNavigationWhenDone;
  final bool showPreviewDemoButton;
  final int initialStep;

  @override
  Widget build(BuildContext context) {
    final pro = context.pro;
    return Scaffold(
      backgroundColor: pro.bgBase,
      resizeToAvoidBottomInset: true,
      body: OnBoardingPageBody(
        popNavigationWhenDone: popNavigationWhenDone,
        showPreviewDemoButton: showPreviewDemoButton,
        initialStep: initialStep,
      ),
    );
  }
}

class OnBoardingPageBody extends StatefulWidget {
  const OnBoardingPageBody({
    Key? key,
    this.popNavigationWhenDone = false,
    this.showPreviewDemoButton = true,
    this.initialStep = 0,
  }) : super(key: key);

  final bool popNavigationWhenDone;
  final bool showPreviewDemoButton;
  final int initialStep;

  @override
  State<OnBoardingPageBody> createState() => OnBoardingPageBodyState();
}

class OnBoardingPageBodyState extends State<OnBoardingPageBody> {
  static const int totalSteps = 6;

  late int _currentStep = widget.initialStep.clamp(0, totalSteps - 1);
  late final PageController _stepController =
      PageController(initialPage: _currentStep);
  final PageController _featureController = PageController();
  int _featureIndex = 0;

  // Step 3: Policy & Anonymous Signals (default ON)
  bool _autoRuleImprovementEnabled =
      AutoRuleConsentPrefs.isEnabled(sharedPreferences);

  // Step 4: First Wallet & Currency (default VND ₫)
  late final TextEditingController _walletNameController =
      TextEditingController(text: 'Tiền mặt');
  bool _walletNameTouched = false;
  final TextEditingController _walletBalanceController =
      TextEditingController();
  String _selectedCurrency = 'vnd';
  String _savedWalletSummaryName = '';

  // Step 5: Automation / AI / Voice (default Wi-Fi-only ON)
  bool _wifiOnlyDownloads = WifiOnlyDownloadPrefs.isEnabled(sharedPreferences);

  late final TapGestureRecognizer _privacyTap = TapGestureRecognizer()
    ..onTap = () => openLegalDocPage(context, LegalDocType.privacyPolicy);
  late final TapGestureRecognizer _termsTap = TapGestureRecognizer()
    ..onTap = () => openLegalDocPage(context, LegalDocType.termsOfUse);

  final FocusNode _focusNode = FocusNode();
  late FocusAttachment _focusAttachment;

  @override
  void initState() {
    super.initState();
    _focusAttachment = _focusNode.attach(context, onKeyEvent: (node, event) {
      if (event is KeyDownEvent) {
        if (event.logicalKey == LogicalKeyboardKey.escape) {
          if (widget.popNavigationWhenDone) {
            popRoute(context);
          }
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowRight &&
            _currentStep < totalSteps - 1 &&
            _currentStep != 2) {
          _goToStep(_currentStep + 1);
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowLeft &&
            _currentStep > 0) {
          _goToStep(_currentStep - 1);
          return KeyEventResult.handled;
        }
      }
      return KeyEventResult.ignored;
    });

    Future.delayed(Duration.zero, () async {
      if (!DemoModeManager.isActive) {
        await initializeDefaultDatabase();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_walletNameTouched) {
      final defaultName = isVietnameseLocale(context) ? 'Tiền mặt' : 'Cash';
      if (_walletNameController.text != defaultName) {
        _walletNameController.text = defaultName;
      }
    }
  }

  Future<void> _switchLocale(String code) async {
    final target = supportedLocales[code];
    if (target == null) return;
    if (safeLocaleOf(context).languageCode == code &&
        appStateSettings['locale']?.toString() == code) {
      return;
    }
    appStateSettings['locale'] = code;
    final easyLoc = EasyLocalization.of(context);
    if (easyLoc != null) {
      await easyLoc.setLocale(target);
    }
    await updateSettings(
      'locale',
      code,
      pagesNeedingRefresh: [3],
      updateGlobalState: false,
    );
    initializeLocalizedMonthNames();
    WidgetSyncCoordinator.scheduleRefresh(
      delay: const Duration(milliseconds: 80),
    );
    if (!_walletNameTouched) {
      _walletNameController.text = code == 'vi' ? 'Tiền mặt' : 'Cash';
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _stepController.dispose();
    _featureController.dispose();
    _walletNameController.dispose();
    _walletBalanceController.dispose();
    _privacyTap.dispose();
    _termsTap.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _goToStep(int step) {
    final target = step.clamp(0, totalSteps - 1);
    setState(() => _currentStep = target);
    if (_stepController.hasClients) {
      _stepController.animateToPage(
        target,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _acceptPolicyAndContinue() async {
    await PolicyConsentPrefs.recordAcceptance(sharedPreferences);
    if (!mounted) return;
    _goToStep(3);
  }

  Future<void> _saveFirstWalletAndContinue() async {
    final isVi = isVietnameseLocale(context);
    final walletName = _walletNameController.text.trim().isEmpty
        ? (isVi ? 'Tiền mặt' : 'Cash')
        : _walletNameController.text.trim();
    _savedWalletSummaryName = walletName;
    if (!DemoModeManager.isActive) {
      final decimals = _selectedCurrency.toLowerCase() == 'vnd' ? 0 : 2;
      try {
        await initializeDefaultDatabase();
        final existing = await database.getAllWallets();
        if (existing.isNotEmpty) {
          final primary = existing.firstWhere(
            (w) => w.walletPk == (appStateSettings['selectedWalletPk'] ?? '0'),
            orElse: () => existing.first,
          );
          await database.createOrUpdateWallet(
            primary.copyWith(
              name: walletName,
              currency: Value(_selectedCurrency),
              decimals: decimals,
            ),
          );
        } else {
          await database.createOrUpdateWallet(
            TransactionWallet(
              walletPk: '0',
              name: walletName,
              dateCreated: DateTime.now(),
              order: 0,
              currency: _selectedCurrency,
              decimals: decimals,
              dateTimeModified: DateTime.now(),
              homePageWidgetDisplay: defaultWalletHomePageWidgetDisplay,
            ),
          );
        }

        // Optional initial balance entry
        final rawBal =
            _walletBalanceController.text.replaceAll(RegExp(r'[^0-9.]'), '');
        final parsedBal = double.tryParse(rawBal);
        if (parsedBal != null && parsedBal > 0) {
          final txId = 'onboarding-init-balance-${DateTime.now().millisecondsSinceEpoch}';
          await database.into(database.transactions).insertOnConflictUpdate(
                TransactionsCompanion.insert(
                  transactionPk: Value(txId),
                  name: isVi ? 'Số dư ban đầu' : 'Opening balance',
                  amount: parsedBal,
                  note: '',
                  categoryFk: '0',
                  walletFk: const Value('0'),
                  income: const Value(true),
                  paid: const Value(true),
                  dateCreated: Value(DateTime.now()),
                ),
              );
        }
      } catch (e) {
        debugPrint('Onboarding wallet setup note: $e');
      }
    }
    if (!mounted) return;
    _goToStep(4);
  }

  Future<void> nextNavigation({
    bool generatePreview = false,
    int? returnStep,
  }) async {
    if (generatePreview) {
      final isVi = isVietnameseLocale(context);
      openLoadingPopup(context);
      await DemoModeManager.enterDemoMode(
        returnStep: returnStep ?? _currentStep,
        isVietnamese: isVi,
        prefs: sharedPreferences,
      );
      if (mounted) {
        popRoute(context);
      }
      return;
    }

    if (widget.popNavigationWhenDone) {
      popRoute(context);
    } else {
      showDistortionWaveOverlay(
        context,
        type: DistortionWaveType.center,
        palette: DistortionWavePalette.colorful,
        waveStyle: DistortionWaveStyle.vibrant,
      );
      updateSettings(
        'hasOnboarded',
        true,
        pagesNeedingRefresh: [],
        updateGlobalState: true,
      );
    }
  }

  void _openCurrencySheet() {
    final isVi = isVietnameseLocale(context);
    openBottomSheet(
      context,
      const SizedBox.shrink(),
      customBuilder: (context2, scrollController, sheetState) {
        return CustomScrollView(
          controller: scrollController,
          slivers: [
            SliverToBoxAdapter(
              child: PopupFramework(
                title: isVi ? 'Chọn đơn vị tiền tệ' : 'Choose currency',
                subtitle: isVi
                    ? 'Mặc định là VND (₫), bạn có thể đổi bất cứ lúc nào.'
                    : 'Defaults to VND (₫). You can change it anytime.',
                bottomSafeAreaExtraPadding: false,
                child: const SizedBox.shrink(),
              ),
            ),
            CurrencyPicker(
              showExchangeRateInfoNotice: false,
              initialCurrency: _selectedCurrency,
              onSelected: (selected) {
                setState(() => _selectedCurrency = selected.toLowerCase());
                popRoute(context2);
              },
              onHasFocus: () {},
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    _focusAttachment.reparent();
    final pro = context.pro;
    final bool isVi = isVietnameseLocale(context);
    final media = MediaQuery.sizeOf(context);
    final bool isWide = media.width >= 760;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: pro.isPocket
              ? [pro.bgBase, pro.bgGradientBottom ?? pro.bgBase]
              : [pro.bgElevated, pro.bgBase],
        ),
      ),
      child: SafeArea(
        child: Stack(
          children: [
            // Subtle Pro ambient radial glow (OKX Lime or Pocket Glass Lavender)
            Positioned(
              top: -90,
              right: -70,
              child: IgnorePointer(
                child: Container(
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        pro.ambientGlowColor,
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (pro.isPocket)
              Positioned(
                bottom: -80,
                left: -60,
                child: IgnorePointer(
                  child: Container(
                    width: 260,
                    height: 260,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          const Color(0x28FF9F94),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            Column(
              children: [
                // Single top progress indicator across the entire flow + flag picker on Welcome only
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 960),
                      child: Row(
                        children: [
                          if (_currentStep > 0)
                            IconButton(
                              tooltip: isVi ? 'Quay lại' : 'Back',
                              onPressed: () => _goToStep(_currentStep - 1),
                              icon: Icon(
                                Icons.arrow_back_rounded,
                                color: pro.textPrimary,
                              ),
                            )
                          else if (widget.popNavigationWhenDone)
                            IconButton(
                              tooltip: isVi ? 'Đóng' : 'Close',
                              onPressed: () => popRoute(context),
                              icon: Icon(
                                Icons.close_rounded,
                                color: pro.textPrimary,
                              ),
                            )
                          else
                            const SizedBox(width: 12),
                          Expanded(
                            child: _StepProgressBar(
                              currentStep: _currentStep,
                              totalSteps: totalSteps,
                            ),
                          ),
                          if (_currentStep == 0)
                            Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: _LanguageFlagSelector(
                                isVietnamese: isVi,
                                onSelect: _switchLocale,
                              ),
                            )
                          else
                            const SizedBox(width: 12),
                        ],
                      ),
                    ),
                  ),
                ),
                // Main step content (text crossfades smoothly ~200ms on language switch)
                Expanded(
                  child: PageView(
                    controller: _stepController,
                    physics: const NeverScrollableScrollPhysics(),
                    onPageChanged: (i) => setState(() => _currentStep = i),
                    children: [
                      _buildStepWelcome(context, pro, isVi, isWide),
                      _buildStepFeatures(context, pro, isVi, isWide),
                      _buildStepPolicy(context, pro, isVi, isWide),
                      _buildStepWallet(context, pro, isVi, isWide),
                      _buildStepAutomation(context, pro, isVi, isWide),
                      _buildStepDone(context, pro, isVi, isWide),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Step 1: Welcome (+ Preview Demo for ALL locales)
  // ---------------------------------------------------------------------------
  Widget _buildStepWelcome(
    BuildContext context,
    ProTokens pro,
    bool isVi,
    bool isWide,
  ) {
    final hero = _ProOnboardingVisual(
      assetFileName: 'welcome_hero.png',
      fallbackAsset: (a) => a.heroNetWorth,
      icon: Icons.account_balance_wallet_rounded,
      tag: isVi ? 'EZWallet Pro • Local-first' : 'EZWallet Pro • Local-first',
      maxSize: isWide ? 340 : 250,
    );
    final body = AnimatedSwitcher(
      duration: const Duration(milliseconds: 200),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: Column(
        key: ValueKey<String>(isVi ? 'welcome_vi' : 'welcome_en'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment:
            isWide ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          Text(
            isVi ? 'Chào mừng đến với EZWallet' : 'Welcome to EZWallet',
            textAlign: isWide ? TextAlign.start : TextAlign.center,
            style: TextStyle(
              fontSize: isWide ? 32 : 26,
              fontWeight: FontWeight.w800,
              height: 1.15,
              color: pro.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isVi
                ? 'Ghi nhanh chi tiêu, theo dõi nhiều ví và chứng khoán ngay trên máy bạn.'
                : 'Log spending fast and track wallets and stocks right on your device.',
            textAlign: isWide ? TextAlign.start : TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.5,
              color: pro.textSecondary,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: isWide ? 280 : double.infinity,
            child: _ProPrimaryButton(
              label: isVi ? 'Bắt đầu' : 'Get started',
              onPressed: () => _goToStep(1),
            ),
          ),
          if (widget.showPreviewDemoButton) ...[
            const SizedBox(height: 12),
            SizedBox(
              width: isWide ? 280 : double.infinity,
              child: PreviewDemoButton(
                nextNavigation: nextNavigation,
                returnStep: 0,
                label: isVi ? 'Xem thử demo' : 'Try the demo',
              ),
            ),
          ],
        ],
      ),
    );

    return _ResponsiveOnboardingShell(
      isWide: isWide,
      visual: hero,
      content: body,
    );
  }

  // ---------------------------------------------------------------------------
  // Step 2: 5 Feature Highlights matching Demo 1-to-1
  // ---------------------------------------------------------------------------
  Widget _buildStepFeatures(
    BuildContext context,
    ProTokens pro,
    bool isVi,
    bool isWide,
  ) {
    final content = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _featureController,
                  itemCount: _kFeatureSlides.length,
                  onPageChanged: (i) => setState(() => _featureIndex = i),
                  itemBuilder: (ctx, i) {
                    final item = _kFeatureSlides[i];
                    final visual = _ProOnboardingVisual(
                      assetFileName: item.assetFileName,
                      fallbackAsset: item.fallbackAsset,
                      icon: item.icon,
                      tag: '',
                      maxSize: isWide ? 310 : 210,
                    );
                    final copy = Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: isWide
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      children: [
                        Text(
                          isVi ? item.titleVi : item.titleEn,
                          textAlign:
                              isWide ? TextAlign.start : TextAlign.center,
                          style: TextStyle(
                            fontSize: isWide ? 26 : 22,
                            fontWeight: FontWeight.w800,
                            height: 1.2,
                            color: pro.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          isVi ? item.subtitleVi : item.subtitleEn,
                          textAlign:
                              isWide ? TextAlign.start : TextAlign.center,
                          style: TextStyle(
                            fontSize: 14.5,
                            height: 1.5,
                            color: pro.textSecondary,
                          ),
                        ),
                        if (widget.showPreviewDemoButton) ...[
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: () => nextNavigation(
                              generatePreview: true,
                              returnStep: 1,
                            ),
                            child: Text(
                              isVi ? 'Thử ngay' : 'Try now',
                              style: TextStyle(
                                color: pro.brandLimeText,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        ],
                      ],
                    );
                    return _ResponsiveOnboardingShell(
                      isWide: isWide,
                      visual: visual,
                      content: copy,
                      compactPadding: true,
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: isWide ? 320 : double.infinity,
                child: _ProPrimaryButton(
                  label: isVi ? 'Tiếp tục' : 'Continue',
                  onPressed: () {
                    if (_featureIndex < _kFeatureSlides.length - 1) {
                      _featureController.nextPage(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                      );
                    } else {
                      _goToStep(2);
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return content;
  }

  // ---------------------------------------------------------------------------
  // Step 3: Policy Consent (NO checkbox) & Anonymous Signals Switch (default ON)
  // ---------------------------------------------------------------------------
  Widget _buildStepPolicy(
    BuildContext context,
    ProTokens pro,
    bool isVi,
    bool isWide,
  ) {
    final visual = _ProOnboardingVisual(
      assetFileName: 'feature_plugins_sync.png',
      fallbackAsset: (a) => a.badgeEz,
      icon: Icons.verified_user_rounded,
      tag: isVi ? 'Minh bạch & Quyền riêng tư' : 'Privacy First',
      maxSize: isWide ? 290 : 180,
    );

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isVi ? 'Quyền riêng tư & Điều khoản' : 'Privacy & Terms',
          style: TextStyle(
            fontSize: isWide ? 28 : 23,
            fontWeight: FontWeight.w800,
            color: pro.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        // Separate switch for anonymous recognition signals (default ON)
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          decoration: BoxDecoration(
            color: pro.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: pro.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isVi
                          ? 'Cải thiện độ chính xác nhận diện'
                          : 'Improve recognition accuracy',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: pro.textPrimary,
                      ),
                    ),
                  ),
                  Switch.adaptive(
                    value: _autoRuleImprovementEnabled,
                    activeColor: pro.brandLimeText,
                    onChanged: (value) async {
                      setState(() => _autoRuleImprovementEnabled = value);
                      await AutoRuleConsentPrefs.setEnabled(
                        sharedPreferences,
                        value,
                      );
                    },
                  ),
                ],
              ),
              Text(
                isVi
                    ? 'Đang bật sẵn, bạn có thể tắt bất cứ lúc nào trong Cài đặt'
                    : 'Enabled by default; you can turn this off anytime in Settings',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: pro.brandLimeText,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isVi
                    ? 'Chỉ dùng tín hiệu cấu trúc ẩn danh (không gửi số tiền, số dư, tài khoản, OTP, âm thanh hay ảnh hóa đơn).'
                    : 'Uses anonymous structural signals only (no amounts, balances, accounts, OTPs, audio, or receipt images).',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: pro.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => showAutoRulePrivacyDetailsDialog(
                    context,
                    isVietnamese: isVi,
                  ),
                  child: Text(
                    isVi ? 'Tìm hiểu thêm' : 'Learn more',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: pro.brandLimeText,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        // Prominent consent notice with clickable offline links (NO checkbox!)
        RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: TextStyle(
              fontSize: 13.5,
              height: 1.5,
              color: pro.textSecondary,
            ),
            children: isVi
                ? [
                    const TextSpan(text: 'Bằng việc tiếp tục, bạn đồng ý với '),
                    TextSpan(
                      text: 'Chính sách quyền riêng tư',
                      style: TextStyle(
                        color: pro.brandLimeText,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                      ),
                      recognizer: _privacyTap,
                    ),
                    const TextSpan(text: ' và '),
                    TextSpan(
                      text: 'Điều khoản sử dụng',
                      style: TextStyle(
                        color: pro.brandLimeText,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                      ),
                      recognizer: _termsTap,
                    ),
                  ]
                : [
                    const TextSpan(text: 'By continuing, you agree to the '),
                    TextSpan(
                      text: 'Privacy Policy',
                      style: TextStyle(
                        color: pro.brandLimeText,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                      ),
                      recognizer: _privacyTap,
                    ),
                    const TextSpan(text: ' and '),
                    TextSpan(
                      text: 'Terms of Use',
                      style: TextStyle(
                        color: pro.brandLimeText,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                      ),
                      recognizer: _termsTap,
                    ),
                  ],
          ),
        ),
        const SizedBox(height: 14),
        _ProPrimaryButton(
          label: isVi ? 'Đồng ý và tiếp tục' : 'Agree and continue',
          onPressed: _acceptPolicyAndContinue,
        ),
      ],
    );

    return _ResponsiveOnboardingShell(
      isWide: isWide,
      visual: visual,
      content: content,
    );
  }

  // ---------------------------------------------------------------------------
  // Step 4: First Wallet & Currency (default VND ₫)
  // ---------------------------------------------------------------------------
  Widget _buildStepWallet(
    BuildContext context,
    ProTokens pro,
    bool isVi,
    bool isWide,
  ) {
    final visual = _ProOnboardingVisual(
      assetFileName: 'feature_multi_wallet.png',
      fallbackAsset: (a) => a.heroNetWorth,
      icon: Icons.wallet_rounded,
      tag: _selectedCurrency.toUpperCase(),
      maxSize: isWide ? 280 : 170,
    );

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isVi ? 'Tạo ví đầu tiên' : 'Set up your first wallet',
          style: TextStyle(
            fontSize: isWide ? 28 : 23,
            fontWeight: FontWeight.w800,
            color: pro.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isVi
              ? 'Mặc định dùng đơn vị VND (₫). Bạn có thể thêm ví ngân hàng và chứng khoán bất cứ lúc nào.'
              : 'Defaults to VND (₫). You can add bank and securities wallets anytime.',
          style: TextStyle(fontSize: 14, color: pro.textSecondary, height: 1.4),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: pro.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: pro.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _walletNameController,
                onChanged: (_) => _walletNameTouched = true,
                style: TextStyle(color: pro.textPrimary),
                decoration: InputDecoration(
                  labelText: isVi ? 'Tên ví' : 'Wallet name',
                  labelStyle: TextStyle(color: pro.textSecondary),
                  filled: true,
                  fillColor: pro.surfaceHigh,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _walletBalanceController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                style: TextStyle(color: pro.textPrimary),
                decoration: InputDecoration(
                  labelText: isVi
                      ? 'Số dư ban đầu (tùy chọn)'
                      : 'Initial balance (optional)',
                  hintText: '0',
                  labelStyle: TextStyle(color: pro.textSecondary),
                  hintStyle: TextStyle(color: pro.textTertiary),
                  filled: true,
                  fillColor: pro.surfaceHigh,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _openCurrencySheet,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: pro.surfaceHigh,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: pro.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.currency_exchange_rounded,
                          size: 18, color: pro.brandLimeText),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isVi ? 'Đơn vị tiền tệ' : 'Primary currency',
                          style: TextStyle(
                            fontSize: 13.5,
                            color: pro.textSecondary,
                          ),
                        ),
                      ),
                      Text(
                        _selectedCurrency == 'vnd'
                            ? 'VND (₫)'
                            : _selectedCurrency.toUpperCase(),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: pro.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right_rounded,
                          color: pro.textTertiary),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _ProPrimaryButton(
          label: isVi ? 'Tiếp tục' : 'Continue',
          onPressed: _saveFirstWalletAndContinue,
        ),
      ],
    );

    return _ResponsiveOnboardingShell(
      isWide: isWide,
      visual: visual,
      content: content,
    );
  }

  // ---------------------------------------------------------------------------
  // Step 5: Automation / AI / Voice ("Chỉ tải khi có Wi-Fi" default ON)
  // ---------------------------------------------------------------------------
  Widget _buildStepAutomation(
    BuildContext context,
    ProTokens pro,
    bool isVi,
    bool isWide,
  ) {
    final visual = _ProOnboardingVisual(
      assetFileName: 'feature_smart_capture.png',
      fallbackAsset: (a) => a.bentoCashflow,
      icon: Icons.wifi_rounded,
      tag: isVi ? 'Tự động hóa & Dữ liệu' : 'Automation & Data',
      maxSize: isWide ? 280 : 170,
    );

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isVi ? 'Tự động hóa, AI & Giọng nói' : 'Automation, AI & Voice',
          style: TextStyle(
            fontSize: isWide ? 28 : 23,
            fontWeight: FontWeight.w800,
            color: pro.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isVi
              ? 'Các quyền như Micro, Camera hay Đọc thông báo chỉ được hỏi khi bạn chủ động sử dụng tính năng tương ứng.'
              : 'Sensitive permissions (Mic, Camera, Notifications) are only requested when you use them.',
          style: TextStyle(fontSize: 14, color: pro.textSecondary, height: 1.45),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          decoration: BoxDecoration(
            color: pro.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: pro.borderSubtle),
          ),
          child: Row(
            children: [
              Icon(Icons.wifi_rounded, color: pro.brandLimeText, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isVi ? 'Chỉ tải khi có Wi-Fi' : 'Download on Wi-Fi only',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: pro.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isVi
                          ? 'Áp dụng cho model giọng nói offline (~28–38 MB) và gói quy tắc OTA.'
                          : 'Applies to offline voice models (~28–38 MB) and OTA rule packs.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: pro.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: _wifiOnlyDownloads,
                activeColor: pro.brandLimeText,
                onChanged: (value) async {
                  setState(() => _wifiOnlyDownloads = value);
                  await WifiOnlyDownloadPrefs.setEnabled(
                    value,
                    sharedPreferences,
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: pro.surfaceHigh,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: pro.borderSubtle),
          ),
          child: Text(
            isVi
                ? 'Bạn có thể cấu hình thêm API key AI, model giọng nói và bộ lọc thông báo trong Cài đặt → Tự động hóa.'
                : 'You can configure AI keys, voice models, and bank notification rules later in Settings → Automation.',
            style: TextStyle(fontSize: 12.5, color: pro.textSecondary),
          ),
        ),
        const SizedBox(height: 18),
        _ProPrimaryButton(
          label: isVi ? 'Tiếp tục' : 'Continue',
          onPressed: () => _goToStep(5),
        ),
      ],
    );

    return _ResponsiveOnboardingShell(
      isWide: isWide,
      visual: visual,
      content: content,
    );
  }

  // ---------------------------------------------------------------------------
  // Step 6: Summary ("Hoàn tất") — NO Google Drive button/login in onboarding
  // ---------------------------------------------------------------------------
  Widget _buildStepDone(
    BuildContext context,
    ProTokens pro,
    bool isVi,
    bool isWide,
  ) {
    final visual = _ProOnboardingVisual(
      assetFileName: 'feature_analytics.png',
      fallbackAsset: (a) => a.bentoTrend,
      icon: Icons.check_circle_outline_rounded,
      tag: '',
      maxSize: isWide ? 280 : 180,
    );

    final walletLabel = _savedWalletSummaryName.isNotEmpty
        ? _savedWalletSummaryName
        : (_walletNameController.text.trim().isNotEmpty
            ? _walletNameController.text.trim()
            : (isVi ? 'Tiền mặt' : 'Cash'));
    final currencyLabel = _selectedCurrency == 'vnd'
        ? 'VND (₫)'
        : _selectedCurrency.toUpperCase();

    final summaryRows = <({IconData icon, String title, String value})>[
      (
        icon: Icons.account_balance_wallet_outlined,
        title: isVi ? 'Ví đã tạo' : 'Wallet created',
        value: '$walletLabel • $currencyLabel',
      ),
      (
        icon: Icons.wifi_rounded,
        title: isVi ? 'Chỉ tải khi có Wi-Fi' : 'Wi-Fi only downloads',
        value: _wifiOnlyDownloads
            ? (isVi ? 'Đang bật' : 'On')
            : (isVi ? 'Đang tắt' : 'Off'),
      ),
      (
        icon: Icons.insights_outlined,
        title: isVi ? 'Cải thiện nhận diện ẩn danh' : 'Anonymous recognition signals',
        value: _autoRuleImprovementEnabled
            ? (isVi ? 'Đang bật' : 'On')
            : (isVi ? 'Đang tắt' : 'Off'),
      ),
      (
        icon: Icons.tune_rounded,
        title: isVi ? 'Còn thiếu (tùy chọn)' : 'Optional next steps',
        value: isVi
            ? 'Quyền đọc thông báo, model giọng nói, API AI'
            : 'Notification access, voice model, AI keys',
      ),
    ];

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isVi ? 'Hoàn tất' : 'All set',
          style: TextStyle(
            fontSize: isWide ? 28 : 24,
            fontWeight: FontWeight.w800,
            color: pro.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isVi
              ? 'Bạn có thể vào ghi chép ngay, mọi thứ đều đổi được sau.'
              : 'You are ready to start. Everything can be adjusted later.',
          style: TextStyle(
            fontSize: 14.5,
            height: 1.45,
            color: pro.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: pro.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: pro.borderSubtle),
          ),
          child: Column(
            children: [
              for (int i = 0; i < summaryRows.length; i++) ...[
                if (i > 0)
                  Divider(height: 18, color: pro.borderSubtle),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      summaryRows[i].icon,
                      size: 18,
                      color: pro.brandLimeText,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            summaryRows[i].title,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: pro.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            summaryRows[i].value,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: pro.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Plain text ONLY (no button, no link) pointing to exact Settings path.
        Text(
          isVi
              ? 'Muốn sao lưu? Vào Cài đặt → Dữ liệu & Đồng bộ để kết nối Google Drive.'
              : 'Want backups? Connect Google Drive in Settings → Data & Sync.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            height: 1.45,
            color: pro.textTertiary,
          ),
        ),
        const SizedBox(height: 18),
        _ProPrimaryButton(
          label: isVi ? 'Vào ứng dụng' : 'Enter EZWallet',
          onPressed: () => nextNavigation(),
        ),
      ],
    );

    return _ResponsiveOnboardingShell(
      isWide: isWide,
      visual: visual,
      content: content,
    );
  }
}

class _ResponsiveOnboardingShell extends StatelessWidget {
  const _ResponsiveOnboardingShell({
    required this.isWide,
    required this.visual,
    required this.content,
    this.compactPadding = false,
  });

  final bool isWide;
  final Widget visual;
  final Widget content;
  final bool compactPadding;

  @override
  Widget build(BuildContext context) {
    final pad = compactPadding
        ? const EdgeInsets.symmetric(horizontal: 4, vertical: 8)
        : const EdgeInsets.symmetric(horizontal: 22, vertical: 16);

    return Center(
      child: SingleChildScrollView(
        padding: pad,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 5, child: Center(child: visual)),
                    const SizedBox(width: 36),
                    Expanded(flex: 6, child: content),
                  ],
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    visual,
                    const SizedBox(height: 20),
                    content,
                  ],
                ),
        ),
      ),
    );
  }
}

/// Pro-styled visual container tailored strictly for Web3/OKX & Pocket Glass.
/// Loads `assets/onboarding/<file>` if provided; seamlessly falls back to the
/// bundled Pro 3D WebP renders (`ProAssets`) with glass/glow framing.
class _ProOnboardingVisual extends StatelessWidget {
  const _ProOnboardingVisual({
    required this.assetFileName,
    required this.fallbackAsset,
    required this.icon,
    required this.tag,
    required this.maxSize,
  });

  final String assetFileName;
  final String Function(ProAssets assets) fallbackAsset;
  final IconData icon;
  final String tag;
  final double maxSize;

  @override
  Widget build(BuildContext context) {
    final pro = context.pro;
    final assets = ProAssets.of(context);
    final accent = pro.isPocket ? const Color(0xFFC4ACFF) : pro.brandLimeText;

    return Container(
      width: maxSize,
      height: maxSize,
      decoration: BoxDecoration(
        gradient: pro.gradHero,
        borderRadius: BorderRadius.circular(pro.cardRadius),
        border: Border.all(
          color: pro.isPocket ? pro.glassBorder : pro.borderGlow,
          width: 1.2,
        ),
        boxShadow: [
          pro.shadowAmbient,
          pro.shadowKey,
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Soft ambient inner glow
          Container(
            width: maxSize * 0.72,
            height: maxSize * 0.72,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  accent.withOpacity(0.18),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          // Primary artwork (future AI asset drop-in -> bundled Pro 3D fallback)
          Padding(
            padding: const EdgeInsets.all(22),
            child: Image.asset(
              'assets/onboarding/$assetFileName',
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => Image.asset(
                fallbackAsset(assets),
                fit: BoxFit.contain,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => Icon(
                  icon,
                  size: maxSize * 0.34,
                  color: accent,
                ),
              ),
            ),
          ),
          if (tag.isNotEmpty)
            Positioned(
              top: 12,
              left: 12,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: pro.surface.withOpacity(0.82),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: pro.borderSubtle),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 13, color: accent),
                    const SizedBox(width: 5),
                    Text(
                      tag,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: pro.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProPrimaryButton extends StatelessWidget {
  const _ProPrimaryButton({
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final pro = context.pro;
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: pro.pillSelectedBg,
        foregroundColor: pro.pillSelectedFg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
        elevation: 0,
      ),
      onPressed: onPressed,
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _LanguageFlagSelector extends StatelessWidget {
  const _LanguageFlagSelector({
    required this.isVietnamese,
    required this.onSelect,
  });

  final bool isVietnamese;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _FlagTapButton(
          assetPath: 'assets/onboarding/flag_vn.png',
          semanticsLabel: 'Tiếng Việt',
          selected: isVietnamese,
          onTap: () => onSelect('vi'),
        ),
        _FlagTapButton(
          assetPath: 'assets/onboarding/flag_gb.png',
          semanticsLabel: 'English',
          selected: !isVietnamese,
          onTap: () => onSelect('en'),
        ),
      ],
    );
  }
}

class _FlagTapButton extends StatelessWidget {
  const _FlagTapButton({
    required this.assetPath,
    required this.semanticsLabel,
    required this.selected,
    required this.onTap,
  });

  final String assetPath;
  final String semanticsLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pro = context.pro;
    return Semantics(
      button: true,
      selected: selected,
      label: semanticsLabel,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: selected ? pro.brandLimeText : Colors.transparent,
                  width: 1.8,
                ),
                color: selected
                    ? pro.surface.withOpacity(0.9)
                    : Colors.transparent,
              ),
              child: Opacity(
                opacity: selected ? 1.0 : 0.55,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: Image.asset(
                    assetPath,
                    width: 28,
                    height: 19,
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StepProgressBar extends StatelessWidget {
  const _StepProgressBar({
    required this.currentStep,
    required this.totalSteps,
  });

  final int currentStep;
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    final pro = context.pro;
    return Row(
      children: List.generate(totalSteps, (index) {
        final active = index <= currentStep;
        return Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 260),
            height: 4,
            margin: const EdgeInsets.symmetric(horizontal: 2.5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              color: active ? pro.brandLimeText : pro.borderSubtle,
            ),
          ),
        );
      }),
    );
  }
}
