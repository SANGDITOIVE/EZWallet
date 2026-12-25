import 'dart:async';

import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/demoModeManager.dart';
import 'package:budget/database/demo_feature_tour.dart';
import 'package:budget/database/generatePreviewData.dart';
import 'package:budget/database/initializeDefaultDatabase.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/legalDocsPage.dart';
import 'package:budget/pages/onboarding/onboarding_motion_media.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/languageMap.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/v2_core/network/wifi_only_download_prefs.dart';
import 'package:budget/v2_core/widgets/distortion_wave.dart';
import 'package:budget/v2_data/parsers/auto_rule_consent_prefs.dart';
import 'package:budget/v2_data/parsers/native_queue_bridge.dart';
import 'package:budget/v2_features/widgets/widget_snapshot_service.dart';
import 'package:budget/widgets/currencyPicker.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openPopup.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class _FeatureSlideSpec {
  const _FeatureSlideSpec({
    required this.scene,
    required this.titleVi,
    required this.titleEn,
    required this.descVi,
    required this.descEn,
    this.noteVi,
    this.noteEn,
    this.showTitleCheckIcon = false,
  });

  final OnboardingMediaScene scene;
  final String titleVi;
  final String titleEn;
  final String descVi;
  final String descEn;
  final String? noteVi;
  final String? noteEn;
  final bool showTitleCheckIcon;
}

const List<_FeatureSlideSpec> _kFeatureSlides = [
  _FeatureSlideSpec(
    scene: OnboardingMediaScene.voice,
    titleVi: 'Giữ và nói để nhập liệu',
    titleEn: 'Hold and speak to log',
    descVi: 'Ăn phở Thìn hết 65 nghìn tiền mặt',
    descEn: 'e.g. "Pho Thin 65k cash"',
    noteVi: 'Cần tải gói dữ liệu (~28–38 MB)',
    noteEn: 'Requires data pack (~28–38 MB)',
  ),
  _FeatureSlideSpec(
    scene: OnboardingMediaScene.notifications,
    titleVi: 'Ngân hàng báo. Đã ghi nhận',
    titleEn: 'Bank pings. Logged',
    descVi: 'Thông báo chuyển khoản chờ bạn duyệt.',
    descEn: 'Transfer alerts wait for your approval.',
    showTitleCheckIcon: true,
  ),
  _FeatureSlideSpec(
    scene: OnboardingMediaScene.receipt,
    titleVi: 'Chụp là xong.',
    titleEn: 'Snap it.',
    descVi: 'Chụp hóa đơn, tự điền số tiền.',
    descEn: 'Snap a receipt, amount fills itself.',
    noteVi: 'Quét bằng AI bằng khóa API riêng.',
    noteEn: 'AI scan uses your own API key.',
  ),
  _FeatureSlideSpec(
    scene: OnboardingMediaScene.multiWallet,
    titleVi: 'Mỗi khoản một ví.',
    titleEn: 'A wallet for everything.',
    descVi: 'Xem riêng từng ví, hoặc cả tổng quan.',
    descEn: 'View each wallet, or the full picture.',
  ),
  _FeatureSlideSpec(
    scene: OnboardingMediaScene.stocks,
    titleVi: 'Cổ phiếu cũng có ví.',
    titleEn: 'Stocks get a wallet too.',
    descVi: 'Danh mục nằm ngay bên chi tiêu.',
    descEn: 'Your portfolio sits beside daily spending.',
  ),
  _FeatureSlideSpec(
    scene: OnboardingMediaScene.plugins,
    titleVi: 'Tiện lợi - Cá nhân hóa',
    titleEn: 'Handy — Personalized',
    descVi: 'Thêm tiện ích khi bạn cần.',
    descEn: 'Add extras when you need them.',
  ),
];

class OnBoardingPage extends StatelessWidget {
  const OnBoardingPage({
    super.key,
    this.popNavigationWhenDone = false,
    this.showPreviewDemoButton = true,
    this.initialStep = 0,
    this.initialFeatureIndex = 0,
    this.enableVideo = true,
    this.followDeviceBrightness = true,
    this.showPhoneSetupOverride,
  });

  final bool popNavigationWhenDone;
  final bool showPreviewDemoButton;
  final int initialStep;
  final int initialFeatureIndex;
  final bool enableVideo;
  final bool followDeviceBrightness;
  final bool? showPhoneSetupOverride;

  @override
  Widget build(BuildContext context) {
    final ThemeData baseTheme = Theme.of(context);
    final ProTokens resolvedTokens;
    final ThemeData effectiveTheme;
    if (followDeviceBrightness) {
      final bool deviceDark =
          MediaQuery.platformBrightnessOf(context) == Brightness.dark;
      resolvedTokens =
          deviceDark ? ProTokens.okxDark : ProTokens.pocketLight;
      effectiveTheme = baseTheme.copyWith(
        brightness: resolvedTokens.brightness,
        extensions: <ThemeExtension<dynamic>>[resolvedTokens],
      );
    } else {
      resolvedTokens = context.pro;
      effectiveTheme = baseTheme;
    }

    final overlayStyle = resolvedTokens.isDark
        ? SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
          )
        : SystemUiOverlayStyle.dark.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: Colors.transparent,
          );

    return Theme(
      data: effectiveTheme,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle,
        child: Scaffold(
          backgroundColor: resolvedTokens.bgBase,
          extendBody: true,
          extendBodyBehindAppBar: true,
          resizeToAvoidBottomInset: true,
          body: OnBoardingPageBody(
            popNavigationWhenDone: popNavigationWhenDone,
            showPreviewDemoButton: showPreviewDemoButton,
            initialStep: initialStep,
            initialFeatureIndex: initialFeatureIndex,
            enableVideo: enableVideo,
            showPhoneSetupOverride: showPhoneSetupOverride,
          ),
        ),
      ),
    );
  }
}

class OnBoardingPageBody extends StatefulWidget {
  const OnBoardingPageBody({
    super.key,
    this.popNavigationWhenDone = false,
    this.showPreviewDemoButton = true,
    this.initialStep = 0,
    this.initialFeatureIndex = 0,
    this.enableVideo = true,
    this.showPhoneSetupOverride,
  });

