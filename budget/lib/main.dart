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
import 'package:budget/v2_data/db/v2_db_provider.dart';
import 'package:budget/v2_data/parsers/native_queue_bridge.dart';
import 'package:budget/v2_data/parsers/rules_ota_updater.dart';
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
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/struct/notificationsGlobal.dart';
import 'package:budget/widgets/adaptive_nav/tablet_floating_nav_shell.dart';
import 'package:budget/widgets/globalLoadingProgress.dart';
import 'package:budget/struct/scrollBehaviorOverride.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_features/ai_copilot/services/daily_brief_service.dart';
import 'package:budget/v2_features/finamap/models/finamap_constants.dart';
import 'package:budget/v2_features/finamap/services/finamap_runtime.dart';
import 'package:budget/v2_features/finamap/services/multi_source_poi_service.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/struct/initializeNotifications.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/restartApp.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:budget/colors.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:easy_localization/easy_localization.dart';

// Requires hot restart when changed
bool allowDebugFlags = true || kIsWeb;
bool allowDangerousDebugFlags = kDebugMode;

/// Resolves a device timezone identifier safely so non-IANA or legacy ROM
/// values (e.g. `"Asia/Saigon"`, `"GMT+07:00"`, `""`, `null`) never throw
/// `LocationNotFoundException` during cold start before `runApp()`.
@visibleForTesting
tz.Location resolveSafeTimezoneLocation(String? locationName) {
  final String raw = (locationName ?? '').trim();
  final List<String> candidates = <String>[
    if (raw.isNotEmpty) raw,
    if (raw == 'Asia/Saigon') 'Asia/Ho_Chi_Minh',
    'Asia/Ho_Chi_Minh',
    'UTC',
  ];
  for (final String name in candidates) {
    try {
      return tz.getLocation(name);
    } catch (_) {
      // Try next fallback candidate.
    }
  }
  return tz.UTC;
}

