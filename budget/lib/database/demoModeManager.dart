import 'dart:async';

import 'package:budget/database/demo_feature_tour.dart';
import 'package:budget/database/generatePreviewData.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/notificationsSettings.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persisted legal policy consent metadata (`policyVersion` + ISO-8601 `acceptedAt`).
class PolicyConsentPrefs {
  const PolicyConsentPrefs._();

  static const String currentPolicyVersion = '1.0.0';
  static const String prefPolicyVersionKey = 'onboarding_policy_version_v1';
  static const String prefAcceptedAtKey = 'onboarding_policy_accepted_at_v1';

  static String? getAcceptedVersion(SharedPreferences? prefs) =>
      prefs?.getString(prefPolicyVersionKey);

  static String? getAcceptedAt(SharedPreferences? prefs) =>
      prefs?.getString(prefAcceptedAtKey);

  static bool hasAcceptedCurrentPolicy(SharedPreferences? prefs) {
    final version = getAcceptedVersion(prefs);
    return version != null && version == currentPolicyVersion;
  }

  static Future<void> recordAcceptance(
    SharedPreferences? prefs, {
    String version = currentPolicyVersion,
    DateTime? acceptedAt,
  }) async {
    if (prefs == null) return;
    await prefs.setString(prefPolicyVersionKey, version);
    await prefs.setString(
      prefAcceptedAtKey,
      (acceptedAt ?? DateTime.now()).toUtc().toIso8601String(),
    );
  }
}

/// Manages strictly isolated Preview Demo mode backed by its own SQLite file
/// (`demo_db.sqlite`), completely separated from the user's real `db.sqlite`.
///
/// Safety guarantees:
/// - Writes never touch `db.sqlite` while demo mode is active.
/// - `demo_mode_active_v1` is persisted before swapping DBs so if the OS kills
///   the app mid-demo, the next cold start deletes `demo_db.sqlite` cleanly and
///   returns the user to their saved onboarding step.
/// - Drive sync, real notification reader, backup/export, live stock market
///   calls, anonymous telemetry signals, and real AI API calls are all blocked
///   whenever [isActive] is `true`.
class DemoModeManager {
  DemoModeManager._();

  static const String demoDbName = 'demo_db';
  static const String realDbName = 'db';

  static const String demoModeActiveKey = 'demo_mode_active_v1';
  static const String demoReturnStepKey = 'demo_return_step_v1';
  static const String demoReturnFeatureIndexKey =
      'demo_return_feature_index_v1';
  static const String demoPendingOnboardingJumpKey =
      'demo_pending_onboarding_jump_v1';
  static const String demoPendingFeatureIndexKey =
      'demo_pending_feature_index_v1';
  static const String demoSavedSelectedWalletPkKey =
      'demo_saved_selected_wallet_pk_v1';

  /// Live notifier consumed by the pinned Demo Banner & root navigation shell.
  static final ValueNotifier<bool> activeNotifier = ValueNotifier<bool>(false);

  /// Requested onboarding step index to restore after exiting Demo Mode.
  static final ValueNotifier<int?> pendingOnboardingStepNotifier =
      ValueNotifier<int?>(null);

  /// Requested feature slide index (`0..5`) to restore when returning to Step 1.
  static final ValueNotifier<int?> pendingOnboardingFeatureIndexNotifier =
      ValueNotifier<int?>(null);

  /// Currently selected interactive feature tour inside Demo Mode (driven in Step 9).
  static final ValueNotifier<DemoFeatureTour?> activeTourNotifier =
      ValueNotifier<DemoFeatureTour?>(null);

  /// Set of feature tours completed within the current Demo Mode session.
  static final ValueNotifier<Set<DemoFeatureTour>> completedToursNotifier =
      ValueNotifier<Set<DemoFeatureTour>>(<DemoFeatureTour>{});

  static void startFeatureTour(DemoFeatureTour tour) {
    activeTourNotifier.value = tour;
  }

  static void clearActiveTour() {
    activeTourNotifier.value = null;
  }

  static void markTourCompleted(DemoFeatureTour tour) {
    final next = Set<DemoFeatureTour>.from(completedToursNotifier.value)
      ..add(tour);
    completedToursNotifier.value = next;
  }

  /// Callback installed by `main.dart` to rebuild `ProviderScope` with the new
  /// `database` instance after swapping between `db.sqlite` and `demo_db.sqlite`.
  static VoidCallback? onDatabaseSwapped;

  /// Optional test override hooks.
  @visibleForTesting
  static Future<FinanceDatabase> Function(String dbName)? constructDbOverride;
  @visibleForTesting
  static Future<void> Function(String dbName)? deleteDbOverride;

