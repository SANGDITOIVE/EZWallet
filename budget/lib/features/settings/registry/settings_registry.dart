// Path: lib/features/settings/registry/settings_registry.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The 8 top-level Hubs in the redesigned EZWallet Settings Control Center.
enum SettingHub {
  appearance('appearance', 'settings_v3.hub.appearance'),
  automation('automation', 'settings_v3.hub.automation'),
  dataSync('data_sync', 'settings_v3.hub.data_sync'),
  aiAssistant('ai_assistant', 'settings_v3.hub.ai_assistant'),
  security('security', 'settings_v3.hub.security'),
  general('general', 'settings_v3.hub.general'),
  tools('tools', 'settings_v3.hub.tools'),
  about('about', 'settings_v3.hub.about');

  const SettingHub(this.id, this.titleKey);

  final String id;
  final String titleKey;

  IconData get icon {
    switch (this) {
      case SettingHub.appearance:
        return Icons.palette_outlined;
      case SettingHub.automation:
        return Icons.notifications_active_outlined;
      case SettingHub.dataSync:
        return Icons.cloud_sync_outlined;
      case SettingHub.aiAssistant:
        return Icons.auto_awesome_outlined;
      case SettingHub.security:
        return Icons.shield_outlined;
      case SettingHub.general:
        return Icons.tune_rounded;
      case SettingHub.tools:
        return Icons.handyman_outlined;
      case SettingHub.about:
        return Icons.info_outline_rounded;
    }
  }
}

/// Optional predicate context for conditional visibility evaluation.
@immutable
class SettingVisibilityContext {
  const SettingVisibilityContext({
    required this.isPro,
    required this.isWeb,
    required this.isIOS,
    required this.isAndroid,
    required this.isFullScreen,
    this.biometricsAvailableOrLocked = true,
    this.hasMultipleWallets = true,
    this.hasMultipleCurrencies = true,
    this.askForTransactionTitle = true,
    this.notificationsEnabled = true,
    this.canInstallPackages = true,
    this.legacyAutoEmailEnabled = false,
    this.legacyNotifDebugEnabled = false,
  });

  final bool isPro;
  final bool isWeb;
  final bool isIOS;
  final bool isAndroid;
  final bool isFullScreen;
  final bool biometricsAvailableOrLocked;
  final bool hasMultipleWallets;
  final bool hasMultipleCurrencies;
  final bool askForTransactionTitle;
  final bool notificationsEnabled;
  final bool canInstallPackages;
  final bool legacyAutoEmailEnabled;
  final bool legacyNotifDebugEnabled;
}

typedef SettingVisibilityPredicate = bool Function(
  SettingVisibilityContext ctx,
);

/// Single source of truth descriptor for a setting item.
/// Both hub pages and search results are backed by [SettingsRegistry],
/// guaranteeing zero duplication.
@immutable
class SettingDescriptor {
  const SettingDescriptor({
    required this.id,
    required this.titleKey,
    this.descriptionKey,
    required this.hub,
    this.tabIndex = 0,
    this.keywords = const <String>[],
    this.storageKeys = const <String>[],
    this.visibility,
    this.requiresRestart = false,
  });

  final String id;
  final String titleKey;
  final String? descriptionKey;
  final SettingHub hub;

  /// Optional segmented tab index inside the hub page (e.g. Data & Sync tabs).
  final int tabIndex;

  /// Bilingual search synonyms (vi + en, with or without diacritics).
  final List<String> keywords;

  /// Backing storage keys in `appStateSettings` / `SharedPreferences` / OS.
  final List<String> storageKeys;

  /// Optional visibility predicate; if null, always visible.
  final SettingVisibilityPredicate? visibility;

  final bool requiresRestart;

  bool isVisible(SettingVisibilityContext ctx) =>
      visibility == null || visibility!(ctx);
}

/// Result of a search query against [SettingsRegistry].
@immutable
class SettingSearchHit {
  const SettingSearchHit({
    required this.descriptor,
    required this.score,
  });

  final SettingDescriptor descriptor;
  final int score;
}

/// Strips Vietnamese diacritics and lowercases text for accent-insensitive search.
String stripVietnameseDiacritics(String input) {
  if (input.isEmpty) return '';
  final StringBuffer out = StringBuffer();
  for (int i = 0; i < input.length; i++) {
    final String ch = input[i];
    out.write(_viDiacriticMap[ch] ?? ch);
  }
  return out.toString().toLowerCase();
}

/// Normalizes a string for token matching: strips diacritics, lowercases,
/// replaces punctuation with spaces, and collapses whitespace.
String normalizeSearchText(String input) {
  final String stripped = stripVietnameseDiacritics(input);
  return stripped
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');
}

