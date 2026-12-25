import 'dart:async';

import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/functions.dart';
import 'package:budget/v2_core/auth/auth_service.dart';
import 'package:budget/v2_core/brands/brand_catalog.dart';
import 'package:budget/v2_core/config/feature_flags.dart';
import 'package:budget/v2_core/theme/app_icon_presets.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:budget/v2_core/update/in_app_update_controller.dart';
import 'package:budget/v2_core/update/in_app_update_dialog.dart';
import 'package:budget/v2_core/voice/voice_model_manager.dart';
import 'package:budget/v2_core/widgets/app_background.dart';
import 'package:budget/v2_core/widgets/distortion_wave.dart';
import 'package:budget/v2_core/widgets/splash_config.dart';
import 'package:budget/v2_core/widgets/splash_intro_overlay.dart';
import 'package:budget/v2_data/parsers/native_queue_bridge.dart';
import 'package:budget/v2_data/sync/delta_sync_engine.dart';
import 'package:budget/v2_data/sync/v2_changelog_recorder.dart';
import 'package:budget/v2_features/home/v2_shell_screen.dart';
import 'package:budget/v2_features/home/voice_onboarding_dialog.dart';
import 'package:budget/v2_features/stocks/stock_providers.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_controller.dart';
import 'package:budget/v2_features/inbox_swipe/review_popup.dart';
import 'package:budget/v2_features/receipt_ocr/share_intent_bridge.dart';
import 'package:budget/v2_features/settings_auto/android_permissions_page.dart';
import 'package:budget/v2_features/widgets/widget_snapshot_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:budget/pages/accountsPage.dart';
import 'package:budget/pages/autoTransactionsPageEmail.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/iconObjects.dart';
import 'package:budget/struct/keyboardIntents.dart';
import 'package:budget/struct/logging.dart';
import 'package:budget/widgets/fadeIn.dart';
import 'package:budget/struct/languageMap.dart';
import 'package:budget/struct/initializeBiometrics.dart';
import 'package:budget/widgets/util/appLinks.dart';
import 'package:budget/widgets/util/onAppResume.dart';
import 'package:budget/widgets/util/watchForDayChange.dart';
import 'package:budget/widgets/watchAllWallets.dart';
import 'package:budget/database/demoModeManager.dart';
import 'package:budget/pages/demo/coach_mark_overlay.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/struct/notificationsGlobal.dart';
import 'package:budget/widgets/adaptive_nav/tablet_floating_nav_shell.dart';
import 'package:budget/widgets/globalLoadingProgress.dart';
import 'package:budget/struct/scrollBehaviorOverride.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/struct/initializeNotifications.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/restartApp.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:budget/colors.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:device_preview/device_preview.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'firebase_options.dart';
import 'package:easy_localization/easy_localization.dart';

// Requires hot restart when changed
bool enableDevicePreview = false && kDebugMode;
bool allowDebugFlags = true || kIsWeb;
bool allowDangerousDebugFlags = kDebugMode;

