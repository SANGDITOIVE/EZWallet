const String kAiCopilotPluginId = 'ai-copilot';
const String kAiCopilotTabKey = 'aiCopilot';
const int kAiCopilotPageIndex = 21;

/// Raised per-plugin storage quotas inside `PluginStorageEntries`
/// (exact same pattern as FinaMap; keeps per-value limit at 64 KiB).
const int kAiCopilotMaxKeys = 5000;
const int kAiCopilotMaxTotalBytes = 4 * 1024 * 1024; // 4 MiB UTF-8

/// Per-entity storage key layout in `PluginStorageEntries`.
const String kAiCopilotKeyProfile = 'pref:profile';
const String kAiCopilotKeyExecutionMode = 'pref:execution_mode';
const String kAiCopilotPrefixAgent = 'ag:';
const String kAiCopilotPrefixReport = 'rp:';
const String kAiCopilotPrefixSession = 'cs:';
const String kAiCopilotPrefixMessage = 'cm:';
const String kAiCopilotPrefixDismissed = 'di:';

const int kAiCopilotMaxUnpinnedReports = 60;
const int kAiCopilotMaxMessagesPerSession = 120;

/// Device-local SharedPreferences keys (excluded from Drive settings backup).
const String kAiCopilotDevicePrefPrefix = 'ai_copilot_device_';
const String kAiCopilotPrefDeltaSyncEnabled =
    'ai_copilot_device_delta_sync_enabled';
const String kAiCopilotPrefSyncDisclosed = 'ai_copilot_device_sync_disclosed';
const String kAiCopilotPrefHideSensitiveNotes =
    'ai_copilot_device_hide_sensitive_notes';
const String kAiCopilotPrefTokenSaver = 'ai_copilot_device_token_saver';
const String kAiCopilotPrefDailyBriefCache =
    'ai_copilot_device_daily_brief_cache_v1';
const String kAiCopilotPrefScheduleConfig = 'ai_copilot_device_schedule_v1';
const String kAiCopilotPrefLastAgentId = 'ai_copilot_device_last_agent_id';
const String kAiCopilotPrefHomeWidgetFields =
    'ai_copilot_device_home_widget_fields_v1';

const List<String> kAiCopilotAllHomeWidgetFields = <String>[
  'today_remaining',
  'month_remaining',
  'today_spent',
  'upcoming_bills',
  'data_issues',
  'short_tip',
];

const List<String> kAiCopilotDefaultHomeWidgetFields = <String>[
  'today_remaining',
  'month_remaining',
  'upcoming_bills',
  'short_tip',
];

/// Canonical agent module identifiers enforced by local query tools.
const List<String> kAiCopilotAllModules = <String>[
  'summary',
  'transactions',
  'budgets',
  'wallets',
  'upcoming',
  'goals',
  'loans',
  'stocks',
];