  final bool popNavigationWhenDone;
  final bool showPreviewDemoButton;
  final int initialStep;
  final int initialFeatureIndex;
  final bool enableVideo;
  final bool? showPhoneSetupOverride;

  @override
  State<OnBoardingPageBody> createState() => OnBoardingPageBodyState();
}

class OnBoardingPageBodyState extends State<OnBoardingPageBody>
    with WidgetsBindingObserver {
  /// External DemoModeManager step contract:
  /// 0 = Welcome, 1 = Features (6 slides), 2 = Policy,
  /// 3 = Permissions & downloads, 4 = Create first wallet,
  /// 5 = Phone setup (Android only), 6 = Done.
  static const int totalSteps = 7;

  bool get _showPhoneSetupStep =>
      widget.showPhoneSetupOverride ??
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  int get _totalStorySegments => _showPhoneSetupStep ? 12 : 11;

  late int _currentStep = widget.initialStep.clamp(0, totalSteps - 1);
  late int _featureIndex =
      widget.initialFeatureIndex.clamp(0, _kFeatureSlides.length - 1);

  /// Unified story controller for full-bleed Welcome (0) + Feature slides (1..6).
  late final PageController _storyController = PageController(
    initialPage: _currentStep == 0 ? 0 : (_featureIndex + 1),
  );
  Timer? _mediaSettleTimer;

  late final OnboardingVideoPool _videoPool = OnboardingVideoPool(
    maxLiveControllers: 2,
    enableVideo: widget.enableVideo,
  );
  bool _powerSaveMode = false;
  bool _lastIsLight = false;
  bool _hasSyncedMediaOnce = false;

  // Step 2: Policy & Anonymous Stats (default ON)
  bool _autoRuleImprovementEnabled =
      AutoRuleConsentPrefs.isEnabled(sharedPreferences);

  // Step 3: Permissions & Downloads (default Wi-Fi-only ON)
  bool _wifiOnlyDownloads = WifiOnlyDownloadPrefs.isEnabled(sharedPreferences);

  // Step 4: First Wallet & Currency (default VND ₫)
  late final TextEditingController _walletNameController =
      TextEditingController(text: 'Tiền mặt');
  bool _walletNameTouched = false;
  final TextEditingController _walletBalanceController =
      TextEditingController();
  String _selectedCurrency = 'vnd';
  String _savedWalletSummaryName = '';

  // Step 5: Phone setup (Android only)
  AndroidPermissionStatuses _androidPermStatuses =
      const AndroidPermissionStatuses();
  bool _autoStartOpened = false;
  bool _isEnteringDemo = false;

  late final TapGestureRecognizer _privacyTap = TapGestureRecognizer()
    ..onTap = () => openLegalDocPage(context, LegalDocType.privacyPolicy);
  late final TapGestureRecognizer _termsTap = TapGestureRecognizer()
    ..onTap = () => openLegalDocPage(context, LegalDocType.termsOfUse);

  final FocusNode _focusNode = FocusNode();
  late FocusAttachment _focusAttachment;

  int get _storySegmentIndex {
    if (_currentStep == 0) return 0;
    if (_currentStep == 1) return 1 + _featureIndex;
    if (_currentStep == 6 && !_showPhoneSetupStep) return 10;
    return 5 + _currentStep; // 2->7, 3->8, 4->9, 5->10, 6->11
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _focusAttachment = _focusNode.attach(context, onKeyEvent: (node, event) {
      if (event is KeyDownEvent) {
        if (event.logicalKey == LogicalKeyboardKey.escape) {
          if (widget.popNavigationWhenDone) popRoute(context);
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowRight &&
            _currentStep < totalSteps - 1 &&
            _currentStep != 2) {
          _advancePrimary();
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
          if (_currentStep > 0 || _featureIndex > 0) {
            _goBack();
            return KeyEventResult.handled;
          }
        }
      }
      return KeyEventResult.ignored;
    });

    unawaited(_refreshPowerSaveMode());
    if (_showPhoneSetupStep) {
      unawaited(_refreshAndroidPermStatuses());
    }
    Future.delayed(Duration.zero, () async {
      if (!DemoModeManager.isActive) {
        await initializeDefaultDatabase();
      }
    });
  }

  Future<void> _refreshAndroidPermStatuses() async {
    if (!_showPhoneSetupStep) return;
    final statuses = await NativeQueueBridge.fetchAndroidPermissionStatuses();
    if (!mounted) return;
    setState(() => _androidPermStatuses = statuses);
  }

  void _scheduleMediaSync({
    Duration delay = const Duration(milliseconds: 220),
  }) {
    _mediaSettleTimer?.cancel();
    _mediaSettleTimer = Timer(delay, () {
      if (!mounted) return;
      _syncActiveMedia();
    });
  }

  String _activeVideoAssetPathFor({
    required int step,
    required int featureIndex,
  }) {
    final isLight = _lastIsLight;
    if (step == 0) {
      return OnboardingMediaScene.welcome.videoAssetPath(isLight: isLight);
    }
    if (step == 1) {
      return _kFeatureSlides[featureIndex].scene
          .videoAssetPath(isLight: isLight);
    }
    return OnboardingMediaScene.formHeader.videoAssetPath(isLight: isLight);
  }

  Future<void> _refreshPowerSaveMode() async {
    final enabled = await PowerSaveModeDetector.isPowerSaveMode();
    if (!mounted) return;
    if (enabled != _powerSaveMode) {
      _powerSaveMode = enabled;
      _syncMotionPolicy(context);
      _syncActiveMedia();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _videoPool.setLifecyclePaused(false);
      unawaited(_refreshPowerSaveMode());
      if (_showPhoneSetupStep) {
        unawaited(_refreshAndroidPermStatuses());
      }
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _videoPool.setLifecyclePaused(true);
    }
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
    final isLight = Theme.of(context).brightness == Brightness.light;
    final themeChanged = _hasSyncedMediaOnce && isLight != _lastIsLight;
    _lastIsLight = isLight;
    _syncMotionPolicy(context);
    if (!_hasSyncedMediaOnce || themeChanged) {
      _hasSyncedMediaOnce = true;
      _syncActiveMedia();
    }
  }

  void _syncMotionPolicy(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    _videoPool.setMotionDisabled(reduceMotion || _powerSaveMode);
  }

  void _syncActiveMedia() {
    final isLight = _lastIsLight;
    if (_currentStep == 0) {
      _videoPool.focus(
        activeAsset: OnboardingMediaScene.welcome.videoAssetPath(isLight: isLight),
        preloadAsset: _kFeatureSlides.first.scene.videoAssetPath(isLight: isLight),
      );
      return;
    }
    if (_currentStep == 1) {
      final currentScene = _kFeatureSlides[_featureIndex].scene;
      final nextScene = _featureIndex + 1 < _kFeatureSlides.length
          ? _kFeatureSlides[_featureIndex + 1].scene
          : OnboardingMediaScene.formHeader;
      _videoPool.focus(
        activeAsset: currentScene.videoAssetPath(isLight: isLight),
        preloadAsset: nextScene.videoAssetPath(isLight: isLight),
      );
      return;
    }
    _videoPool.focus(
      activeAsset: OnboardingMediaScene.formHeader.videoAssetPath(isLight: isLight),
    );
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
    // Intentionally do NOT call _syncActiveMedia() here so playing video keeps
    // running smoothly without reloading when switching languages.
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _mediaSettleTimer?.cancel();
    _storyController.dispose();
    _videoPool.dispose();
    _walletNameController.dispose();
    _walletBalanceController.dispose();
    _privacyTap.dispose();
    _termsTap.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _goToStep(int step, {int? featureIndex}) {
    final target = step.clamp(0, totalSteps - 1);
    final nextFeature = featureIndex != null
        ? featureIndex.clamp(0, _kFeatureSlides.length - 1)
        : _featureIndex;
    final wasStory = _currentStep <= 1;
    final isStory = target <= 1;

    setState(() {
      _currentStep = target;
      _featureIndex = nextFeature;
    });

    if (isStory) {
      final storyPage = target == 0 ? 0 : (nextFeature + 1);
      if (wasStory && _storyController.hasClients) {
        _videoPool.activateDuringSwipe(
          _activeVideoAssetPathFor(step: target, featureIndex: nextFeature),
        );
        _storyController.animateToPage(
          storyPage,
          duration: const Duration(milliseconds: 340),
          curve: Curves.easeOutCubic,
        );
        _scheduleMediaSync(delay: const Duration(milliseconds: 360));
        return;
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _storyController.hasClients) {
            _storyController.jumpToPage(storyPage);
          }
        });
      }
    }

    _mediaSettleTimer?.cancel();
    _syncActiveMedia();
  }

  void _advancePrimary() {
    if (_currentStep == 0) {
      _goToStep(1, featureIndex: 0);
    } else if (_currentStep == 1) {
      if (_featureIndex < _kFeatureSlides.length - 1) {
        _goToStep(1, featureIndex: _featureIndex + 1);
      } else {
        _goToStep(2);
      }
    } else if (_currentStep == 2) {
      unawaited(_acceptPolicyAndContinue());
    } else if (_currentStep == 3) {
      _goToStep(4);
    } else if (_currentStep == 4) {
      unawaited(_saveFirstWalletAndContinue());
    } else if (_currentStep == 5) {
      _goToStep(6);
    }
  }

  void _goBack() {
    if (_currentStep == 1) {
      if (_featureIndex > 0) {
        _goToStep(1, featureIndex: _featureIndex - 1);
      } else {
        _goToStep(0);
      }
    } else if (_currentStep == 2) {
      _goToStep(1, featureIndex: _kFeatureSlides.length - 1);
    } else if (_currentStep == 6 && !_showPhoneSetupStep) {
      _goToStep(4);
    } else if (_currentStep > 2) {
      _goToStep(_currentStep - 1);
    }
  }

  Future<void> _acceptPolicyAndContinue() async {
    await PolicyConsentPrefs.recordAcceptance(sharedPreferences);
    if (!mounted) return;
    _goToStep(3);
  }

  Future<void> _skipWalletAndContinue() async {
    final isVi = isVietnameseLocale(context);
    final defaultName = isVi ? 'Tiền mặt' : 'Cash';
    _savedWalletSummaryName = defaultName;
    if (!DemoModeManager.isActive) {
      try {
        await initializeDefaultDatabase();
        final existing = await database.getAllWallets();
        if (existing.isEmpty) {
          await database.createOrUpdateWallet(
            TransactionWallet(
              walletPk: '0',
              name: defaultName,
              dateCreated: DateTime.now(),
              order: 0,
              currency: 'vnd',
              decimals: 0,
              dateTimeModified: DateTime.now(),
              homePageWidgetDisplay: defaultWalletHomePageWidgetDisplay,
            ),
          );
        }
      } catch (e) {
        debugPrint('Onboarding default wallet note: $e');
      }
    }
    if (!mounted) return;
    _goToStep(_showPhoneSetupStep ? 5 : 6);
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

        final rawBal =
            _walletBalanceController.text.replaceAll(RegExp(r'[^0-9.]'), '');
        final parsedBal = double.tryParse(rawBal);
        if (parsedBal != null && parsedBal > 0) {
          final txId =
              'onboarding-init-balance-${DateTime.now().millisecondsSinceEpoch}';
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
    _goToStep(_showPhoneSetupStep ? 5 : 6);
  }

  Future<void> nextNavigation({
    bool generatePreview = false,
    int? returnStep,
    int? returnFeatureIndex,
    DemoFeatureTour? initialTour,
  }) async {
    if (generatePreview) {
      if (_isEnteringDemo) return;
      _isEnteringDemo = true;
      final isVi = isVietnameseLocale(context);
      _videoPool.pauseAll();
      openLoadingPopup(context);
      bool entered = false;
      try {
        await DemoModeManager.enterDemoMode(
          returnStep: returnStep ?? _currentStep,
          returnFeatureIndex: returnFeatureIndex ?? _featureIndex,
          initialTour: initialTour,
          isVietnamese: isVi,
          prefs: sharedPreferences,
        );
        entered = true;
      } catch (e) {
        debugPrint('Enter demo mode error: $e');
      } finally {
        _isEnteringDemo = false;
        if (mounted) {
          popRoute(context);
        } else if (!entered) {
          popRoute(navigatorKey.currentContext);
        }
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
                title: isVi ? 'Chọn tiền tệ' : 'Choose currency',
                subtitle: isVi
                    ? 'Bạn có thể đổi lại sau trong Cài đặt.'
                    : 'You can change this later in Settings.',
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
    final bool isLight = Theme.of(context).brightness == Brightness.light;
    final media = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final bool isLandscapeTablet =
        media.width >= 760 && media.width > media.height * 1.05;
    final bool isPortraitTablet = media.width >= 600 && !isLandscapeTablet;
    final bool isWide = isLandscapeTablet || isPortraitTablet;

    return ColoredBox(
      color: pro.bgBase,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Main body: full-bleed swipeable story (Welcome + 6 Features) or Form steps
          if (_currentStep <= 1)
            _buildFullBleedStory(
              context,
              pro,
              isVi,
              isLight,
              isWide,
              isLandscapeTablet,
              isPortraitTablet,
              padding,
            )
          else
            _buildFormStepScaffold(
              context,
              pro,
              isVi,
              isLight,
              isWide,
              isLandscapeTablet,
              isPortraitTablet,
              padding,
            ),

          // Single top story progress bar + optional back/close + Welcome-only flag picker
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              ignoring: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(height: padding.top + 8),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isLandscapeTablet ? 24 : 14,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: isLandscapeTablet ? 1080 : 720,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Semantics(
                              label: isVi
                                  ? 'Bước ${_storySegmentIndex + 1} trên $_totalStorySegments'
                                  : 'Step ${_storySegmentIndex + 1} of $_totalStorySegments',
                              child: _StoryProgressBar(
                                currentIndex: _storySegmentIndex,
                                totalSegments: _totalStorySegments,
                                isLightOverlay: _currentStep <= 1,
                              ),
                            ),
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 48,
                              child: Row(
                                children: [
                                  if (_currentStep > 0)
                                    Semantics(
                                      button: true,
                                      label: isVi ? 'Quay lại' : 'Back',
                                      child: IconButton(
                                        tooltip: isVi ? 'Quay lại' : 'Back',
                                        onPressed: _goBack,
                                        icon: Icon(
                                          Icons.arrow_back_rounded,
                                          color: pro.textPrimary,
                                        ),
                                      ),
                                    )
                                  else if (widget.popNavigationWhenDone)
                                    Semantics(
                                      button: true,
                                      label: isVi ? 'Đóng' : 'Close',
                                      child: IconButton(
                                        tooltip: isVi ? 'Đóng' : 'Close',
                                        onPressed: () => popRoute(context),
                                        icon: Icon(
                                          Icons.close_rounded,
                                          color: pro.textPrimary,
                                        ),
                                      ),
                                    )
                                  else
                                    const SizedBox(width: 8),
                                  const Spacer(),
                                  if (_currentStep == 0)
                                    _LanguageFlagSelector(
                                      isVietnamese: isVi,
                                      onSelect: _switchLocale,
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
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

  // ---------------------------------------------------------------------------
  // Full-bleed Story Deck (V0 Welcome + V1..V6 Features)
  // ---------------------------------------------------------------------------
  Widget _buildFullBleedStory(
    BuildContext context,
    ProTokens pro,
    bool isVi,
    bool isLight,
    bool isWide,
    bool isLandscapeTablet,
    bool isPortraitTablet,
    EdgeInsets padding,
  ) {
    final totalStoryPages = 1 + _kFeatureSlides.length;

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollStartNotification) {
          _mediaSettleTimer?.cancel();
        } else if (notification is ScrollEndNotification) {
          _mediaSettleTimer?.cancel();
          _syncActiveMedia();
        }
        return false;
      },
      child: PageView.builder(
        controller: _storyController,
        allowImplicitScrolling: true,
        itemCount: totalStoryPages,
        onPageChanged: (index) {
          final nextStep = index == 0 ? 0 : 1;
          final nextFeature = index == 0 ? _featureIndex : (index - 1);
          setState(() {
            _currentStep = nextStep;
            if (index > 0) _featureIndex = nextFeature;
          });
          // Switch playback immediately if already preloaded; defer heavy
          // ExoPlayer dispose/initialize until scroll settles.
          _videoPool.activateDuringSwipe(
            _activeVideoAssetPathFor(
              step: nextStep,
              featureIndex: nextFeature,
            ),
          );
          _scheduleMediaSync();
        },
        itemBuilder: (context, index) {
          if (index == 0) {
            return _FullBleedStorySlide(
              scene: OnboardingMediaScene.welcome,
              pool: _videoPool,
              isLight: isLight,
              isWide: isWide,
              isLandscapeTablet: isLandscapeTablet,
              isPortraitTablet: isPortraitTablet,
              topInset: padding.top,
              bottomInset: padding.bottom,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                child: Column(
                  key: ValueKey<String>(isVi ? 'v0_vi' : 'v0_en'),
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isVi ? 'Tiền bạc, gọn một chỗ.' : 'Your money, in one place.',
                      textAlign:
                          isLandscapeTablet ? TextAlign.start : TextAlign.center,
                      style: TextStyle(
                        fontSize: isWide ? 36 : 30,
                        fontWeight: FontWeight.w800,
                        height: 1.12,
                        letterSpacing: -0.5,
                        color: pro.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      isVi
                          ? 'Ghi nhanh, quản lý dễ dàng'
                          : 'Log fast, manage with ease.',
                      textAlign:
                          isLandscapeTablet ? TextAlign.start : TextAlign.center,
                      style: TextStyle(
                        fontSize: isWide ? 17 : 15.5,
                        height: 1.45,
                        color: pro.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 26),
                    _ProPrimaryButton(
                      label: isVi ? 'Bắt đầu' : 'Get started',
                      semanticsLabel: isVi
                          ? 'Bắt đầu thiết lập EZWallet'
                          : 'Start setting up EZWallet',
                      onPressed: () => _goToStep(1, featureIndex: 0),
                    ),
                    if (widget.showPreviewDemoButton) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: isLandscapeTablet
                            ? Alignment.centerLeft
                            : Alignment.center,
                        child: Semantics(
                          button: true,
                          label: isVi
                              ? 'Mở chế độ xem thử demo'
                              : 'Open preview demo mode',
                          child: PreviewDemoButton(
                            nextNavigation: nextNavigation,
                            returnStep: 0,
                            label: isVi ? 'Trải nghiệm' : 'Try the demo',
                            asTextLink: true,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }

          final slide = _kFeatureSlides[index - 1];
          final note = isVi ? slide.noteVi : slide.noteEn;
          final titleText = isVi ? slide.titleVi : slide.titleEn;
          final secondaryLinkColor =
              pro.isDark ? pro.brandLimeText : pro.textPrimary;
          final titleStyle = TextStyle(
            fontSize: isWide ? 32 : 27,
            fontWeight: FontWeight.w800,
            height: 1.15,
            letterSpacing: -0.4,
            color: pro.textPrimary,
          );
          return _FullBleedStorySlide(
            scene: slide.scene,
            pool: _videoPool,
            isLight: isLight,
            isWide: isWide,
            isLandscapeTablet: isLandscapeTablet,
            isPortraitTablet: isPortraitTablet,
            topInset: padding.top,
            bottomInset: padding.bottom,
            footerNote: note,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (slide.showTitleCheckIcon)
                  Text.rich(
                    TextSpan(
                      style: titleStyle,
                      children: [
                        TextSpan(text: titleText),
                        const TextSpan(text: ' '),
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Icon(
                            Icons.check_circle_rounded,
                            size: isWide ? 28 : 24,
                            color: pro.isDark ? pro.brandLime : pro.income,
                          ),
                        ),
                      ],
                    ),
                    textAlign:
                        isLandscapeTablet ? TextAlign.start : TextAlign.center,
                  )
                else
                  Text(
                    titleText,
                    textAlign:
                        isLandscapeTablet ? TextAlign.start : TextAlign.center,
                    style: titleStyle,
                  ),
                const SizedBox(height: 10),
                Text(
                  isVi ? slide.descVi : slide.descEn,
                  textAlign:
                      isLandscapeTablet ? TextAlign.start : TextAlign.center,
                  style: TextStyle(
                    fontSize: isWide ? 16.5 : 15,
                    height: 1.45,
                    color: pro.textSecondary,
                  ),
                ),
                const SizedBox(height: 22),
                _ProPrimaryButton(
                  label: isVi ? 'Tiếp tục' : 'Continue',
                  onPressed: _advancePrimary,
                ),
                if (widget.showPreviewDemoButton) ...[
                  const SizedBox(height: 6),
                  Align(
                    alignment: isLandscapeTablet
                        ? Alignment.centerLeft
                        : Alignment.center,
                    child: TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: secondaryLinkColor,
                        minimumSize: const Size(48, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      onPressed: () => nextNavigation(
                        generatePreview: true,
                        returnStep: 1,
                        returnFeatureIndex: index - 1,
                        initialTour: DemoFeatureTour.fromIndex(index - 1),
                      ),
                      child: Semantics(
                        button: true,
                        label: isVi
                            ? 'Thử ngay tính năng ${slide.titleVi.replaceAll('.', '')}'
                            : 'Try ${slide.titleEn.replaceAll('.', '')} now',
                        excludeSemantics: true,
                        child: Text(
                          isVi ? 'Thử ngay' : 'Try now',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: secondaryLinkColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Form Steps Shell (32–36% bleeding top motion header fading into bgBase)
  // ---------------------------------------------------------------------------
  Widget _buildFormStepScaffold(
    BuildContext context,
    ProTokens pro,
    bool isVi,
    bool isLight,
    bool isWide,
    bool isLandscapeTablet,
    bool isPortraitTablet,
    EdgeInsets padding,
  ) {
    final screenH = MediaQuery.sizeOf(context).height;
    final headerHeight = isPortraitTablet
        ? (screenH * 0.28).clamp(200.0, 320.0)
        : (screenH * 0.30).clamp(170.0, 290.0);

    Widget body;
    switch (_currentStep) {
      case 2:
        body = _buildPolicyContent(pro, isVi);
        break;
      case 3:
        body = _buildPermissionsContent(pro, isVi);
        break;
      case 4:
        body = _buildWalletContent(pro, isVi);
        break;
      case 5:
        body = _showPhoneSetupStep
            ? _buildPhoneSetupContent(pro, isVi)
            : _buildDoneContent(pro, isVi);
        break;
      default:
        body = _buildDoneContent(pro, isVi);
        break;
    }

    if (isLandscapeTablet) {
      return Stack(
        key: const Key('onboarding_tablet_split_form'),
        fit: StackFit.expand,
        children: [
          Row(
            children: [
              Expanded(
                flex: 42,
                child: OnboardingFormSideMedia(
                  scene: OnboardingMediaScene.formHeader,
                  pool: _videoPool,
                  isLight: isLight,
                ),
              ),
              Expanded(
                flex: 58,
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    28,
                    padding.top + 76,
                    36,
                    padding.bottom + 28,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: body,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: OnboardingTopScrim(),
          ),
        ],
      );
    }

    return SingleChildScrollView(
      padding: EdgeInsets.only(bottom: padding.bottom + 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OnboardingFormHeaderMedia(
            scene: OnboardingMediaScene.formHeader,
            pool: _videoPool,
            isLight: isLight,
            height: headerHeight,
          ),
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isPortraitTablet ? 560 : 520,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: body,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPolicyContent(ProTokens pro, bool isVi) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isVi ? 'Dữ liệu của bạn' : 'Your data',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: pro.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          isVi
              ? 'Sổ chi tiêu lưu trên máy bạn. Chỉ khi bạn bật đồng bộ hoặc dùng AI, dữ liệu tương ứng mới được gửi đi.'
              : 'Your ledger stays on your device. Corresponding data is sent only when you enable sync or AI.',
          style: TextStyle(
            fontSize: 14,
            height: 1.48,
            color: pro.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          decoration: BoxDecoration(
            color: pro.surface,
            borderRadius: BorderRadius.circular(pro.cardRadius > 20 ? 20 : 16),
            border: Border.all(color: pro.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isVi ? 'Gửi thống kê ẩn danh' : 'Share anonymous stats',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: pro.textPrimary,
                      ),
                    ),
                  ),
                  Semantics(
                    toggled: _autoRuleImprovementEnabled,
                    label: isVi
                        ? 'Gửi thống kê ẩn danh, hiện ${_autoRuleImprovementEnabled ? 'đang bật' : 'đang tắt'}'
                        : 'Share anonymous stats, currently ${_autoRuleImprovementEnabled ? 'on' : 'off'}',
                    child: Switch.adaptive(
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
                  ),
                ],
              ),
              Text(
                isVi
                    ? 'Có thể tùy chỉnh lại bất cứ khi nào trong Cài đặt'
                    : 'Can be changed anytime in Settings',
                style: TextStyle(
                  fontSize: 12.5,
                  color: pro.brandLimeText,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isVi
                    ? 'Thống kê ẩn danh bỏ số tiền, tài khoản và nội dung.'
                    : 'Anonymous stats strip amounts, account numbers, and transfer notes.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: pro.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => showAutoRulePrivacyDetailsDialog(
                    context,
                    isVietnamese: isVi,
                  ),
                  child: Text(
                    isVi ? 'Chi tiết dữ liệu' : 'Data details',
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
        const SizedBox(height: 18),
        Container(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Text.rich(
            TextSpan(
              style: TextStyle(
                fontSize: 13,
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
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                        ),
                        recognizer: _privacyTap,
                      ),
                      const TextSpan(text: ' và '),
                      TextSpan(
                        text: 'Điều khoản sử dụng',
                        style: TextStyle(
                          color: pro.brandLimeText,
                          fontWeight: FontWeight.w600,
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
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                        ),
                        recognizer: _privacyTap,
                      ),
                      const TextSpan(text: ' and '),
                      TextSpan(
                        text: 'Terms of Use',
                        style: TextStyle(
                          color: pro.brandLimeText,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                        ),
                        recognizer: _termsTap,
                      ),
                    ],
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 14),
        _ProPrimaryButton(
          label: isVi ? 'Đồng ý và tiếp tục' : 'Agree and continue',
          semanticsLabel: isVi
              ? 'Đồng ý chính sách và tiếp tục'
              : 'Agree to policies and continue',
          onPressed: _acceptPolicyAndContinue,
        ),
      ],
    );
  }

  Widget _buildWalletContent(ProTokens pro, bool isVi) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isVi ? 'Tạo ví đầu tiên' : 'Create first wallet',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: pro.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isVi
              ? 'Mặc định tiền VND, đổi được bất cứ lúc nào.'
              : 'Defaults to VND, changeable anytime.',
          style: TextStyle(fontSize: 14, color: pro.textSecondary),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: pro.surface,
            borderRadius: BorderRadius.circular(pro.cardRadius > 20 ? 20 : 16),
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
                      : 'Starting balance (optional)',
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
                      Expanded(
                        child: Text(
                          isVi ? 'Đơn vị tiền tệ' : 'Currency',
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
                      Icon(
                        Icons.chevron_right_rounded,
                        color: pro.textTertiary,
                      ),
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
        const SizedBox(height: 6),
        Center(
          child: TextButton(
            style: TextButton.styleFrom(
              foregroundColor: pro.isDark ? pro.brandLimeText : pro.textPrimary,
              minimumSize: const Size(48, 44),
              padding: const EdgeInsets.symmetric(horizontal: 20),
            ),
            onPressed: _skipWalletAndContinue,
            child: Text(
              isVi ? 'Bỏ qua' : 'Skip',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: pro.isDark ? pro.brandLimeText : pro.textPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _confirmAndOpenNotificationListener(bool isVi) async {
    final bool? proceed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) {
        final dPro = dlgCtx.pro;
        return AlertDialog(
          backgroundColor: dPro.bgElevated,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(
            isVi ? 'Quyền đọc thông báo' : 'Notification access',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: dPro.textPrimary,
            ),
          ),
          content: Text(
            isVi
                ? 'EZWallet chỉ đọc thông báo biến động số dư ngay trên máy để đưa vào hàng chờ duyệt. Mã OTP và tin nhắn cá nhân luôn được bỏ qua.'
                : 'EZWallet only reads bank balance alerts on your device to queue them for review. OTP codes and personal messages are always ignored.',
            style: TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: dPro.textSecondary,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(false),
              child: Text(isVi ? 'Hủy' : 'Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: dPro.pillSelectedBg,
                foregroundColor: dPro.pillSelectedFg,
              ),
              onPressed: () => Navigator.of(dlgCtx).pop(true),
              child: Text(isVi ? 'Mở cài đặt' : 'Open settings'),
            ),
          ],
        );
      },
    );
    if (proceed == true) {
      await NativeQueueBridge.openNotificationListenerSettingsStatic();
    }
  }

  Widget _buildPhoneSetupContent(ProTokens pro, bool isVi) {
    final statuses = _androidPermStatuses;
    final cards = <({
      IconData icon,
      String title,
      String desc,
      bool enabled,
      String statusLabel,
      VoidCallback onOpen,
    })>[
      (
        icon: Icons.notifications_active_outlined,
        title: isVi ? 'Cho phép thông báo' : 'Allow notifications',
        desc: isVi
            ? 'Để nhắc giao dịch định kỳ và giao dịch chờ duyệt.'
            : 'To remind recurring items and pending reviews.',
        enabled: statuses.postNotificationsEnabled,
        statusLabel: statuses.postNotificationsEnabled
            ? (isVi ? 'Đã bật' : 'On')
            : (isVi ? 'Chưa bật' : 'Off'),
        onOpen: () => NativeQueueBridge.openAppDetailsSettingsStatic(),
      ),
      (
        icon: Icons.mark_chat_read_outlined,
        title: isVi ? 'Quyền đọc thông báo' : 'Notification access',
        desc: isVi
            ? 'Để bắt thông báo chuyển khoản vào hàng chờ duyệt.'
            : 'To catch transfer alerts into your review queue.',
        enabled: statuses.notificationListenerEnabled,
        statusLabel: statuses.notificationListenerEnabled
            ? (isVi ? 'Đã bật' : 'On')
            : (isVi ? 'Chưa bật' : 'Off'),
        onOpen: () => _confirmAndOpenNotificationListener(isVi),
      ),
      (
        icon: Icons.battery_saver_rounded,
        title: isVi ? 'Không giới hạn tiết kiệm pin' : 'Unrestricted battery',
        desc: isVi
            ? 'Để không bỏ lỡ thông báo ngân hàng khi màn hình tắt.'
            : 'To avoid missing bank alerts when the screen is off.',
        enabled: statuses.ignoringBatteryOptimizations,
        statusLabel: statuses.ignoringBatteryOptimizations
            ? (isVi ? 'Đã bật' : 'On')
            : (isVi ? 'Chưa bật' : 'Off'),
        onOpen: () => NativeQueueBridge.openBatteryOptimizationSettingsStatic(),
      ),
      if (statuses.hasOemAutoStart)
        (
          icon: Icons.restart_alt_rounded,
          title: isVi ? 'Tự khởi động' : 'Auto-start',
          desc: isVi
              ? 'Giúp ứng dụng chạy ổn định sau khi khởi động lại máy (${statuses.manufacturer}).'
              : 'Keeps background alerts working after reboot (${statuses.manufacturer}).',
          enabled: _autoStartOpened,
          statusLabel: _autoStartOpened
              ? (isVi ? 'Đã mở' : 'Opened')
              : (isVi ? 'Khuyến nghị' : 'Recommended'),
          onOpen: () {
            setState(() => _autoStartOpened = true);
            unawaited(NativeQueueBridge.openAutoStartSettingsStatic());
          },
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isVi ? 'Thiết lập điện thoại' : 'Phone setup',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: pro.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isVi
              ? 'Trạng thái tự cập nhật khi bạn quay lại. Có thể làm sau.'
              : 'Statuses refresh when you return. You can also do this later.',
          style: TextStyle(fontSize: 14, color: pro.textSecondary),
        ),
        const SizedBox(height: 12),
        for (int i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: pro.surface,
              borderRadius: BorderRadius.circular(pro.cardRadius > 20 ? 20 : 16),
              border: Border.all(color: pro.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(cards[i].icon, size: 19, color: pro.brandLimeText),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        cards[i].title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: pro.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: cards[i].enabled
                            ? pro.incomeSoft
                            : pro.surfaceHigh,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(
                          color: cards[i].enabled
                              ? pro.income.withOpacity(0.4)
                              : pro.borderSubtle,
                        ),
                      ),
                      child: Text(
                        cards[i].statusLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: cards[i].enabled
                              ? pro.income
                              : pro.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        cards[i].desc,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: pro.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor:
                            pro.isDark ? pro.brandLimeText : pro.textPrimary,
                        side: BorderSide(color: pro.borderStrong),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        minimumSize: const Size(0, 34),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                      ),
                      onPressed: cards[i].onOpen,
                      child: Text(
                        isVi ? 'Mở cài đặt' : 'Open settings',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        _ProPrimaryButton(
          label: isVi ? 'Tiếp tục' : 'Continue',
          onPressed: () => _goToStep(6),
        ),
      ],
    );
  }

  Widget _buildPermissionsContent(ProTokens pro, bool isVi) {
    final rows = <({IconData icon, String title, String desc})>[
      (
        icon: Icons.mic_none_rounded,
        title: isVi ? 'Micro' : 'Microphone',
        desc: isVi ? 'Để ghi chi tiêu bằng giọng nói.' : 'To log spending by voice.',
      ),
      (
        icon: Icons.photo_camera_outlined,
        title: isVi ? 'Máy ảnh và ảnh' : 'Camera and photos',
        desc: isVi ? 'Để chụp và đọc hóa đơn.' : 'To snap and read receipts.',
      ),
      (
        icon: Icons.notifications_none_rounded,
        title: isVi ? 'Đọc thông báo' : 'Notification access',
        desc: isVi
            ? 'Để bắt thông báo chuyển khoản (Android).'
            : 'To catch transfer alerts (Android).',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isVi ? 'Quyền và lý do' : 'Permissions and why',
          style: TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w800,
            color: pro.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isVi
              ? 'Ứng dụng chỉ hỏi khi bạn cần dùng.'
              : 'Only asked when you need them.',
          style: TextStyle(fontSize: 14, color: pro.textSecondary),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: pro.surface,
            borderRadius: BorderRadius.circular(pro.cardRadius > 20 ? 20 : 16),
            border: Border.all(color: pro.borderSubtle),
          ),
          child: Column(
            children: [
              for (int i = 0; i < rows.length; i++) ...[
                if (i > 0) Divider(height: 16, color: pro.borderSubtle),
                Row(
                  children: [
                    Icon(rows[i].icon, size: 20, color: pro.brandLimeText),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rows[i].title,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: pro.textPrimary,
                            ),
                          ),
                          Text(
                            rows[i].desc,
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
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          decoration: BoxDecoration(
            color: pro.surface,
            borderRadius: BorderRadius.circular(pro.cardRadius > 20 ? 20 : 16),
            border: Border.all(color: pro.borderSubtle),
          ),
          child: Row(
            children: [
              Icon(Icons.wifi_rounded, color: pro.brandLimeText, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isVi ? 'Chỉ tải khi có Wi-Fi' : 'Download on Wi-Fi only',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: pro.textPrimary,
                      ),
                    ),
                    Text(
                      isVi
                          ? 'Tránh tốn 4G khi tải gói giọng nói.'
                          : 'Saves mobile data for voice models.',
                      style: TextStyle(
                        fontSize: 12,
                        color: pro.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Semantics(
                toggled: _wifiOnlyDownloads,
                label: isVi
                    ? 'Chỉ tải khi có Wi-Fi, hiện ${_wifiOnlyDownloads ? 'đang bật' : 'đang tắt'}'
                    : 'Download on Wi-Fi only, currently ${_wifiOnlyDownloads ? 'on' : 'off'}',
                child: Switch.adaptive(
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
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _ProPrimaryButton(
          label: isVi ? 'Tiếp tục' : 'Continue',
          onPressed: () => _goToStep(4),
        ),
      ],
    );
  }

  Widget _buildDoneContent(ProTokens pro, bool isVi) {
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
        title: isVi ? 'Thống kê ẩn danh' : 'Anonymous stats',
        value: _autoRuleImprovementEnabled
            ? (isVi ? 'Đang bật' : 'On')
            : (isVi ? 'Đang tắt' : 'Off'),
      ),
      (
        icon: Icons.tune_rounded,
        title: isVi ? 'Làm sau trong Cài đặt' : 'Set up later',
        value: isVi
            ? 'Quyền thông báo, giọng nói, khóa AI'
            : 'Alerts, voice pack, AI keys',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          isVi ? 'Hoàn tất' : 'All set',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            color: pro.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          isVi
              ? 'Mọi thứ đã sẵn sàng để bạn ghi chép.'
              : 'Everything is ready to start logging.',
          style: TextStyle(fontSize: 14, color: pro.textSecondary),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: pro.surface,
            borderRadius: BorderRadius.circular(pro.cardRadius > 20 ? 20 : 16),
            border: Border.all(color: pro.borderSubtle),
          ),
          child: Column(
            children: [
              for (int i = 0; i < summaryRows.length; i++) ...[
                if (i > 0) Divider(height: 18, color: pro.borderSubtle),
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
          label: isVi ? 'Vào ứng dụng' : 'Open EZWallet',
          onPressed: () => nextNavigation(),
        ),
      ],
    );
  }
}

class _FullBleedStorySlide extends StatelessWidget {
  const _FullBleedStorySlide({
    required this.scene,
    required this.pool,
    required this.isLight,
    required this.isWide,
    required this.isLandscapeTablet,
    required this.isPortraitTablet,
    required this.topInset,
    required this.bottomInset,
    required this.child,
    this.footerNote,
  });

  final OnboardingMediaScene scene;
  final OnboardingVideoPool pool;
  final bool isLight;
  final bool isWide;
  final bool isLandscapeTablet;
  final bool isPortraitTablet;
  final double topInset;
  final double bottomInset;
  final Widget child;
  final String? footerNote;

  @override
  Widget build(BuildContext context) {
    final pro = context.pro;
    final base = pro.bgBase;
    final noteColor = pro.isDark
        ? pro.textSecondary
        : pro.textPrimary.withOpacity(0.72);
    final hasNote = footerNote != null && footerNote!.isNotEmpty;

    if (isLandscapeTablet) {
      return ColoredBox(
        key: const Key('onboarding_tablet_split_story'),
        color: base,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Row(
              children: [
                // Left column: crisp 9:16 video showcase rendered directly on
                // native hardware texture (no ShaderMask saveLayer pass) with
                // lightweight edge-only fades into bgBase.
                Expanded(
                  flex: 52,
                  child: Padding(
                    padding: EdgeInsets.only(
                      top: topInset + 56,
                      bottom: bottomInset + 20,
                      left: 24,
                      right: 8,
                    ),
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 9 / 16,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            OnboardingMediaLayer(
                              scene: scene,
                              pool: pool,
                              isLight: isLight,
                              alignment: Alignment.center,
                              fit: BoxFit.cover,
                            ),
                            IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                    stops: const [0.0, 0.11, 0.89, 1.0],
                                    colors: [
                                      base,
                                      base.withOpacity(0.0),
                                      base.withOpacity(0.0),
                                      base,
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    stops: const [0.0, 0.11, 0.89, 1.0],
                                    colors: [
                                      base,
                                      base.withOpacity(0.0),
                                      base.withOpacity(0.0),
                                      base,
                                    ],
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
                // Right column: scrollable copy + CTA so short landscape heights never overflow.
                Expanded(
                  flex: 48,
                  child: SafeArea(
                    left: false,
                    top: false,
                    bottom: false,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        topInset + 64,
                        36,
                        bottomInset + 10,
                      ),
                      child: Column(
                        children: [
                          Expanded(
                            child: Center(
                              child: SingleChildScrollView(
                                child: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 440),
                                  child: child,
                                ),
                              ),
                            ),
                          ),
                          if (hasNote)
                            Padding(
                              padding: const EdgeInsets.only(top: 8, bottom: 2),
                              child: Text(
                                footerNote!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: noteColor,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: OnboardingTopScrim(),
            ),
          ],
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        OnboardingMediaLayer(
          scene: scene,
          pool: pool,
          isLight: isLight,
          alignment: isPortraitTablet
              ? const Alignment(0, -0.14)
              : const Alignment(0, -0.18),
          fit: BoxFit.cover,
        ),
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: OnboardingTopScrim(),
        ),
        Positioned.fill(
          child: OnboardingBottomScrim(
            coverage: isPortraitTablet ? 0.44 : 0.46,
          ),
        ),
        Positioned(
          left: 22,
          right: 22,
          bottom: bottomInset + (isPortraitTablet ? 44 : (hasNote ? 38 : 22)),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: isPortraitTablet ? 520 : 460,
              ),
              child: child,
            ),
          ),
        ),
        if (hasNote)
          Positioned(
            left: 22,
            right: 22,
            bottom: bottomInset + 6,
            child: Center(
              child: Text(
                footerNote!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  color: noteColor,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ProPrimaryButton extends StatelessWidget {
  const _ProPrimaryButton({
    required this.label,
    required this.onPressed,
    this.semanticsLabel,
  });

  final String label;
  final VoidCallback onPressed;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final pro = context.pro;
    final button = FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: pro.pillSelectedBg,
        foregroundColor: pro.pillSelectedFg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(pro.isPocket ? 99 : 14),
        ),
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 20),
        minimumSize: const Size(0, 52),
        elevation: 0,
      ),
      onPressed: onPressed,
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 15.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    if (semanticsLabel == null) return button;
    return Semantics(
      button: true,
      label: semanticsLabel,
      excludeSemantics: true,
      child: button,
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
                  color: selected
                      ? (pro.isPocket && !pro.isDark
                          ? const Color(0xFFD77BB0)
                          : pro.brandLimeText)
                      : Colors.transparent,
                  width: 1.8,
                ),
                color: selected
                    ? pro.surface.withOpacity(0.85)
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

/// Single story-style progress indicator at top across the entire onboarding flow.
class _StoryProgressBar extends StatelessWidget {
  const _StoryProgressBar({
    required this.currentIndex,
    required this.totalSegments,
    required this.isLightOverlay,
  });

  final int currentIndex;
  final int totalSegments;
  final bool isLightOverlay;

  @override
  Widget build(BuildContext context) {
    final pro = context.pro;
    final activeColor = pro.isDark
        ? Colors.white
        : (pro.isPocket ? const Color(0xFFD77BB0) : pro.textPrimary);
    final trackColor = pro.isDark
        ? Colors.white.withOpacity(0.24)
        : Colors.black.withOpacity(isLightOverlay ? 0.14 : 0.12);

    return Row(
      children: List.generate(totalSegments, (index) {
        final active = index <= currentIndex;
        return Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            height: 2.5,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(99),
              color: active ? activeColor : trackColor,
            ),
          ),
        );
      }),
    );
  }
}