/// Computes Damerau-Levenshtein edit distance (with early exit above [maxDist]).
int boundedEditDistance(String a, String b, {int maxDist = 1}) {
  if (a == b) return 0;
  final int lenA = a.length;
  final int lenB = b.length;
  if ((lenA - lenB).abs() > maxDist) return maxDist + 1;
  if (lenA == 0) return lenB;
  if (lenB == 0) return lenA;

  // Check single adjacent transposition (e.g. "bakcup" <-> "backup")
  if (lenA == lenB && maxDist >= 1) {
    final List<int> diffs = <int>[];
    for (int i = 0; i < lenA; i++) {
      if (a.codeUnitAt(i) != b.codeUnitAt(i)) {
        diffs.add(i);
        if (diffs.length > 2) break;
      }
    }
    if (diffs.length == 2 &&
        diffs[1] == diffs[0] + 1 &&
        a.codeUnitAt(diffs[0]) == b.codeUnitAt(diffs[1]) &&
        a.codeUnitAt(diffs[1]) == b.codeUnitAt(diffs[0])) {
      return 1;
    }
  }

  List<int> prev = List<int>.generate(lenB + 1, (int i) => i);
  List<int> curr = List<int>.filled(lenB + 1, 0);

  for (int i = 1; i <= lenA; i++) {
    curr[0] = i;
    int rowMin = curr[0];
    final int ca = a.codeUnitAt(i - 1);
    for (int j = 1; j <= lenB; j++) {
      final int cost = ca == b.codeUnitAt(j - 1) ? 0 : 1;
      final int del = prev[j] + 1;
      final int ins = curr[j - 1] + 1;
      final int sub = prev[j - 1] + cost;
      final int val = math.min(math.min(del, ins), sub);
      curr[j] = val;
      if (val < rowMin) rowMin = val;
    }
    if (rowMin > maxDist) return maxDist + 1;
    final List<int> tmp = prev;
    prev = curr;
    curr = tmp;
  }
  return prev[lenB];
}

const Map<String, String> _viDiacriticMap = <String, String>{
  'à': 'a', 'á': 'a', 'ả': 'a', 'ã': 'a', 'ạ': 'a',
  'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ẳ': 'a', 'ẵ': 'a', 'ặ': 'a',
  'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ẩ': 'a', 'ẫ': 'a', 'ậ': 'a',
  'À': 'a', 'Á': 'a', 'Ả': 'a', 'Ã': 'a', 'Ạ': 'a',
  'Ă': 'a', 'Ằ': 'a', 'Ắ': 'a', 'Ẳ': 'a', 'Ẵ': 'a', 'Ặ': 'a',
  'Â': 'a', 'Ầ': 'a', 'Ấ': 'a', 'Ẩ': 'a', 'Ẫ': 'a', 'Ậ': 'a',
  'đ': 'd', 'Đ': 'd',
  'è': 'e', 'é': 'e', 'ẻ': 'e', 'ẽ': 'e', 'ẹ': 'e',
  'ê': 'e', 'ề': 'e', 'ế': 'e', 'ể': 'e', 'ễ': 'e', 'ệ': 'e',
  'È': 'e', 'É': 'e', 'Ẻ': 'e', 'Ẽ': 'e', 'Ẹ': 'e',
  'Ê': 'e', 'Ề': 'e', 'Ế': 'e', 'Ể': 'e', 'Ễ': 'e', 'Ệ': 'e',
  'ì': 'i', 'í': 'i', 'ỉ': 'i', 'ĩ': 'i', 'ị': 'i',
  'Ì': 'i', 'Í': 'i', 'Ỉ': 'i', 'Ĩ': 'i', 'Ị': 'i',
  'ò': 'o', 'ó': 'o', 'ỏ': 'o', 'õ': 'o', 'ọ': 'o',
  'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ổ': 'o', 'ỗ': 'o', 'ộ': 'o',
  'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ở': 'o', 'ỡ': 'o', 'ợ': 'o',
  'Ò': 'o', 'Ó': 'o', 'Ỏ': 'o', 'Õ': 'o', 'Ọ': 'o',
  'Ô': 'o', 'Ồ': 'o', 'Ố': 'o', 'Ổ': 'o', 'Ỗ': 'o', 'Ộ': 'o',
  'Ơ': 'o', 'Ờ': 'o', 'Ớ': 'o', 'Ở': 'o', 'Ỡ': 'o', 'Ợ': 'o',
  'ù': 'u', 'ú': 'u', 'ủ': 'u', 'ũ': 'u', 'ụ': 'u',
  'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ử': 'u', 'ữ': 'u', 'ự': 'u',
  'Ù': 'u', 'Ú': 'u', 'Ủ': 'u', 'Ũ': 'u', 'Ụ': 'u',
  'Ư': 'u', 'Ừ': 'u', 'Ứ': 'u', 'Ử': 'u', 'Ữ': 'u', 'Ự': 'u',
  'ỳ': 'y', 'ý': 'y', 'ỷ': 'y', 'ỹ': 'y', 'ỵ': 'y',
  'Ỳ': 'y', 'Ý': 'y', 'Ỷ': 'y', 'Ỹ': 'y', 'Ỵ': 'y',
};