  /// Synchronous check safe to call inside guards, widgets, and services.
  static bool get isActive {
    if (activeNotifier.value) return true;
    try {
      return sharedPreferences.getBool(demoModeActiveKey) == true;
    } catch (_) {
      return false;
    }
  }

  /// Syncs in-memory notifier with persisted flag without mutating files.
  static bool readPersistedFlag(SharedPreferences? prefs) =>
      prefs?.getBool(demoModeActiveKey) == true;

  /// Called on cold start before UI renders. If the previous session was killed
  /// while inside Demo Mode, deletes `demo_db.sqlite`, clears the flag, and
  /// queues returning to the onboarding step the user entered demo from.
  static Future<bool> recoverIfKilledDuringDemo(
    SharedPreferences prefs,
  ) async {
    final wasActive = prefs.getBool(demoModeActiveKey) == true;
    if (!wasActive) {
      activeNotifier.value = false;
      return false;
    }

    final savedStep = prefs.getInt(demoReturnStepKey) ?? 0;
    final savedFeatureIndex = prefs.getInt(demoReturnFeatureIndexKey) ?? 0;
    final targetFeatureIndex = savedStep == 1
        ? savedFeatureIndex.clamp(0, DemoFeatureTour.values.length - 1)
        : 0;
    try {
      final deleteFn = deleteDbOverride ?? deleteDbFiles;
      await deleteFn(demoDbName);
    } catch (e) {
      debugPrint('Demo recovery cleanup warning: $e');
    }
    await prefs.setBool(demoModeActiveKey, false);
    await prefs.setInt(demoPendingOnboardingJumpKey, savedStep);
    await prefs.setInt(demoPendingFeatureIndexKey, targetFeatureIndex);
    final savedWalletPk = prefs.getString(demoSavedSelectedWalletPkKey);
    if (savedWalletPk != null) {
      appStateSettings['selectedWalletPk'] = savedWalletPk;
      await prefs.remove(demoSavedSelectedWalletPkKey);
    }
    activeNotifier.value = false;
    pendingOnboardingStepNotifier.value = savedStep;
    pendingOnboardingFeatureIndexNotifier.value = targetFeatureIndex;
    activeTourNotifier.value = null;
    completedToursNotifier.value = <DemoFeatureTour>{};
    // Ensure in-memory legacy setting is false too.
    appStateSettings['previewDemo'] = false;
    return true;
  }

  /// Consumes a one-shot onboarding step jump (e.g. after demo exit/recovery).
  static int consumePendingOnboardingStep(
    SharedPreferences? prefs, {
    int fallback = 0,
  }) {
    final fromNotifier = pendingOnboardingStepNotifier.value;
    pendingOnboardingStepNotifier.value = null;
    final fromPrefs = prefs?.getInt(demoPendingOnboardingJumpKey);
    if (prefs != null && fromPrefs != null) {
      unawaited(prefs.remove(demoPendingOnboardingJumpKey));
    }
    final resolved = fromNotifier ?? fromPrefs ?? fallback;
    return resolved < 0 ? 0 : resolved;
  }

  /// Consumes a one-shot feature slide index (`0..5`) when returning to Step 1.
  static int consumePendingOnboardingFeatureIndex(
    SharedPreferences? prefs, {
    int fallback = 0,
  }) {
    final fromNotifier = pendingOnboardingFeatureIndexNotifier.value;
    pendingOnboardingFeatureIndexNotifier.value = null;
    final fromPrefs = prefs?.getInt(demoPendingFeatureIndexKey);
    if (prefs != null && fromPrefs != null) {
      unawaited(prefs.remove(demoPendingFeatureIndexKey));
    }
    final resolved = fromNotifier ?? fromPrefs ?? fallback;
    return resolved < 0 ? 0 : resolved;
  }

