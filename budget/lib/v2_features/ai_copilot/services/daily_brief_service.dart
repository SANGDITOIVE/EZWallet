import 'dart:convert';

import 'package:budget/database/tables.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/struct/notificationsGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/ai_copilot/engines/ai_ledger_fact_engine.dart';
import 'package:budget/v2_features/ai_copilot/l10n/ai_copilot_l10n.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_agent_models.dart';
import 'package:budget/v2_features/ai_copilot/models/ai_copilot_constants.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_orchestrator.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_runtime.dart';
import 'package:budget/v2_features/ai_copilot/services/ai_copilot_storage_repository.dart';
import 'package:budget/v2_features/widgets/widget_snapshot_models.dart';
import 'package:budget/v2_features/widgets/widget_snapshot_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Coordinates the AI Daily Brief (in-app Home card, 4×2 Android home-screen
/// widget, local cache, and optional morning/evening background refresh).
///
/// Strictly gated on the official `ai-copilot` plugin lifecycle: when disabled
/// or uninstalled, background schedules are cancelled and widgets display a
/// clean prompt to open the Plugin Store.
class DailyBriefService {
  DailyBriefService._();

  static const MethodChannel _widgetChannel =
      MethodChannel('com.sangditoive.ezwallet/v2_widgets');
  static const int _notificationId = 9401;

  static void wireRuntimeHooks() {
    AiCopilotRuntime.instance.onDeactivatedCallback = () async {
      await cancelNativeSchedule();
      WidgetSyncCoordinator.scheduleRefresh(
        delay: const Duration(milliseconds: 150),
      );
    };
  }

  // ---------------------------------------------------------------------------
  // Device-local schedule & cache helpers (excluded from Drive settings backup)
  // ---------------------------------------------------------------------------