/// Central registry of every setting in EZWallet.
/// Every hub page and search result is backed by this list.
abstract final class SettingsRegistry {
  static final List<SettingDescriptor> all = <SettingDescriptor>[
    // ── 1. APPEARANCE & FEEL (Giao diện & Cảm giác) ─────────────────────────
    SettingDescriptor(
      id: 'appearance.app_style',
      titleKey: 'settings_v3.appearance.app_style',
      descriptionKey: 'settings_v3.appearance.pro_sub',
      hub: SettingHub.appearance,
      tabIndex: 0,
      storageKeys: const <String>['appStyle'],
      keywords: const <String>[
        'theme', 'style', 'classic', 'pro', 'giao dien', 'chu de', 'dien mao',
      ],
    ),
    SettingDescriptor(
      id: 'appearance.pro_style',
      titleKey: 'settings_v3.appearance.pro_style',
      descriptionKey: 'settings_v3.appearance.pocket_sub',
      hub: SettingHub.appearance,
      tabIndex: 0,
      storageKeys: const <String>['proStyle'],
      visibility: (ctx) => ctx.isPro,
      keywords: const <String>[
        'okx', 'pocket glass', 'pro style', 'phong cach', 'kinh mo', 'lime',
      ],
    ),
    SettingDescriptor(
      id: 'appearance.brightness',
      titleKey: 'settings_v3.appearance.brightness',
      hub: SettingHub.appearance,
      tabIndex: 0,
      storageKeys: const <String>[
        'appBrightness',
        'theme',
        'forceFullDarkBackground',
      ],
      keywords: const <String>[
        'dark', 'light', 'system', 'black', 'amoled', 'do sang', 'che do toi',
        'sang', 'toi', 'theme mode',
      ],
    ),
    SettingDescriptor(
      id: 'appearance.pro_light_glass',
      titleKey: 'settings_v3.appearance.light_glass',
      descriptionKey: 'settings_v3.appearance.light_glass_desc',
      hub: SettingHub.appearance,
      tabIndex: 0,
      storageKeys: const <String>['proLightGlass'],
      visibility: (ctx) => ctx.isPro,
      keywords: const <String>[
        'light glass', 'blur', 'kinh nhe', 'mo nen', 'hieu nang', 'pin',
      ],
    ),
    SettingDescriptor(
      id: 'appearance.classic_bg',
      titleKey: 'settings_v3.appearance.classic_bg',
      hub: SettingHub.appearance,
      tabIndex: 0,
      storageKeys: const <String>[
        'appBackgroundTheme',
        'accentColor',
        'accentSystemColor',
      ],
      visibility: (ctx) => !ctx.isPro,
      keywords: const <String>[
        'background', 'wallpaper', 'solid color', 'accent', 'mau sac', 'hinh nen',
        'chu de nen', 'mau tinh', 'aurora',
      ],
    ),
    const SettingDescriptor(
      id: 'appearance.app_icon',
      titleKey: 'settings_v3.appearance.app_icon',
      hub: SettingHub.appearance,
      tabIndex: 0,
      storageKeys: <String>['appIcon'],
      keywords: <String>[
        'icon', 'app icon', 'logo', 'intro', 'splash', 'video',
        'bieu tuong', 'obsidian', 'lime', 'pastel', 'neon', 'classic',
      ],
    ),
    SettingDescriptor(
      id: 'appearance.classic_material_you',
      titleKey: 'material-you',
      descriptionKey: 'material-you-description',
      hub: SettingHub.appearance,
      tabIndex: 0,
      storageKeys: const <String>['materialYou'],
      visibility: (ctx) => !ctx.isPro && !ctx.isIOS,
      keywords: const <String>['material you', 'dynamic color', 'android'],
    ),
    SettingDescriptor(
      id: 'feel.motion_enabled',
      titleKey: 'settings_v3.feel.motion',
      descriptionKey: 'settings_v3.feel.motion_desc',
      hub: SettingHub.appearance,
      tabIndex: 1,
      storageKeys: const <String>['proMotionEnabled'],
      keywords: const <String>[
        'motion', 'animation', 'reduce motion', 'chuyen dong', 'hieu ung',
      ],
    ),
    SettingDescriptor(
      id: 'feel.haptics_enabled',
      titleKey: 'settings_v3.feel.haptics',
      descriptionKey: 'settings_v3.feel.haptics_desc',
      hub: SettingHub.appearance,
      tabIndex: 1,
      storageKeys: const <String>['proHapticsEnabled'],
      keywords: const <String>[
        'haptic', 'vibration', 'feedback', 'rung', 'phan hoi rung', 'cam giac',
      ],
    ),
    SettingDescriptor(
      id: 'feel.haptic_intensity',
      titleKey: 'settings_v3.feel.intensity',
      descriptionKey: 'settings_v3.feel.test_hint',
      hub: SettingHub.appearance,
      tabIndex: 1,
      storageKeys: const <String>['proHapticIntensity'],
      keywords: const <String>[
        'haptic intensity', 'cuong do rung', 'rung nhe', 'rung manh', 'feel lab',
      ],
    ),
    SettingDescriptor(
      id: 'feel.app_animations',
      titleKey: 'app-animations',
      descriptionKey: 'app-animations-description',
      hub: SettingHub.appearance,
      tabIndex: 1,
      storageKeys: const <String>['appAnimations'],
      keywords: const <String>[
        'app animations', 'minimal', 'hieu ung ung dung', 'chuyen trang',
      ],
    ),
    SettingDescriptor(
      id: 'feel.counting_number_anim',
      titleKey: 'number-animation',
      hub: SettingHub.appearance,
      tabIndex: 1,
      storageKeys: const <String>['numberCountUpAnimation'],
      keywords: const <String>[
        'number animation', 'count up', 'so nhay', 'hieu ung so',
      ],
    ),
    SettingDescriptor(
      id: 'appearance.edit_home_page',
      titleKey: 'edit-home-page',
      hub: SettingHub.appearance,
      tabIndex: 2,
      storageKeys: const <String>['homePageOrder'],
      keywords: const <String>[
        'home page', 'edit home', 'trang chu', 'sua trang chu', 'bo cuc',
      ],
    ),
    SettingDescriptor(
      id: 'appearance.customize_nav_bar',
      titleKey: 'settings_v3.layout.customize_nav',
      descriptionKey: 'settings_v3.layout.customize_nav_desc',
      hub: SettingHub.appearance,
      tabIndex: 2,
      storageKeys: const <String>[
        'customNavBarShortcut0',
        'customNavBarShortcut1',
        'customNavBarShortcut2',
      ],
      visibility: (ctx) => !ctx.isFullScreen,
      keywords: const <String>[
        'menu bar', 'nav bar', 'bottom bar', 'thanh menu', 'dieu huong', 'tab',
      ],
    ),
    SettingDescriptor(
      id: 'appearance.header_height',
      titleKey: 'header-height',
      hub: SettingHub.appearance,
      tabIndex: 2,
      storageKeys: const <String>['forceSmallHeader'],
      visibility: (ctx) => !ctx.isIOS,
      keywords: const <String>['header height', 'chieu cao tieu de', 'short', 'tall'],
    ),
    SettingDescriptor(
      id: 'appearance.icon_style',
      titleKey: 'icon-style',
      hub: SettingHub.appearance,
      tabIndex: 2,
      storageKeys: const <String>['outlinedIcons'],
      requiresRestart: true,
      keywords: const <String>['icon style', 'outlined', 'rounded', 'bieu tuong'],
    ),
    SettingDescriptor(
      id: 'appearance.font',
      titleKey: 'font',
      hub: SettingHub.appearance,
      tabIndex: 2,
      storageKeys: const <String>['font'],
      keywords: const <String>['font', 'phong chu', 'kieu chu', 'inter', 'typography'],
    ),
    SettingDescriptor(
      id: 'appearance.increase_text_contrast',
      titleKey: 'increase-text-contrast',
      descriptionKey: 'increase-text-contrast-description',
      hub: SettingHub.appearance,
      tabIndex: 2,
      storageKeys: const <String>['increaseTextContrast'],
      keywords: const <String>['contrast', 'tuong phan', 'chu dam', 'accessibility'],
    ),
    // Tablet-only Dock settings (hidden on compact/phone < 600dp)
    SettingDescriptor(
      id: 'appearance.tablet_dock_side',
      titleKey: 'settings_v3.dock.side',
      descriptionKey: 'settings_v3.dock.side_desc',
      hub: SettingHub.appearance,
      tabIndex: 2,
      storageKeys: const <String>['tabletDockSide'],
      visibility: (ctx) => ctx.isFullScreen,
      keywords: const <String>[
        'dock', 'orb', 'vi tri dock', 'trai', 'phai', 'left', 'right', 'tablet',
      ],
    ),
    SettingDescriptor(
      id: 'appearance.tablet_dock_mode',
      titleKey: 'settings_v3.dock.mode',
      descriptionKey: 'settings_v3.dock.mode_desc',
      hub: SettingHub.appearance,
      tabIndex: 2,
      storageKeys: const <String>['tabletDockMode'],
      visibility: (ctx) => ctx.isFullScreen,
      keywords: const <String>[
        'dock mode', 'bubble', 'rail', 'bong bong', 'thanh co dinh', 'kieu menu', 'tablet',
      ],
    ),
    SettingDescriptor(
      id: 'appearance.tablet_dock_auto_dim',
      titleKey: 'settings_v3.dock.auto_dim',
      descriptionKey: 'settings_v3.dock.auto_dim_desc',
      hub: SettingHub.appearance,
      tabIndex: 2,
      storageKeys: const <String>['tabletDockAutoDim'],
      visibility: (ctx) => ctx.isFullScreen,
      keywords: const <String>[
        'auto dim', 'opacity', 'tu mo', 'dock', 'tablet',
      ],
    ),
    SettingDescriptor(
      id: 'appearance.tablet_dock_list_mode',
      titleKey: 'settings_v3.dock.list_mode',
      descriptionKey: 'settings_v3.dock.list_mode_desc',
      hub: SettingHub.appearance,
      tabIndex: 2,
      storageKeys: const <String>['tabletDockListMode'],
      visibility: (ctx) => ctx.isFullScreen,
      keywords: const <String>[
        'list mode', 'accessibility', 'talkback', 'danh sach', 'dock', 'tablet',
      ],
    ),
    SettingDescriptor(
      id: 'appearance.tablet_dock_reset',
      titleKey: 'settings_v3.dock.reset_pos',
      descriptionKey: 'settings_v3.dock.reset_pos_desc',
      hub: SettingHub.appearance,
      tabIndex: 2,
      storageKeys: const <String>['tabletDockOffsetYMap'],
      visibility: (ctx) => ctx.isFullScreen,
      keywords: const <String>[
        'reset dock', 'dat lai vi tri', 'dock', 'tablet',
      ],
    ),

    // ── 2. AUTOMATION & NOTIFICATIONS (Tự động ghi nhận & Thông báo) ────────
    SettingDescriptor(
      id: 'auto.notif_listener_perm',
      titleKey: 'v2.auto.notif_access_title',
      hub: SettingHub.automation,
      storageKeys: const <String>['android.notification_listener'],
      keywords: const <String>[
        'notification access', 'quyen doc thong bao', 'auto capture', 'ngan hang',
        'tu dong ghi nhan', 'bank',
      ],
    ),
    SettingDescriptor(
      id: 'auto.battery_opt_perm',
      titleKey: 'v2.auto.battery_title',
      hub: SettingHub.automation,
      storageKeys: const <String>['android.ignoring_battery_optimizations'],
      keywords: const <String>[
        'battery', 'background', 'pin', 'toi uu pin', 'chay nen', 'unrestricted',
      ],
    ),
    SettingDescriptor(
      id: 'auto.post_notif_perm',
      titleKey: 'v2.auto.post_notif_title',
      hub: SettingHub.automation,
      storageKeys: const <String>['android.post_notifications'],
      visibility: (ctx) => !ctx.isWeb,
      keywords: const <String>[
        'app notifications', 'thong bao ung dung', 'post notifications',
      ],
    ),
    SettingDescriptor(
      id: 'notifications.daily_reminder',
      titleKey: 'notifications-reminder',
      hub: SettingHub.automation,
      storageKeys: const <String>[
        'notifications',
        'notificationsReminderType',
        'notificationHour',
        'notificationMinute',
      ],
      visibility: (ctx) => !ctx.isWeb,
      keywords: const <String>[
        'daily reminder', 'nhac nho hang ngay', 'alert time', 'gio nhac', 'thong bao',
      ],
    ),
    SettingDescriptor(
      id: 'notifications.upcoming_tx',
      titleKey: 'upcoming-transactions',
      hub: SettingHub.automation,
      storageKeys: const <String>['notificationsUpcomingTransactions'],
      visibility: (ctx) => !ctx.isWeb,
      keywords: const <String>[
        'upcoming', 'scheduled', 'giao dich sap toi', 'nhac lich',
      ],
    ),
    SettingDescriptor(
      id: 'tools.activity_log',
      titleKey: 'transaction-activity-log',
      hub: SettingHub.automation,
      keywords: const <String>[
        'activity log', 'nhat ky giao dich', 'lich su', 'log',
      ],
    ),
    SettingDescriptor(
      id: 'auto.test_capture',
      titleKey: 'v2.auto.sim_title',
      descriptionKey: 'settings_v3.auto.test_section_desc',
      hub: SettingHub.automation,
      keywords: const <String>[
        'test capture', 'simulate', 'gia lap', 'kiem tra tu dong', 'test',
      ],
    ),

    // ── 3. DATA & SYNC (Dữ liệu & Đồng bộ) ──────────────────────────────────
    SettingDescriptor(
      id: 'sync.drive_account',
      titleKey: 'v2.auto.drive_sync_title',
      hub: SettingHub.dataSync,
      tabIndex: 0,
      storageKeys: const <String>['google_drive_oauth_session'],
      keywords: const <String>[
        'google drive', 'sync', 'delta sync', 'dong bo', 'dam may', 'cloud',
      ],
    ),
    SettingDescriptor(
      id: 'data.export_db',
      titleKey: 'export-data-file',
      hub: SettingHub.dataSync,
      tabIndex: 1,
      keywords: const <String>[
        'backup', 'export data', 'sao luu', 'xuat du lieu', 'sql', 'sqlite',
      ],
    ),
    SettingDescriptor(
      id: 'data.import_db',
      titleKey: 'import-data-file',
      hub: SettingHub.dataSync,
      tabIndex: 1,
      storageKeys: const <String>['databaseJustImported'],
      requiresRestart: true,
      keywords: const <String>[
        'restore', 'import data', 'khoi phuc', 'nhap ban sao luu', 'backup', 'sao luu',
      ],
    ),
    SettingDescriptor(
      id: 'data.export_csv',
      titleKey: 'export-csv',
      hub: SettingHub.dataSync,
      tabIndex: 2,
      storageKeys: const <String>['exportCSVWalletList'],
      keywords: const <String>['export csv', 'xuat csv', 'excel', 'bang tinh'],
    ),
    SettingDescriptor(
      id: 'data.import_csv_pdf',
      titleKey: 'import-csv-pdf',
      descriptionKey: 'import-csv-pdf-desc',
      hub: SettingHub.dataSync,
      tabIndex: 2,
      keywords: const <String>[
        'import csv', 'import pdf', 'sao ke', 'nhap csv', 'nhap pdf',
      ],
    ),
    SettingDescriptor(
      id: 'data.import_google_sheet',
      titleKey: 'import-google-sheet',
      hub: SettingHub.dataSync,
      tabIndex: 2,
      keywords: const <String>[
        'google sheet', 'spreadsheet', 'nhap google sheet', 'bang tinh',
      ],
    ),

    // ── 4. AI ASSISTANT (Trợ lý AI) ─────────────────────────────────────────
    SettingDescriptor(
      id: 'ai.multi_provider_config',
      titleKey: 'settings_v3.ai.title',
      descriptionKey: 'settings_v3.ai.subtitle',
      hub: SettingHub.aiAssistant,
      storageKeys: const <String>[
        'ezwallet_ai_import_enabled',
        'ezwallet_ai_api_slots',
        'ezwallet_ai_api_slots_cleared',
      ],
      keywords: const <String>[
        'ai', 'groq', 'gemini', 'openai', 'claude', 'openrouter', 'api key',
        'khoa api', 'ocr', 'tro ly ai', 'hoa don',
      ],
    ),

    // ── 5. SECURITY & PRIVACY (Bảo mật & Riêng tư) ──────────────────────────
    SettingDescriptor(
      id: 'security.biometric_lock',
      titleKey: 'biometric-lock',
      descriptionKey: 'biometric-lock-description',
      hub: SettingHub.security,
      storageKeys: const <String>['requireAuth'],
      visibility: (ctx) => ctx.biometricsAvailableOrLocked,
      keywords: const <String>[
        'biometric', 'fingerprint', 'face id', 'lock', 'van tay', 'khoa ung dung',
        'bao mat', 'rieng tu',
      ],
    ),
    SettingDescriptor(
      id: 'danger.delete_all_data',
      titleKey: 'delete-all-data',
      descriptionKey: 'settings_v3.danger.subtitle',
      hub: SettingHub.security,
      requiresRestart: true,
      keywords: const <String>[
        'delete', 'erase', 'reset', 'xoa du lieu', 'vung nguy hiem', 'danger zone',
      ],
    ),

    // ── 6. GENERAL (Chung) ──────────────────────────────────────────────────
    SettingDescriptor(
      id: 'general.language',
      titleKey: 'language',
      hub: SettingHub.general,
      tabIndex: 0,
      storageKeys: const <String>['locale'],
      keywords: const <String>[
        'language', 'locale', 'ngon ngu', 'tieng viet', 'english',
      ],
    ),
    SettingDescriptor(
      id: 'format.number_format',
      titleKey: 'number-format',
      hub: SettingHub.general,
      tabIndex: 0,
      storageKeys: const <String>[
        'shortNumberFormat',
        'customNumberFormat',
        'numberFormatDelimiter',
        'numberFormatDecimal',
        'numberFormatCurrencyFirst',
      ],
      keywords: const <String>[
        'number format', 'decimal', 'delimiter', 'dinh dang so', 'tien te',
      ],
    ),
    SettingDescriptor(
      id: 'format.percentage_precision',
      titleKey: 'percentage-precision',
      hub: SettingHub.general,
      tabIndex: 0,
      storageKeys: const <String>['percentagePrecision'],
      keywords: const <String>['percentage', 'phan tram', 'thap phan'],
    ),
    SettingDescriptor(
      id: 'format.clock_format',
      titleKey: 'clock-format',
      hub: SettingHub.general,
      tabIndex: 0,
      storageKeys: const <String>['use24HourFormat'],
      keywords: const <String>['clock', '24 hour', '12 hour', 'dong ho', 'gio'],
    ),
    SettingDescriptor(
      id: 'format.first_weekday',
      titleKey: 'first-weekday',
      hub: SettingHub.general,
      tabIndex: 0,
      storageKeys: const <String>['firstDayOfWeek'],
      keywords: const <String>['weekday', 'monday', 'sunday', 'ngay dau tuan'],
    ),
    SettingDescriptor(
      id: 'format.number_pad',
      titleKey: 'number-pad-format',
      hub: SettingHub.general,
      tabIndex: 0,
      storageKeys: const <String>[
        'numberPadFormat',
        'extraZerosButton',
        'numberPadHapticFeedback',
      ],
      keywords: const <String>[
        'number pad', 'numpad', 'ban phim so', '000', 'extra zeros', 'rung ban phim',
      ],
    ),
    SettingDescriptor(
      id: 'tx.auto_pay',
      titleKey: 'auto-mark-transactions',
      descriptionKey: 'auto-mark-transactions-description',
      hub: SettingHub.general,
      tabIndex: 1,
      storageKeys: const <String>[
        'automaticallyPayUpcoming',
        'automaticallyPayRepetitive',
        'automaticallyPaySubscriptions',
      ],
      keywords: const <String>[
        'auto pay', 'auto mark', 'tu dong thanh toan', 'giao dich dinh ky',
      ],
    ),
    SettingDescriptor(
      id: 'tx.paid_date',
      titleKey: 'paid-date',
      hub: SettingHub.general,
      tabIndex: 1,
      storageKeys: const <String>['markAsPaidOnOriginalDay'],
      keywords: const <String>['paid date', 'ngay thanh toan'],
    ),
    SettingDescriptor(
      id: 'tx.date_banner_total',
      titleKey: 'date-banner-total',
      hub: SettingHub.general,
      tabIndex: 1,
      storageKeys: const <String>['netSpendingDayTotal'],
      keywords: const <String>['day total', 'net total', 'tong ngay'],
    ),
    SettingDescriptor(
      id: 'tx.monthly_spending_summary',
      titleKey: 'monthly-spending-summary',
      descriptionKey: 'monthly-spending-summary-description',
      hub: SettingHub.general,
      tabIndex: 1,
      storageKeys: const <String>['showTransactionsMonthlySpendingSummary'],
      keywords: const <String>['monthly summary', 'tong ket thang'],
    ),
    SettingDescriptor(
      id: 'tx.balance_transfer_tab',
      titleKey: 'show-balance-transfer-tab',
      descriptionKey: 'show-balance-transfer-tab-description',
      hub: SettingHub.general,
      tabIndex: 1,
      storageKeys: const <String>['showTransactionsBalanceTransferTab'],
      visibility: (ctx) => ctx.hasMultipleWallets,
      keywords: const <String>['balance transfer', 'chuyen khoan'],
    ),
    SettingDescriptor(
      id: 'accounts.primary_currency',
      titleKey: 'primary-currency',
      hub: SettingHub.general,
      tabIndex: 2,
      storageKeys: const <String>['selectedWalletPk'],
      keywords: const <String>['currency', 'tien te chinh', 'vnd', 'usd'],
    ),
    SettingDescriptor(
      id: 'accounts.account_label',
      titleKey: 'account-label',
      descriptionKey: 'account-label-description',
      hub: SettingHub.general,
      tabIndex: 2,
      storageKeys: const <String>['showAccountLabelTagInTransactionEntry'],
      keywords: const <String>['account label', 'nhan tai khoan', 'vi'],
    ),
    SettingDescriptor(
      id: 'accounts.currency_label',
      titleKey: 'hc.currency-label',
      descriptionKey: 'hc.currency-label-description',
      hub: SettingHub.general,
      tabIndex: 2,
      storageKeys: const <String>['showCurrencyLabel'],
      visibility: (ctx) => ctx.hasMultipleCurrencies,
      keywords: const <String>['currency label', 'nhan tien te'],
    ),
    SettingDescriptor(
      id: 'accounts.exchange_rates',
      titleKey: 'exchange-rates',
      hub: SettingHub.general,
      tabIndex: 2,
      keywords: const <String>['exchange rate', 'ty gia', 'ngoai te'],
    ),
    SettingDescriptor(
      id: 'budgets.total_type',
      titleKey: 'budget-total-type',
      hub: SettingHub.general,
      tabIndex: 3,
      storageKeys: const <String>['showTotalSpentForBudget'],
      keywords: const <String>['budget', 'ngan sach', 'spent', 'remaining'],
    ),
    SettingDescriptor(
      id: 'goals.total_type',
      titleKey: 'goal-total-type',
      hub: SettingHub.general,
      tabIndex: 3,
      storageKeys: const <String>['showTotalSpentForObjective'],
      keywords: const <String>['goal', 'objective', 'muc tieu'],
    ),
    SettingDescriptor(
      id: 'titles.ask_for_title',
      titleKey: 'ask-for-transaction-title',
      descriptionKey: 'ask-for-transaction-title-description',
      hub: SettingHub.general,
      tabIndex: 3,
      storageKeys: const <String>[
        'askForTransactionTitle',
        'askForTransactionNoteWithTitle',
      ],
      keywords: const <String>['title', 'notes', 'tieu de giao dich', 'ghi chu'],
    ),
    SettingDescriptor(
      id: 'titles.auto_add_titles',
      titleKey: 'auto-add-titles',
      descriptionKey: 'auto-add-titles-description',
      hub: SettingHub.general,
      tabIndex: 3,
      storageKeys: const <String>['autoAddAssociatedTitles'],
      keywords: const <String>['auto add titles', 'tu dong them nhan'],
    ),
    SettingDescriptor(
      id: 'widgets.android_settings',
      titleKey: 'widgets',
      descriptionKey: 'select-accounts-and-time-period',
      hub: SettingHub.general,
      tabIndex: 3,
      storageKeys: const <String>['widgetTheme', 'widgetOpacity'],
      visibility: (ctx) => ctx.isAndroid,
      keywords: const <String>[
        'widget', 'home widget', 'opacity', 'man hinh chinh', 'do mo',
      ],
    ),

    // ── 7. TOOLS (Công cụ) ──────────────────────────────────────────────────
    SettingDescriptor(
      id: 'tools.bill_splitter',
      titleKey: 'bill-splitter',
      hub: SettingHub.tools,
      keywords: const <String>[
        'bill splitter', 'split', 'chia hoa don', 'chia tien',
      ],
    ),
    SettingDescriptor(
      id: 'tools.auto_email_tx',
      titleKey: 'auto-email-transactions',
      hub: SettingHub.tools,
      storageKeys: const <String>['emailScanning'],
      visibility: (ctx) => ctx.legacyAutoEmailEnabled,
      keywords: const <String>['email', 'auto email'],
    ),
    SettingDescriptor(
      id: 'tools.auto_notif_debug',
      titleKey: 'hc.notification-transactions',
      hub: SettingHub.tools,
      storageKeys: const <String>['notificationScanningDebug'],
      visibility: (ctx) => ctx.legacyNotifDebugEnabled && ctx.isAndroid,
      keywords: const <String>['notification debug'],
    ),

    // ── 8. ABOUT & SUPPORT (Giới thiệu & Hỗ trợ) ────────────────────────────
    SettingDescriptor(
      id: 'update.check_now',
      titleKey: 'v2.update.section_title',
      hub: SettingHub.about,
      storageKeys: const <String>[
        'v2_in_app_update_auto_check',
        'v2_in_app_update_last_checked_ms',
        'v2_in_app_update_skipped_version_code',
      ],
      keywords: const <String>[
        'update', 'version', 'apk', 'cap nhat', 'phien ban',
      ],
    ),
    SettingDescriptor(
      id: 'about.page',
      titleKey: 'about',
      hub: SettingHub.about,
      keywords: const <String>[
        'about', 'changelog', 'license', 'privacy', 'gioi thieu', 've ezwallet',
      ],
    ),
    SettingDescriptor(
      id: 'about.feedback',
      titleKey: 'feedback',
      hub: SettingHub.about,
      keywords: const <String>[
        'feedback', 'rate', 'gop y', 'phan hoi', 'danh gia',
      ],
    ),
  ];