  /// Enters strictly isolated Demo Mode:
  /// 1. Persists `demo_mode_active_v1 = true`, `demo_return_step_v1`, and
  ///    `demo_return_feature_index_v1`.
  /// 2. Deletes any leftover `demo_db.sqlite` and closes real `db.sqlite`.
  /// 3. Opens a fresh `demo_db.sqlite` and seeds Vietnamese/VND sample data.
  /// 4. Notifies root `ProviderScope` to rebind all Riverpod streams.
  static Future<void> enterDemoMode({
    required int returnStep,
    int returnFeatureIndex = 0,
    DemoFeatureTour? initialTour,
    bool? isVietnamese,
    SharedPreferences? prefs,
  }) async {
    final sp = prefs ?? sharedPreferences;
    final constructFn = constructDbOverride ?? constructDb;
    final deleteFn = deleteDbOverride ?? deleteDbFiles;

    final clampedFeatureIndex =
        returnFeatureIndex.clamp(0, DemoFeatureTour.values.length - 1);

    if (!sp.containsKey(demoSavedSelectedWalletPkKey)) {
      await sp.setString(
        demoSavedSelectedWalletPkKey,
        (appStateSettings['selectedWalletPk'] ?? '0').toString(),
      );
    }
    await sp.setInt(demoReturnStepKey, returnStep);
    await sp.setInt(demoReturnFeatureIndexKey, clampedFeatureIndex);
    await sp.setBool(demoModeActiveKey, true);
    activeNotifier.value = true;
    completedToursNotifier.value = <DemoFeatureTour>{};
    activeTourNotifier.value = initialTour;
    appStateSettings['previewDemo'] = true;
    appStateSettings['selectedWalletPk'] = 'demo-wallet-cash';

    try {
      await cancelUpcomingTransactionsNotification()
          .timeout(const Duration(seconds: 3));
    } catch (_) {}

    // Safely release real DB handles before swapping global `database`.
    try {
      await database.close().timeout(const Duration(seconds: 3));
    } catch (_) {}

    try {
      await deleteFn(demoDbName);
    } catch (e) {
      debugPrint('Could not delete previous demo DB: $e');
    }

    final resolvedVi = isVietnamese ?? _inferVietnameseFromPrefs(sp);
    database = await constructFn(demoDbName);
    await seedVietnameseDemoDatabase(database, isVietnamese: resolvedVi);

    onDatabaseSwapped?.call();
  }

  static bool _inferVietnameseFromPrefs(SharedPreferences sp) {
    final saved = appStateSettings['locale']?.toString();
    if (saved == 'vi') return true;
    if (saved == 'en') return false;
    final easy = sp.getString('locale');
    if (easy != null && easy.startsWith('vi')) return true;
    if (easy != null && easy.startsWith('en')) return false;
    return PlatformDispatcher.instance.locale.languageCode == 'vi';
  }

  /// Exits Demo Mode cleanly:
  /// 1. Closes and deletes `demo_db.sqlite`.
  /// 2. Re-opens real `db.sqlite` untouched.
  /// 3. Clears `demo_mode_active_v1`.
  /// 4. If [startUsingApp] is `false` ("Thoát demo"), returns to saved step.
  ///    If [startUsingApp] is `true` ("Bắt đầu dùng thật"), jumps to Step 5
  ///    (index 4: Create wallet) when policy is already accepted, otherwise
  ///    jumps to Step 3 (index 2: Policy & consent).
  static Future<int> exitDemoMode({
    required bool startUsingApp,
    SharedPreferences? prefs,
  }) async {
    final sp = prefs ?? sharedPreferences;
    final constructFn = constructDbOverride ?? constructDb;
    final deleteFn = deleteDbOverride ?? deleteDbFiles;

    final savedStep = sp.getInt(demoReturnStepKey) ?? 0;
    final savedFeatureIndex = sp.getInt(demoReturnFeatureIndexKey) ?? 0;
    final targetStep = startUsingApp
        ? (PolicyConsentPrefs.hasAcceptedCurrentPolicy(sp) ? 4 : 2)
        : savedStep;
    final targetFeatureIndex = (!startUsingApp && savedStep == 1)
        ? savedFeatureIndex.clamp(0, DemoFeatureTour.values.length - 1)
        : 0;

    try {
      await database.close().timeout(const Duration(seconds: 3));
    } catch (_) {}

    try {
      await deleteFn(demoDbName);
    } catch (e) {
      debugPrint('Could not delete demo DB on exit: $e');
    }

    database = await constructFn(realDbName);

    await sp.setBool(demoModeActiveKey, false);
    await sp.setInt(demoPendingOnboardingJumpKey, targetStep);
    await sp.setInt(demoPendingFeatureIndexKey, targetFeatureIndex);
    final savedWalletPk = sp.getString(demoSavedSelectedWalletPkKey);
    if (savedWalletPk != null) {
      appStateSettings['selectedWalletPk'] = savedWalletPk;
      await sp.remove(demoSavedSelectedWalletPkKey);
    }
    activeNotifier.value = false;
    pendingOnboardingStepNotifier.value = targetStep;
    pendingOnboardingFeatureIndexNotifier.value = targetFeatureIndex;
    activeTourNotifier.value = null;
    completedToursNotifier.value = <DemoFeatureTour>{};
    appStateSettings['previewDemo'] = false;

    onDatabaseSwapped?.call();
    return targetStep;
  }
}