void main() async {
  captureLogs(() async {
    WidgetsFlutterBinding.ensureInitialized();
    PaintingBinding.instance.imageCache.maximumSizeBytes = 40 << 20;
    PaintingBinding.instance.imageCache.maximumSize = 120;

    // Run independent cold-start I/O tasks in parallel.
    final prefsFuture = SharedPreferences.getInstance();
    final splashConfigFuture = SplashConfig.load();
    final localizationFuture = EasyLocalization.ensureInitialized();
    final dbFuture = constructDb('db');
    final currencyFuture = loadCurrencyJSON();
    final brandCatalogFuture = BrandCatalogService.instance.ensureLoaded();
    final timezoneNameFuture = FlutterTimezone.getLocalTimezone();

    sharedPreferences = await prefsFuture;
    await DemoModeManager.recoverIfKilledDuringDemo(sharedPreferences);
    final baseSplashConfig = await splashConfigFuture;
    final startupIconPreset = AppIconPresets.forId(
      AppIconService.activeIdFromPrefs(sharedPreferences),
    );
    _baseSplashConfigGlobal = baseSplashConfig;
    _splashConfigGlobal = AppIconService.resolveSplashConfig(
      baseSplashConfig,
      startupIconPreset,
    );
    if (kEnableLegacyFirebaseSync) {
      try {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      } catch (e) {
        debugPrint('Firebase initialization skipped/failed safely: $e');
      }
    }
    await localizationFuture;
    database = await dbFuture;
    entireAppLoaded = false;
    final notifFuture = initializeNotifications();
    await initializeSettings();
    await currencyFuture;
    await brandCatalogFuture;
    notificationPayload = await notifFuture;
    tz.initializeTimeZones();
    final String? locationName = await timezoneNameFuture;
    tz.setLocalLocation(tz.getLocation(locationName ?? "America/New_York"));
    setHighRefreshRate();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      iconObjects.sort((a, b) => (a.mostLikelyCategoryName ?? a.icon)
          .compareTo((b.mostLikelyCategoryName ?? b.icon)));
    });
    if (!_appReadyCompleter.isCompleted) {
      _appReadyCompleter.complete();
    }
    runApp(
      const _RootDbProviderScope(),
    );
  });
}

GlobalKey<_InitializeAppState> appStateKey = GlobalKey();
GlobalKey<PageNavigationFrameworkState> pageNavigationFrameworkKey =
    GlobalKey();
SplashConfig? _baseSplashConfigGlobal;
SplashConfig? _splashConfigGlobal;
final Completer<void> _appReadyCompleter = Completer<void>();
final Completer<void> _splashCompletedCompleter = Completer<void>();

/// Returns the base splash configuration for themed preview playback.
SplashConfig? get baseSplashConfigGlobal => _baseSplashConfigGlobal;

/// Completes once the cold-start splash intro finishes (or is skipped).
Future<void> get splashCompletedFuture => _splashCompletedCompleter.future;

class InitializeApp extends StatefulWidget {
  InitializeApp({Key? key}) : super(key: key);

  @override
  State<InitializeApp> createState() => _InitializeAppState();
}

class _InitializeAppState extends State<InitializeApp> {
  final HapticService _hapticService = HapticService();

  HapticSettings _resolveHapticSettings() {
    return HapticSettings(
      enabled: appStateSettings[ProSettingKeys.hapticsEnabled] == true,
      intensity: ProSettingKeys.parseIntensity(
        appStateSettings[ProSettingKeys.hapticIntensity],
      ),
    );
  }

  MotionSettings _resolveMotionSettings() {
    return MotionSettings(
      enabled: appStateSettings[ProSettingKeys.motionEnabled] != false,
      respectSystemReduceMotion: true,
    );
  }

  @override
  void initState() {
    super.initState();
    _hapticService.updateSettings(_resolveHapticSettings());
    HapticService.instance = _hapticService;
  }

  void refreshAppState() {
    _hapticService.updateSettings(_resolveHapticSettings());
    HapticService.instance = _hapticService;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final HapticSettings hapticSettings = _resolveHapticSettings();
    _hapticService.updateSettings(hapticSettings);
    HapticService.instance = _hapticService;
    return ProExperienceScope(
      haptics: _hapticService,
      motion: _resolveMotionSettings(),
      child: App(key: const ValueKey("Main App")),
    );
  }
}