void main() async {
  captureLogs(() async {
    WidgetsFlutterBinding.ensureInitialized();
    PaintingBinding.instance.imageCache.maximumSizeBytes = 40 << 20;
    PaintingBinding.instance.imageCache.maximumSize = 120;

    // Run independent cold-start I/O tasks in parallel. Every non-fatal task
    // is guarded with try/catch + timeouts so `runApp()` is guaranteed to fire
    // even if a platform plugin throws or stalls on a tablet ROM.
    final prefsFuture = SharedPreferences.getInstance();
    final splashConfigFuture = SplashConfig.load().then<SplashConfig?>(
      (cfg) => cfg,
      onError: (Object e) {
        debugPrint('SplashConfig.load non-fatal: $e');
        return null;
      },
    );
    final localizationFuture = EasyLocalization.ensureInitialized().catchError(
      (Object e) {
        debugPrint('EasyLocalization.ensureInitialized non-fatal: $e');
      },
    );
    final dbFuture = constructDb('db');
    final currencyFuture = loadCurrencyJSON()
        .timeout(const Duration(seconds: 4), onTimeout: () {})
        .catchError((Object e) {
      debugPrint('loadCurrencyJSON non-fatal: $e');
    });
    final brandCatalogFuture = BrandCatalogService.instance
        .ensureLoaded()
        .timeout(const Duration(seconds: 4), onTimeout: () {})
        .catchError((Object e) {
      debugPrint('BrandCatalogService.ensureLoaded non-fatal: $e');
    });
    final timezoneNameFuture = FlutterTimezone.getLocalTimezone()
        .then<String?>((v) => v)
        .timeout(const Duration(seconds: 3), onTimeout: () => null)
        .catchError((Object e) {
      debugPrint('FlutterTimezone.getLocalTimezone non-fatal: $e');
      return null;
    });

    sharedPreferences = await prefsFuture;
    try {
      await DemoModeManager.recoverIfKilledDuringDemo(sharedPreferences);
    } catch (e) {
      debugPrint('DemoModeManager.recoverIfKilledDuringDemo non-fatal: $e');
    }

    try {
      final baseSplashConfig = await splashConfigFuture;
      if (baseSplashConfig != null) {
        final startupIconPreset = AppIconPresets.forId(
          AppIconService.activeIdFromPrefs(sharedPreferences),
        );
        _baseSplashConfigGlobal = baseSplashConfig;
        _splashConfigGlobal = AppIconService.resolveSplashConfig(
          baseSplashConfig,
          startupIconPreset,
        );
      }
    } catch (e) {
      debugPrint('Splash setup non-fatal: $e');
      _splashConfigGlobal = null;
    }

    await localizationFuture;
    database = await dbFuture;
    entireAppLoaded = false;

    final notifFuture = initializeNotifications()
        .timeout(const Duration(seconds: 4), onTimeout: () => null)
        .catchError((Object e) {
      debugPrint('initializeNotifications non-fatal: $e');
      return null;
    });

    try {
      await initializeSettings();
    try {
      await AssetPackRuntime.restoreFromSettings(
        db: database,
        manager: PluginManager(database),
      ).timeout(const Duration(seconds: 2));
      try {
        await FinaMapRuntime.instance
            .initialize(
              db: database,
              manager: PluginManager(database),
            )
            .timeout(const Duration(seconds: 2));
      } catch (e) {
        debugPrint('FinaMapRuntime.initialize non-fatal: $e');
      }
      try {
        DailyBriefService.wireRuntimeHooks();
        await AiCopilotRuntime.instance
            .initialize(
              db: database,
              manager: PluginManager(database),
            )
            .timeout(const Duration(seconds: 2));
        if (AiCopilotRuntime.instance.isAvailable) {
          await DailyBriefService.syncScheduleWithNative();
        }
      } catch (e) {
        debugPrint('AiCopilotRuntime.initialize non-fatal: $e');
      }
    } catch (e) {
      debugPrint('AssetPackRuntime.restoreFromSettings non-fatal: $e');
    }
    } catch (e) {
      debugPrint('initializeSettings fallback to defaults: $e');
      appStateSettings = await getDefaultPreferences();
      try {
        attemptToMigrateProExperienceSettings();
      } catch (_) {}
    }

    await currencyFuture;
    await brandCatalogFuture;
    notificationPayload = await notifFuture;

    try {
      tz.initializeTimeZones();
      final String? locationName = await timezoneNameFuture;
      tz.setLocalLocation(resolveSafeTimezoneLocation(locationName));
    } catch (e) {
      debugPrint('Timezone init non-fatal: $e');
    }

    unawaited(setHighRefreshRate());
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
      enabled: appStateSettings[ProSettingKeys.hapticsEnabled] != false,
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
    return ValueListenableBuilder<ActiveFontPackState>(
      valueListenable: AssetPackRuntime.activeFontPack,
      builder: (context, _, __) => MaterialApp(
      showPerformanceOverlay: kProfileMode,
      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale: context.locale,
      shortcuts: shortcuts,
      actions: keyboardIntents,
      themeAnimationDuration:
          appStateSettings[ProSettingKeys.motionEnabled] == false
              ? Duration.zero
              : const Duration(milliseconds: 280),
      themeAnimationCurve: Curves.easeInOut,
      key: ValueKey('EZwalletAppMain'),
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
            final String rawMsg = errorDetails.exceptionAsString();
            final String shortMsg =
                rawMsg.length > 240 ? '${rawMsg.substring(0, 240)}...' : rawMsg;
            return Material(
              color: const Color(0xFF111216),
              child: SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 420),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1B1D24),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.12),
                        ),
                      ),
                      child: Text(
                        'UI error: $shortMsg',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ),
            );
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
    ),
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
  bool _isDrainingSharedMaps = false;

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
          await _drainSharedMapsLinks();
        } else if (call.method == 'onSharedTextAvailable') {
          await _drainSharedMapsLinks();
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
      if (mounted) {
        ref.read(ledgerRevisionProvider.notifier).state++;
      }
      FinaMapRuntime.instance.notifyDataChanged();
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
        await _drainSharedMapsLinks();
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
    if (!kIsWeb && !DemoModeManager.isActive) {
      unawaited(
        RulesOtaUpdater.initialize(sharedPreferences).then(
          (_) => RulesOtaUpdater.checkAndApplyUpdate(prefs: sharedPreferences),
        ),
      );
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

  Future<void> _drainSharedMapsLinks() async {
    if (!mounted || kIsWeb || DemoModeManager.isActive) return;
    if (_isDrainingSharedMaps) return;
    _isDrainingSharedMaps = true;
    try {
      await _splashCompletedCompleter.future
          .timeout(const Duration(seconds: 4), onTimeout: () {});

      // Wait until Navigator and PageNavigationFramework are mounted BEFORE
      // consuming buffered links so cold-start intents are never dropped.
      bool uiReady = false;
      for (int i = 0; i < 15; i++) {
        if (!mounted) return;
        if (navigatorKey.currentContext != null &&
            pageNavigationFrameworkKey.currentState != null) {
          uiReady = true;
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      if (!uiReady) return;

      List<dynamic> rawTexts = const [];
      try {
        rawTexts = await ReceiptOcrPipeline.shareChannel
                .invokeMethod<List<dynamic>>('consumePendingSharedTexts') ??
            const [];
      } catch (_) {
        return;
      }
      if (rawTexts.isEmpty) return;

      String? sharedMapText;
      for (final item in rawTexts.reversed) {
        final candidate = item?.toString().trim() ?? '';
        if (candidate.isNotEmpty &&
            MultiSourcePoiService.looksLikeMapsLinkOrCoords(candidate)) {
          sharedMapText = candidate;
          break;
        }
      }
      if (sharedMapText == null) return;

      if (!FinaMapRuntime.instance.state.value.isLocationPickerAvailable) {
        try {
          await FinaMapRuntime.instance
              .refresh(db: database, manager: PluginManager(database));
        } catch (_) {}
      }

      if (!mounted) return;
      final ctx = navigatorKey.currentContext;
      if (ctx == null || !ctx.mounted) return;

      if (!FinaMapRuntime.instance.state.value.isLocationPickerAvailable) {
        ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
          const SnackBar(
            content:
                Text('Hãy bật plugin FinaMap để lưu địa điểm từ Google Maps.'),
          ),
        );
        return;
      }

      // Close any open modal/sub-route, switch straight to FinaMap tab, and
      // enqueue the shared link so FinaMapPage opens the Save Place sheet.
      navigatorKey.currentState?.popUntil((route) => route.isFirst);
      pageNavigationFrameworkKey.currentState?.changePage(kFinaMapPageIndex);
      FinaMapRuntime.instance.enqueueSharedMapLink(sharedMapText);
    } finally {
      _isDrainingSharedMaps = false;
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
          await _drainSharedMapsLinks();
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

@pragma('vm:entry-point')
Future<void> ezwalletAiDailyBriefBackgroundSync() =>
    DailyBriefService.runBackgroundScheduledBrief();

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
      child: InitializeLocalizations(
        child: RestartApp(
          child: InitializeApp(key: appStateKey),
        ),
      ),
    );
  }
}