  static DailyBriefScheduleConfig loadSchedule([SharedPreferences? prefs]) {
    final p = prefs ?? _safeGlobalPrefs();
    if (p == null) return const DailyBriefScheduleConfig();
    final raw = p.getString(kAiCopilotPrefScheduleConfig);
    if (raw == null || raw.trim().isEmpty) {
      return const DailyBriefScheduleConfig();
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return DailyBriefScheduleConfig.fromJson(
          Map<String, dynamic>.from(decoded),
        );
      }
    } catch (_) {}
    return const DailyBriefScheduleConfig();
  }

  static Future<void> saveSchedule(
    DailyBriefScheduleConfig config, {
    SharedPreferences? prefs,
    bool syncNative = true,
  }) async {
    final p = prefs ?? await SharedPreferences.getInstance();
    await p.setString(kAiCopilotPrefScheduleConfig, jsonEncode(config.toJson()));
    try {
      await sharedPreferences.setString(
        kAiCopilotPrefScheduleConfig,
        jsonEncode(config.toJson()),
      );
    } catch (_) {}
    if (syncNative) {
      if (config.enabled && AiCopilotRuntime.instance.isAvailable) {
        await syncScheduleWithNative(config);
      } else {
        await cancelNativeSchedule();
      }
    }
  }

  static DailyBriefSnapshot? loadCachedBrief([SharedPreferences? prefs]) {
    final p = prefs ?? _safeGlobalPrefs();
    if (p == null) return null;
    final raw = p.getString(kAiCopilotPrefDailyBriefCache);
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return DailyBriefSnapshot.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return null;
  }

  static Future<void> _saveCachedBrief(
    DailyBriefSnapshot brief, [
    SharedPreferences? prefs,
  ]) async {
    final p = prefs ?? await SharedPreferences.getInstance();
    await p.setString(kAiCopilotPrefDailyBriefCache, jsonEncode(brief.toJson()));
    try {
      await sharedPreferences.setString(
        kAiCopilotPrefDailyBriefCache,
        jsonEncode(brief.toJson()),
      );
    } catch (_) {}
  }

  /// Clears today's cached AI narrative so the next Today/Widget refresh
  /// recomputes a fresh summary consistent with current bills and budgets.
  static Future<void> invalidateCachedNarrative([
    SharedPreferences? prefs,
  ]) async {
    try {
      final p = prefs ?? _safeGlobalPrefs() ?? await SharedPreferences.getInstance();
      await p.remove(kAiCopilotPrefDailyBriefCache);
    } catch (_) {}
    try {
      await sharedPreferences.remove(kAiCopilotPrefDailyBriefCache);
    } catch (_) {}
  }

  static bool _narrativeMentionsOverdue(DailyBriefSnapshot cached) {
    final text = '${cached.headline} ${cached.advice}'.toLowerCase();
    return text.contains('quá hạn') ||
        text.contains('qua han') ||
        text.contains('overdue') ||
        text.contains('past due');
  }

  static String _dateKey(DateTime now) =>
      '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

  // ---------------------------------------------------------------------------
  // Native AlarmManager / WorkManager bridge
  // ---------------------------------------------------------------------------

  static Future<void> syncScheduleWithNative([
    DailyBriefScheduleConfig? configOverride,
  ]) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final cfg = configOverride ?? loadSchedule();
    try {
      await _widgetChannel.invokeMethod<bool>('configureAiBriefSchedule', {
        'enabled': cfg.enabled,
        'morningHour': cfg.morningHour,
        'morningMinute': cfg.morningMinute,
        'eveningHour': cfg.eveningHour,
        'eveningMinute': cfg.eveningMinute,
      });
    } catch (_) {}
  }

  static Future<void> cancelNativeSchedule() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _widgetChannel.invokeMethod<bool>('cancelAiBriefSchedule');
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // Refresh APIs
  // ---------------------------------------------------------------------------

  /// Instant 0-token numeric update preserving any same-day AI narrative.
  static Future<DailyBriefSnapshot?> refreshNumericOnly(
    FinanceDatabase db,
    AllWallets allWallets, {
    SharedPreferences? prefs,
    Map<String, dynamic>? settings,
    DateTime? now,
    bool scheduleWidget = true,
  }) async {
    final active = await AiCopilotRuntime.isPluginActiveInDb(db);
    if (!active) return null;

    final currentNow = now ?? DateTime.now();
    final todayKey = _dateKey(currentNow);
    final profile = await AiCopilotStorageRepository(db).getProfile();
    final facts = await AiLedgerFactEngine.buildDailyBriefFacts(
      db,
      allWallets,
      profile: profile,
      settings: settings,
      now: currentNow,
    );

    final cached = loadCachedBrief(prefs);
    final overdueCleared = cached != null &&
        facts.overdueBills.isEmpty &&
        _narrativeMentionsOverdue(cached);
    final keepCachedNarrative = cached != null &&
        cached.dateKey == todayKey &&
        cached.headline.isNotEmpty &&
        !overdueCleared &&
        cached.hasBudget == facts.hasBudget;

    final localNarrative = await AiCopilotOrchestrator(
      db: db,
      prefs: prefs,
      nowProvider: () => currentNow,
    ).generateDailyBrief(
      facts: facts,
      profile: profile,
      forceLocalOnly: true,
    );

    final next = DailyBriefSnapshot(
      dateKey: todayKey,
      slot: keepCachedNarrative ? cached.slot : 'local',
      statusLevel: facts.statusLevel,
      hasBudget: facts.hasBudget,
      budgetLimit: facts.budgetLimit,
      monthSpent: facts.monthSpent,
      budgetRemaining: facts.budgetRemaining,
      safeDailyAllowance: facts.safeDailyAllowance,
      todaySpent: facts.todaySpent,
      todayRemaining: facts.todayRemaining,
      daysLeftInPeriod: facts.daysLeftInPeriod,
      headline: keepCachedNarrative ? cached.headline : localNarrative.headline,
      advice: keepCachedNarrative ? cached.advice : localNarrative.actionTip,
      usedAi: keepCachedNarrative ? cached.usedAi : false,
      tokensUsed: keepCachedNarrative ? cached.tokensUsed : 0,
      updatedAt: currentNow.toUtc(),
    );

    await _saveCachedBrief(next, prefs);
    if (scheduleWidget) {
      WidgetSyncCoordinator.scheduleRefresh();
    }
    return next;
  }

  /// Full brief refresh (deduped once per `YYYY-MM-DD:<slot>` unless `forceAi`).
  static Future<DailyBriefSnapshot?> refreshFullBrief(
    FinanceDatabase db,
    AllWallets allWallets, {
    required String slot,
    bool forceAi = false,
    bool allowNotification = false,
    SharedPreferences? prefs,
    AiCopilotOrchestrator? orchestratorOverride,
    Map<String, dynamic>? settings,
    DateTime? now,
  }) async {
    final active = await AiCopilotRuntime.isPluginActiveInDb(db);
    if (!active) return null;

    final currentNow = now ?? DateTime.now();
    final todayKey = _dateKey(currentNow);
    final cached = loadCachedBrief(prefs);
    if (!forceAi &&
        cached != null &&
        cached.dateKey == todayKey &&
        cached.slot == slot &&
        cached.usedAi) {
      return cached;
    }

    final repo = AiCopilotStorageRepository(db);
    final profile = await repo.getProfile();
    final coach = await repo.getAgent('daily_brief_coach');
    final facts = await AiLedgerFactEngine.buildDailyBriefFacts(
      db,
      allWallets,
      profile: profile,
      settings: settings,
      now: currentNow,
    );

    final activePrefs = prefs ?? _safeGlobalPrefs();
    final orchestrator = orchestratorOverride ??
        AiCopilotOrchestrator(
          db: db,
          prefs: activePrefs,
          nowProvider: () => currentNow,
        );
    final narrative = await orchestrator.generateDailyBrief(
      facts: facts,
      profile: profile,
      agent: coach,
    );

    final snapshot = DailyBriefSnapshot(
      dateKey: todayKey,
      slot: slot,
      statusLevel: facts.statusLevel,
      hasBudget: facts.hasBudget,
      budgetLimit: facts.budgetLimit,
      monthSpent: facts.monthSpent,
      budgetRemaining: facts.budgetRemaining,
      safeDailyAllowance: facts.safeDailyAllowance,
      todaySpent: facts.todaySpent,
      todayRemaining: facts.todayRemaining,
      daysLeftInPeriod: facts.daysLeftInPeriod,
      headline: narrative.headline,
      advice: narrative.actionTip.isNotEmpty
          ? narrative.actionTip
          : narrative.summary,
      usedAi: narrative.usedAi,
      tokensUsed: narrative.tokensUsed,
      updatedAt: currentNow.toUtc(),
    );

    await _saveCachedBrief(snapshot, activePrefs);
    WidgetSyncCoordinator.scheduleRefresh();

    if (allowNotification) {
      final cfg = loadSchedule(activePrefs);
      if (cfg.notificationsEnabled) {
        await _showBriefNotification(snapshot);
      }
    }
    return snapshot;
  }

  static Future<void> _showBriefNotification(DailyBriefSnapshot brief) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final l = AiCopilotL10n.current;
    try {
      final androidDetails = AndroidNotificationDetails(
        'ezwallet_ai_daily_brief',
        l.t('Trợ lý hôm nay', 'Assistant Today'),
        channelDescription: l.t(
          'Bản tin chi tiêu hằng ngày từ Trợ lý',
          'Daily spending brief from Assistant',
        ),
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      );
      await flutterLocalNotificationsPlugin.show(
        _notificationId,
        brief.headline.isNotEmpty
            ? brief.headline
            : l.t('Bản tin chi tiêu hôm nay', 'Today\'s spending brief'),
        brief.advice,
        NotificationDetails(android: androidDetails),
        payload: 'ai_daily_brief',
      );
    } catch (_) {}
  }

  /// Builds the `aiBrief` slice inside `WidgetSnapshot` for the Android 4×2 widget.
  static Future<WidgetAiBriefData> buildWidgetAiBriefData(
    FinanceDatabase db,
    AllWallets allWallets, {
    Map<String, dynamic>? settings,
    DateTime? now,
    WidgetMoneyFormatter? moneyFormatter,
    SharedPreferences? prefs,
  }) async {
    final active = await AiCopilotRuntime.isPluginActiveInDb(db);
    if (!active) {
      return const WidgetAiBriefData.inactive();
    }

    final currentNow = now ?? DateTime.now();
    final todayKey = _dateKey(currentNow);
    final fmt = moneyFormatter ?? WidgetSnapshotBuilder.defaultFormatMoney;
    final profile = await AiCopilotStorageRepository(db).getProfile();
    final facts = await AiLedgerFactEngine.buildDailyBriefFacts(
      db,
      allWallets,
      profile: profile,
      settings: settings,
      now: currentNow,
    );

    final cached = loadCachedBrief(prefs);
    final hasSameDayCache =
        cached != null && cached.dateKey == todayKey && cached.advice.isNotEmpty;

    final l = AiCopilotL10n.current;
    final String slotLabel = hasSameDayCache
        ? (cached.slot == 'morning'
            ? l.t('Sáng', 'Morning')
            : cached.slot == 'evening'
                ? l.t('Tối', 'Evening')
                : (cached.usedAi ? 'AI' : l.t('Hôm nay', 'Today')))
        : l.t('Hôm nay', 'Today');

    final String headline = hasSameDayCache
        ? cached.headline
        : (facts.hasBudget
            ? (facts.statusLevel == 'over'
                ? l.t('Vượt hạn mức dự kiến', 'Projected over limit')
                : facts.statusLevel == 'warn'
                    ? l.t('Cần kiểm soát nhịp chi', 'Watch your spending pace')
                    : l.t('Nhịp chi tiêu an toàn', 'Spending pace on track'))
            : l.t('Chưa đặt hạn mức tháng', 'No monthly limit set'));

    final String advice = hasSameDayCache
        ? cached.advice
        : (facts.hasBudget
            ? l.t(
                'Còn ${facts.daysLeftInPeriod} ngày · Mức an toàn ${fmt(allWallets, facts.safeDailyAllowance, compact: true)}/ngày',
                '${facts.daysLeftInPeriod} days left · Safe ${fmt(allWallets, facts.safeDailyAllowance, compact: true)}/day',
              )
            : l.t(
                'Chạm để đặt hạn mức và nhận gợi ý chi tiêu.',
                'Tap to set a limit and get daily spending tips.',
              ));

    return WidgetAiBriefData(
      pluginActive: true,
      hasBudget: facts.hasBudget,
      statusLevel: facts.statusLevel,
      slotLabel: slotLabel,
      safeDailyFormatted: fmt(allWallets, facts.safeDailyAllowance, compact: true),
      todaySpentFormatted: fmt(allWallets, facts.todaySpent, compact: true),
      monthRemainingFormatted: fmt(allWallets, facts.budgetRemaining, compact: true),
      budgetUsedPct: facts.budgetPercentUsed,
      headline: headline,
      advice: advice,
      usedAi: hasSameDayCache && cached.usedAi,
    );
  }

  /// Headless background entrypoint called by `AiDailyBriefSyncWorker`.
  @pragma('vm:entry-point')
  static Future<void> runBackgroundScheduledBrief() async {
    WidgetsFlutterBinding.ensureInitialized();
    try {
      sharedPreferences = await SharedPreferences.getInstance();
      await loadCurrencyJSON();
      final Map<String, dynamic> settings = await getDefaultPreferences();
      final String? stored = sharedPreferences.getString('userSettings');
      if (stored != null && stored.isNotEmpty) {
        try {
          final decoded = jsonDecode(stored);
          if (decoded is Map<String, dynamic>) {
            settings.addAll(decoded);
          }
        } catch (_) {}
      }
      appStateSettings = settings;
      database = await constructDb('db');

      final active = await AiCopilotRuntime.isPluginActiveInDb(database);
      if (active) {
        final wallets = await database.getAllWallets();
        final allWallets = AllWallets(
          list: wallets,
          indexedByPk: {for (final w in wallets) w.walletPk: w},
        );
        final now = DateTime.now();
        final slot = now.hour < 14 ? 'morning' : 'evening';
        await refreshFullBrief(
          database,
          allWallets,
          slot: slot,
          forceAi: false,
          allowNotification: true,
          prefs: sharedPreferences,
          settings: settings,
          now: now,
        );
      } else {
        await cancelNativeSchedule();
      }

      await WidgetSyncCoordinator.refreshAndBroadcast(
        dbOverride: database,
        settingsOverride: settings,
      );
      await database.close();
    } catch (e) {
      debugPrint('ezwalletAiDailyBriefBackgroundSync failed: $e');
    }
  }

  static SharedPreferences? _safeGlobalPrefs() {
    try {
      return sharedPreferences;
    } catch (_) {
      return null;
    }
  }
}