  static SettingDescriptor? byId(String id) {
    for (final SettingDescriptor item in all) {
      if (item.id == id) return item;
    }
    return null;
  }

  static List<SettingDescriptor> byHub(
    SettingHub hub, {
    SettingVisibilityContext? visibilityContext,
  }) {
    return all
        .where((SettingDescriptor d) =>
            d.hub == hub &&
            (visibilityContext == null || d.isVisible(visibilityContext)))
        .toList(growable: false);
  }

  /// Searches across titles, descriptions, hub titles, and keywords.
  /// Accent-insensitive (Vietnamese diacritics stripped) and tolerates minor typos
  /// (edit distance <= 1 for query tokens >= 3 chars).
  static Map<SettingHub, List<SettingSearchHit>> searchGrouped(
    String rawQuery, {
    required String Function(String key) translate,
    SettingVisibilityContext? visibilityContext,
  }) {
    final String normalizedQuery = normalizeSearchText(rawQuery);
    if (normalizedQuery.isEmpty) {
      return const <SettingHub, List<SettingSearchHit>>{};
    }
    final List<String> queryTokens = normalizedQuery.split(' ');
    final Map<SettingHub, List<SettingSearchHit>> grouped =
        <SettingHub, List<SettingSearchHit>>{};

    for (final SettingDescriptor item in all) {
      if (visibilityContext != null && !item.isVisible(visibilityContext)) {
        continue;
      }

      final String titleNorm = normalizeSearchText(translate(item.titleKey));
      final String descNorm = item.descriptionKey == null
          ? ''
          : normalizeSearchText(translate(item.descriptionKey!));
      final String hubNorm = normalizeSearchText(translate(item.hub.titleKey));
      final String kwNorm =
          item.keywords.map(normalizeSearchText).join(' ');

      final String fullHaystack = '$titleNorm $descNorm $hubNorm $kwNorm';
      final List<String> haystackTokens = fullHaystack
          .split(' ')
          .where((String t) => t.isNotEmpty)
          .toList(growable: false);

      int totalScore = 0;
      bool allTokensMatched = true;

      for (final String qToken in queryTokens) {
        int bestTokenScore = 0;

        if (titleNorm.contains(qToken)) {
          bestTokenScore = math.max(bestTokenScore, 100);
        } else if (kwNorm.contains(qToken)) {
          bestTokenScore = math.max(bestTokenScore, 75);
        } else if (descNorm.contains(qToken)) {
          bestTokenScore = math.max(bestTokenScore, 50);
        } else if (hubNorm.contains(qToken)) {
          bestTokenScore = math.max(bestTokenScore, 35);
        } else if (qToken.length >= 3) {
          for (final String hToken in haystackTokens) {
            if ((hToken.length - qToken.length).abs() > 1) continue;
            if (boundedEditDistance(qToken, hToken, maxDist: 1) <= 1) {
              bestTokenScore = math.max(bestTokenScore, 30);
              break;
            }
          }
        }

        if (bestTokenScore == 0) {
          allTokensMatched = false;
          break;
        }
        totalScore += bestTokenScore;
      }

      if (allTokensMatched) {
        if (titleNorm.startsWith(normalizedQuery)) {
          totalScore += 50;
        }
        grouped.putIfAbsent(item.hub, () => <SettingSearchHit>[]).add(
              SettingSearchHit(descriptor: item, score: totalScore),
            );
      }
    }

    for (final List<SettingSearchHit> hits in grouped.values) {
      hits.sort((a, b) => b.score.compareTo(a.score));
    }

    return grouped;
  }
}

/// Persists up to [maxRecents] recently opened setting IDs locally.
/// Never synced to cloud; cleared on user request.
class SettingsRecentsStore {
  const SettingsRecentsStore._();

  static const String prefKey = 'settings_v3_recent_ids';
  static const int maxRecents = 3;

  static List<String> load(SharedPreferences? prefs) {
    if (prefs == null) return const <String>[];
    final List<String> raw = prefs.getStringList(prefKey) ?? const <String>[];
    return raw
        .where((String id) => SettingsRegistry.byId(id) != null)
        .take(maxRecents)
        .toList(growable: false);
  }

  static Future<List<String>> record(
    SharedPreferences? prefs,
    String settingId,
  ) async {
    if (SettingsRegistry.byId(settingId) == null) return load(prefs);
    final List<String> next = <String>[
      settingId,
      ...load(prefs).where((String id) => id != settingId),
    ].take(maxRecents).toList(growable: false);
    await prefs?.setStringList(prefKey, next);
    return next;
  }

  static Future<void> clear(SharedPreferences? prefs) async {
    await prefs?.remove(prefKey);
  }
}