class App extends StatelessWidget {
  const App({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    print("Rebuilt Material App");
    return MaterialApp(
      showPerformanceOverlay: kProfileMode,
      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale:
          enableDevicePreview ? DevicePreview.locale(context) : context.locale,
      shortcuts: shortcuts,
      actions: keyboardIntents,
      themeAnimationDuration:
          appStateSettings[ProSettingKeys.motionEnabled] == false
              ? Duration.zero
              : const Duration(milliseconds: 280),
      themeAnimationCurve: Curves.easeInOut,
      key: ValueKey('CashewAppMain'),
      title: 'EZwallet',
      theme: getLightTheme(),
      darkTheme: getDarkTheme(),
      scrollBehavior: ScrollBehaviorOverride(),
      themeMode: getEffectiveThemeMode(),
      home: Builder(
        builder: (context) {
          final tokens = context.appTokens;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: tokens.systemUiOverlayStyle,
            child: HandleWillPopScope(
              child: DistortionWaveHost(
                child: Stack(
                fit: StackFit.expand,
                children: [
                  const Positioned.fill(child: AppBackground()),
                  AdaptiveNavShell(
                    child: Stack(
                      children: [
                        InitialPageRouteNavigator(),
                        GlobalSnackbar(key: snackbarKey),
                      ],
                    ),
                  ),
                  EnableSignInWithGoogleFlyIn(),
                  GlobalLoadingIndeterminate(key: loadingIndeterminateKey),
                  GlobalLoadingProgress(key: loadingProgressKey),
                  if (_splashConfigGlobal != null)
                    SplashIntroOverlay(
                      key: const ValueKey('SplashIntroOverlay'),
                      config: _splashConfigGlobal!,
                      appReadyFuture: _appReadyCompleter.future,
                      onCompleted: () {
                        if (!_splashCompletedCompleter.isCompleted) {
                          _splashCompletedCompleter.complete();
                        }
                      },
                    ),
                ],
              ),
            ),
            ),
          );
        },
      ),
      builder: (context, child) {
        if (kReleaseMode) {
          ErrorWidget.builder = (FlutterErrorDetails errorDetails) {
            return Container(color: Colors.transparent);
          };
        }

        Widget mainWidget = _V2LifecycleBridge(
          child: InitializeBiometrics(
            child: InitializeNotificationService(
              child: InitializeAppLinks(
                child: WatchForDayChange(
                  child: WatchSelectedWalletPk(
                    child: WatchAllWallets(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          child ?? const SizedBox.shrink(),
                          const DemoTourOverlayHost(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        if (kIsWeb) {
          return FadeIn(
              duration: Duration(milliseconds: 1000), child: mainWidget);
        } else {
          return mainWidget;
        }
      },
      // ),
    );
  }
}

class _V2LifecycleBridge extends ConsumerStatefulWidget {
  final Widget child;

  const _V2LifecycleBridge({required this.child});

  @override
  ConsumerState<_V2LifecycleBridge> createState() => _V2LifecycleBridgeState();
}

class _V2LifecycleBridgeState extends ConsumerState<_V2LifecycleBridge> {
  Timer? _periodicSyncTimer;
  bool _updateDialogShownThisSession = false;
  bool _voiceOnboardingCheckedThisSession = false;
  bool _isDrainingNativeQueue = false;
  bool _drainRequestedAgain = false;

  Future<void> _drainNativeQueueNow() async {
    if (!mounted || kIsWeb || DemoModeManager.isActive) return;
    if (_isDrainingNativeQueue) {
      _drainRequestedAgain = true;
      return;
    }
    _isDrainingNativeQueue = true;
    try {
      do {
        _drainRequestedAgain = false;
        final inserted = await NativeQueueBridge(
          database,
          prefs: sharedPreferences,
        ).drainNativeQueueIntoPending();
        if (inserted > 0 && mounted) {
          await ref.read(inboxSwipeControllerProvider.notifier).refresh();
        }
      } while (_drainRequestedAgain && mounted);
    } finally {
      _isDrainingNativeQueue = false;
    }
  }

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      ReceiptOcrPipeline.shareChannel.setMethodCallHandler((call) async {
        if (call.method == 'onSharedImageAvailable') {
          await _drainSharedReceipts();
        }
      });
      NativeQueueBridge.channel.setMethodCallHandler((call) async {
        if (call.method == 'onPendingNotificationsAvailable') {
          await _drainNativeQueueNow();
        }
      });
    }
    // Wait for the 1.5s splash intro to finish before running background V2
    // bootstrap (permissions, native queue drain, OCR, sync) so the UI thread
    // stays 100% free of Riverpod/MethodChannel contention during zoom-out.
    unawaited(_deferredBootstrapV2());
    V2ChangelogRecorder.onDatabaseChangedForWidgets = () {
      if (DemoModeManager.isActive) return;
      WidgetSyncCoordinator.scheduleRefresh();
    };
    if (kEnableV2DeltaSync) {
      V2ChangelogRecorder.onLocalMutation = () {
        if (DemoModeManager.isActive) return;
        if (mounted) {
          ref.read(syncControllerProvider.notifier).notifyLocalMutation();
        }
      };
      _periodicSyncTimer = Timer.periodic(
        const Duration(minutes: 15),
        (_) {
          if (DemoModeManager.isActive) return;
          ref.read(syncControllerProvider.notifier).onWorkManagerTick();
        },
      );
    }
  }

  Future<void> _deferredBootstrapV2() async {
    await _splashCompletedCompleter.future
        .timeout(const Duration(seconds: 2), onTimeout: () {});
    // Let the final splash dismiss frame settle smoothly before starting
    // MethodChannel / Riverpod / SQLite bootstrap work on the UI isolate.
    await Future.delayed(const Duration(milliseconds: 150));
    if (!mounted) return;
    await _bootstrapV2();
  }

  Future<void> _bootstrapV2() async {
    try {
      if (!mounted) return;
      await ref.read(authControllerProvider.notifier).initialize();
      if (!kIsWeb && !DemoModeManager.isActive) {
        await ref.read(androidPermissionStatusesProvider.notifier).refresh();
        final inserted = await NativeQueueBridge(
          database,
          prefs: sharedPreferences,
        ).drainNativeQueueIntoPending();
        if (inserted > 0 && mounted) {
          await ref.read(inboxSwipeControllerProvider.notifier).refresh();
        }
        await _drainSharedReceipts();
      }
      if (kEnableV2DeltaSync && mounted && !DemoModeManager.isActive) {
        await ref.read(syncControllerProvider.notifier).onAppResumed();
      }
      if (mounted && !DemoModeManager.isActive) {
        ref.read(stockMarketSyncControllerProvider.notifier).onAppStarted();
      }
      if (!kIsWeb && !DemoModeManager.isActive) {
        unawaited(WidgetSyncCoordinator.refreshAndBroadcast());
      }
    } finally {
      if (!_appReadyCompleter.isCompleted) {
        _appReadyCompleter.complete();
      }
    }
    if (!kIsWeb && mounted) {
      unawaited(_checkForInAppUpdateOnLaunch());
    }
  }

  Future<void> _checkForInAppUpdateOnLaunch() async {
    if (!mounted || _updateDialogShownThisSession) return;
    final updateCtrl = ref.read(inAppUpdateControllerProvider.notifier);
    await updateCtrl.initialize();
    await _splashCompletedCompleter.future
        .timeout(const Duration(seconds: 5), onTimeout: () {});
    if (!mounted || _updateDialogShownThisSession) return;
    final hasUpdate = await updateCtrl.checkForUpdates(silent: true);
    if (!mounted || _updateDialogShownThisSession) return;
    if (hasUpdate) {
      final navContext = navigatorKey.currentContext;
      if (navContext != null && navContext.mounted) {
        _updateDialogShownThisSession = true;
        await showInAppUpdateDialog(navContext);
      }
      return;
    }
    unawaited(_maybePromptVoiceModelOnFirstLaunch());
  }

  Future<void> _maybePromptVoiceModelOnFirstLaunch() async {
    if (!mounted ||
        kIsWeb ||
        DemoModeManager.isActive ||
        appStateSettings["hasOnboarded"] != true ||
        _voiceOnboardingCheckedThisSession ||
        _updateDialogShownThisSession) {
      return;
    }
    _voiceOnboardingCheckedThisSession = true;
    final alreadyPrompted =
        await VoiceModelManager.instance.hasPromptedOnboarding();
    if (alreadyPrompted || !mounted) return;
    final viReady =
        await VoiceModelManager.instance.isLanguageReady(VoiceLanguage.vi);
    if (viReady) {
      await VoiceModelManager.instance.setPromptedOnboarding(true);
      return;
    }
    final navContext = navigatorKey.currentContext;
    if (navContext != null && navContext.mounted) {
      await showVoiceModelOnboardingDialog(navContext);
    }
  }

  Future<void> _drainSharedReceipts() async {
    if (!mounted || kIsWeb || DemoModeManager.isActive) return;
    final results = await ReceiptOcrPipeline(
      db: database,
      provider: ref.read(receiptOcrProvider),
      prefs: sharedPreferences,
      onLocalMutation: () {
        if (mounted) {
          ref.read(syncControllerProvider.notifier).notifyLocalMutation();
        }
      },
    ).drainPendingSharedImages();
    if (results.isNotEmpty && mounted) {
      await ref.read(inboxSwipeControllerProvider.notifier).refresh();
      if (!mounted) return;
      ref.read(v2SelectedTabProvider.notifier).state = 1;
      ref.read(v2LastOcrResultProvider.notifier).state = results.last;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = navigatorKey.currentContext;
        if (ctx != null && ctx.mounted) {
          showPendingReviewPopup(ctx, showRemindLater: true);
        }
      });
    }
  }

  @override
  void dispose() {
    V2ChangelogRecorder.onLocalMutation = null;
    V2ChangelogRecorder.onDatabaseChangedForWidgets = null;
    if (!kIsWeb) {
      ReceiptOcrPipeline.shareChannel.setMethodCallHandler(null);
      NativeQueueBridge.channel.setMethodCallHandler(null);
    }
    _periodicSyncTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return OnAppResume(
      updateGlobalAppLifecycleState: true,
      onAppResume: () async {
        await setHighRefreshRate();
        if (DemoModeManager.isActive) return;
        if (!kIsWeb) {
          await ref.read(androidPermissionStatusesProvider.notifier).refresh();
          await ref
              .read(inAppUpdateControllerProvider.notifier)
              .syncPermissionStateOnResume();
          final inserted = await NativeQueueBridge(
            database,
            prefs: sharedPreferences,
          ).drainNativeQueueIntoPending();
          if (inserted > 0 && mounted) {
            await ref.read(inboxSwipeControllerProvider.notifier).refresh();
          }
          await _drainSharedReceipts();
        }
        if (kEnableV2DeltaSync && mounted) {
          await ref.read(syncControllerProvider.notifier).onAppResumed();
        }
        if (mounted) {
          ref.read(stockMarketSyncControllerProvider.notifier).onAppResumed();
        }
        if (!kIsWeb) {
          unawaited(WidgetSyncCoordinator.refreshAndBroadcast());
        }
      },
      onAppPaused: () {
        if (mounted) {
          ref.read(stockMarketSyncControllerProvider.notifier).onAppPaused();
        }
      },
      child: widget.child,
    );
  }
}

@pragma('vm:entry-point')
Future<void> ezwalletWidgetBackgroundSync() =>
    ezwalletWidgetBackgroundSyncImpl();

/// Root wrapper that cleanly rebuilds `ProviderScope` with the active
/// `database` whenever `DemoModeManager` swaps between `db.sqlite` and
/// `demo_db.sqlite`.
class _RootDbProviderScope extends StatefulWidget {
  const _RootDbProviderScope();

  @override
  State<_RootDbProviderScope> createState() => _RootDbProviderScopeState();
}

class _RootDbProviderScopeState extends State<_RootDbProviderScope> {
  int _dbEpoch = 0;

  @override
  void initState() {
    super.initState();
    DemoModeManager.onDatabaseSwapped = _handleDbSwap;
  }

  void _handleDbSwap() {
    if (!mounted) return;
    setState(() {
      _dbEpoch++;
    });
  }

  @override
  void dispose() {
    if (DemoModeManager.onDatabaseSwapped == _handleDbSwap) {
      DemoModeManager.onDatabaseSwapped = null;
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      key: ValueKey<int>(_dbEpoch),
      overrides: [
        v2DatabaseProvider.overrideWithValue(database),
      ],
      child: DevicePreview(
        enabled: enableDevicePreview,
        builder: (context) => InitializeLocalizations(
          child: RestartApp(
            child: InitializeApp(key: appStateKey),
          ),
        ),
      ),
    );
  }
}

