import 'dart:convert';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/main.dart';
import 'package:budget/pages/editHomePage.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/transactionEntry/transactionEntry.dart';
import 'package:budget/widgets/watchAllWallets.dart';
import 'package:budget/struct/categoryVectorIcons.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/isolate.dart';
import 'package:flutter/scheduler.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/defaultPreferences.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/colors.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/v2_core/voice/voice_brand_learner.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:budget/struct/languageMap.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/radioItems.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/pages/activityPage.dart';
import 'package:budget/v2_features/widgets/widget_snapshot_service.dart';

Map<String, dynamic> appStateSettings = {};
final ValueNotifier<bool> hasOnboardedNotifier = ValueNotifier<bool>(false);
bool isDatabaseCorrupted = false;
String databaseCorruptedError = "";
bool isDatabaseImportedOnThisSession = false;
PackageInfo? packageInfoGlobal;

/// Resolves the active font family across the ENTIRE app (ThemeData, TextFont,
/// plugin WebViews) from the single source of truth `AssetPackRuntime`.
/// Default built-in fonts in APK: `Inter` (UI) and `Inconsolata` (tabular-nums).
String? getResolvedFontFamily([String? rawFont]) {
  if (rawFont == null) {
    final activePack = AssetPackRuntime.activeFontPack.value;
    if (activePack.isCustomActive) {
      return activePack.effectiveFontFamily;
    }
  }
  final String font =
      (rawFont ?? appStateSettings["font"]?.toString() ?? kDefaultFontFamily)
          .trim();
  if (font.isEmpty || font == "(Platform)") {
    return null;
  }
  if (font == kDefaultFontFamily || font == kDefaultMonoFontFamily) {
    return font;
  }
  // If user previously chose a removed bundled font, gracefully fall back to Inter
  // unless that Font Pack plugin is currently loaded & active.
  if (AssetPackRuntime.activeFontPack.value.effectiveFontFamily == font) {
    return font;
  }
  return kDefaultFontFamily;
}

Future<bool> initializeSettings() async {
  try {
    packageInfoGlobal = await PackageInfo.fromPlatform();
  } catch (e) {
    debugPrint('initializeSettings PackageInfo non-fatal: $e');
  }

  Map<String, dynamic> userSettings = await getUserSettings();
  if (userSettings["databaseJustImported"] == true) {
    isDatabaseImportedOnThisSession = true;
    try {
      print("Settings were loaded from backup, trying to restore");
      String storedSettings = (await database.getSettings()).settingsJSON;
      await sharedPreferences.setString('userSettings', storedSettings);
      print(storedSettings);
      userSettings = json.decode(storedSettings);
      final extraPrefs = userSettings.remove(_backupExtraPrefsKey);
      if (extraPrefs != null) {
        final restoredCount =
            await restoreExtraSharedPreferences(sharedPreferences, extraPrefs);
        print("Restored $restoredCount extra SharedPreferences keys from backup");
        try {
          VoiceBrandLearner.instance.loadFromPrefs(sharedPreferences);
        } catch (e) {
          print("Failed to reload VoiceBrandLearner after restore: $e");
        }
        await sharedPreferences.setString(
            'userSettings', json.encode(userSettings));
      }
      //we need to load any defaults to migrate if on an older version backup restores
      //Set to defaults if a new setting is added, but no entry saved
      Map<String, dynamic> userPreferencesDefault =
          await getDefaultPreferences();
      userPreferencesDefault.forEach((key, value) {
        userSettings = attemptToMigrateCyclePreferences(userSettings, key);
        if (userSettings[key] == null) {
          userSettings[key] = userPreferencesDefault[key];
        }
      });
      // Always reset the language/locale when restoring a backup
      userSettings["locale"] = "System";
      userSettings["databaseJustImported"] = false;
      print("Settings were restored");
    } catch (e) {
      print("Error restoring imported settings " + e.toString());
      if (e is DriftRemoteException) {
        if (e.remoteCause
            .toString()
            .toLowerCase()
            .contains("file is not a database")) {
          isDatabaseCorrupted = true;
          databaseCorruptedError = e.toString();
        }
      } else if (e
          .toString()
          .toLowerCase()
          .contains("file is not a database")) {
        isDatabaseCorrupted = true;
        databaseCorruptedError = e.toString();
      }
    }
  }

  appStateSettings = userSettings;
  print(
      "App settings loaded: if logging is enabled, logs will now be captured");

  // Do some actions based on loaded settings
  if (appStateSettings["accentSystemColor"] == true) {
    try {
      appStateSettings["accentColor"] = await getAccentColorSystemString();
    } catch (e) {
      debugPrint('initializeSettings accentSystemColor non-fatal: $e');
    }
  }

  try {
    await attemptToMigrateSetLongTermLoansAmountTo0();
  } catch (e) {
    debugPrint('initializeSettings loan migration non-fatal: $e');
  }
  try {
    await attemptToMigrateMissingCategoryAndObjectiveIcons();
  } catch (e) {
    debugPrint('initializeSettings icon migration non-fatal: $e');
  }
  try {
    attemptToMigrateCustomNumberFormattingSettings();
  } catch (e) {
    debugPrint('initializeSettings number format migration non-fatal: $e');
  }
  try {
    attemptToMigrateProExperienceSettings();
  } catch (e) {
    debugPrint('initializeSettings pro migration non-fatal: $e');
  }

  // Avenir, DM Sans and Metropolis lack Vietnamese glyphs (ệ, ặ, ư, ơ, ₫ ...),
  // which caused mixed/broken fonts. Move users to Inconsolata Monospace.
  if (const ["Avenir", "DMSans", "Metropolis"]
      .contains(appStateSettings["font"])) {
    appStateSettings["font"] = "Inconsolata";
    await sharedPreferences.setString(
        'userSettings', json.encode(appStateSettings));
  }

  // Disable sync every change is not on web
  // It will still sync when user pulls down to refresh
  // if (!kIsWeb) {
  //   appStateSettings["syncEveryChange"] = false;
  // }
  // Instead we now check for web with the setting appStateSettings["syncEveryChange"]

  // Load iOS font when iOS
  // Disable iOS font for now... Avenir looks better
  // if (getPlatform() == PlatformOS.isIOS) {
  //   // appStateSettings["font"] = "SFProText";
  //   appStateSettings["font"] = "Avenir";
  // }

  if (appStateSettings["hasOnboarded"] == true) {
    final int prevLogins = (appStateSettings["numLogins"] as num?)?.toInt() ?? 0;
    appStateSettings["numLogins"] = prevLogins + 1;
  }
  hasOnboardedNotifier.value = appStateSettings["hasOnboarded"] == true;

  appStateSettings["appOpenedHour"] = DateTime.now().hour;
  appStateSettings["appOpenedMinute"] = DateTime.now().minute;

  String? retrievedClientID = await sharedPreferences.getString("clientID");
  if (retrievedClientID == null) {
    String systemID = '';
    try {
      systemID = await getDeviceInfo();
    } catch (e) {
      debugPrint('initializeSettings getDeviceInfo non-fatal: $e');
    }
    if (systemID.isEmpty) systemID = 'device';
    String newClientID = systemID
            .substring(0, (systemID.length > 17 ? 17 : systemID.length))
            .replaceAll("-", "_") +
        "-" +
        DateTime.now().millisecondsSinceEpoch.toString();
    await sharedPreferences.setString("clientID", newClientID);
    clientID = newClientID;
  } else {
    clientID = retrievedClientID;
  }

  final double parsedSpeed =
      double.tryParse(appStateSettings["animationSpeed"]?.toString() ?? '') ??
          1.0;
  timeDilation = parsedSpeed.clamp(0.25, 4.0);

  selectedWalletPkController.add(SelectedWalletPk(
      selectedWalletPk: appStateSettings["selectedWalletPk"] ?? "0"));

  Map<String, dynamic> defaultPreferences = await getDefaultPreferences();

  try {
    fixHomePageOrder(defaultPreferences, "homePageOrder");
  } catch (e) {
    debugPrint('initializeSettings fixHomePageOrder non-fatal: $e');
  }
  try {
    fixHomePageOrder(defaultPreferences, "homePageOrderFullScreen");
  } catch (e) {
    debugPrint('initializeSettings fixHomePageOrderFullScreen non-fatal: $e');
  }

  // Enforce symmetrical EZwallet 4-tab bar order on first migration
  // and strip any removed legacy "inboxReview" shortcut from the bottom bar.
  final bool hasLegacyShortcut = [
    appStateSettings["customNavBarShortcut0"],
    appStateSettings["customNavBarShortcut1"],
    appStateSettings["customNavBarShortcut2"],
  ].any((k) => k == "inboxReview");
  if (appStateSettings["ezwalletNavMigratedV4"] != true || hasLegacyShortcut) {
    appStateSettings["customNavBarShortcut0"] = "home";
    appStateSettings["customNavBarShortcut1"] = "transactions";
    appStateSettings["customNavBarShortcut2"] = "allSpending";
    appStateSettings["ezwalletNavMigratedV1"] = true;
    appStateSettings["ezwalletNavMigratedV2"] = true;
    appStateSettings["ezwalletNavMigratedV3"] = true;
    appStateSettings["ezwalletNavMigratedV4"] = true;
  }

  // Migrate any removed locale back to System (only vi and en are supported).
  final String savedLocale = appStateSettings["locale"]?.toString() ?? "System";
  if (savedLocale != "System" && !supportedLocales.containsKey(savedLocale)) {
    appStateSettings["locale"] = "System";
  }
  final String? savedEasyLocale = sharedPreferences.getString("locale");
  if (savedEasyLocale != null &&
      !supportedLocales.keys
          .any((code) => savedEasyLocale == code || savedEasyLocale.startsWith("${code}_"))) {
    await sharedPreferences.remove("locale");
  }

  // save settings
  await sharedPreferences.setString(
      "userSettings", json.encode(appStateSettings));

  try {
    globalCollapsedFutureID.value = (jsonDecode(
                sharedPreferences.getString("globalCollapsedFutureID") ?? "{}")
            as Map<String, dynamic>)
        .map((key, value) {
      return MapEntry(key, value is bool ? value : false);
    });
  } catch (e) {
    print("There was an error restoring globalCollapsedFutureID preference: " +
        e.toString());
  }

  try {
    loadRecentlyDeletedTransactions();
  } catch (e) {
    print("There was an error loading recently deleted transactions map: " +
        e.toString());
  }

  return true;
}

const Set<String> _widgetRelevantSettingKeys = <String>{
  'locale',
  'selectedWalletPk',
  'customNumberFormat',
  'numberFormatDelimiter',
  'numberFormatDecimal',
  'numberFormatCurrencyFirst',
  'shortNumberFormat',
  'cachedCurrencyExchange',
  'customCurrencyAmounts',
  'netWorthAllWallets',
  'transactionsListPageSetFiltersString',
  'theme',
  'appBrightness',
  'widgetTheme',
  'showTotalSpentForBudget',
  'showTotalSpentForObjective',
  'selectedPeriodCycleTypeNetWorth',
  'cyclePeriodLengthNetWorth',
  'cycleStartDateNetWorth',
};

/// Ánh xạ giá trị `theme` cũ của Classic (`system`/`light`/`dark`/`black`) sang
/// `appBrightness` của Pro để giữ nguyên lựa chọn Sáng/Tối/Theo hệ thống.
String mapLegacyThemeToAppBrightness(Object? rawTheme) {
  switch (rawTheme?.toString().trim().toLowerCase()) {
    case 'light':
      return AppBrightness.light.storageKey;
    case 'dark':
    case 'black':
      return AppBrightness.dark.storageKey;
    default:
      return AppBrightness.system.storageKey;
  }
}

/// One-time migration for Pro Experience settings (pure SharedPreferences).
/// Migrates legacy Classic (or unknown) `appStyle` values to Pro Web3 (`okx`)
/// while preserving the user's Light/Dark/System preference, and enables
/// Haptics at `light` intensity if any legacy haptic toggle was enabled.
void attemptToMigrateProExperienceSettings() {
  // Always ensure Pro style keys have safe defaults without overwriting saved
  // choices of existing Pro users.
  final Object? rawProStyle = appStateSettings[ProSettingKeys.proStyle];
  appStateSettings[ProSettingKeys.proStyle] =
      ProStyle.parse(rawProStyle).storageKey;
  appStateSettings[ProSettingKeys.proLightGlass] ??= false;
  appStateSettings[ProSettingKeys.subscriptionsStringCut] ??= true;

  // One-time migration from removed Classic theme -> Pro Web3 ('okx').
  final Object? rawAppStyle = appStateSettings[ProSettingKeys.appStyle];
  final String rawAppStyleStr = rawAppStyle?.toString().trim() ?? '';
  final bool needsClassicMigration =
      appStateSettings[ProSettingKeys.classicRemovedMigratedV1] != true &&
          rawAppStyleStr != AppStyle.pro.storageKey;
  if (needsClassicMigration) {
    final bool wasExplicitLegacyOrUnknown =
        rawAppStyleStr.isNotEmpty || appStateSettings['hasOnboarded'] == true;
    appStateSettings[ProSettingKeys.appStyle] = AppStyle.pro.storageKey;
    appStateSettings[ProSettingKeys.proStyle] = ProStyle.okx.storageKey;
    appStateSettings[ProSettingKeys.appBrightness] =
        mapLegacyThemeToAppBrightness(appStateSettings['theme']);
    if (wasExplicitLegacyOrUnknown &&
        appStateSettings[ProSettingKeys.classicRemovedNoticeDismissed] !=
            true) {
      appStateSettings[ProSettingKeys.classicRemovedNoticePending] = true;
    }
    appStateSettings[ProSettingKeys.classicRemovedMigratedV1] = true;
  } else if (rawAppStyleStr != AppStyle.pro.storageKey) {
    // Hard safety net: any future unknown/corrupted value falls back to Pro Web3.
    appStateSettings[ProSettingKeys.appStyle] = AppStyle.pro.storageKey;
    appStateSettings[ProSettingKeys.proStyle] = ProStyle.okx.storageKey;
    appStateSettings[ProSettingKeys.appBrightness] =
        mapLegacyThemeToAppBrightness(appStateSettings['theme']);
  }

  if (appStateSettings[ProSettingKeys.hapticsMigratedV1] == true) return;
  appStateSettings[ProSettingKeys.appStyle] ??= AppStyle.pro.storageKey;
  appStateSettings[ProSettingKeys.appBrightness] ??=
      AppBrightness.system.storageKey;
  appStateSettings[ProSettingKeys.motionEnabled] ??= true;
  appStateSettings[ProSettingKeys.hapticsPromptDismissed] ??= true;

  final bool hadLegacyHaptic = ProSettingKeys.legacyHapticKeys
      .any((String key) => appStateSettings[key] == true);
  if (hadLegacyHaptic) {
    appStateSettings[ProSettingKeys.hapticsEnabled] = true;
    appStateSettings[ProSettingKeys.hapticIntensity] = 'light';
  } else {
    appStateSettings[ProSettingKeys.hapticsEnabled] ??= true;
    appStateSettings[ProSettingKeys.hapticIntensity] ??= 'light';
  }
  appStateSettings[ProSettingKeys.hapticsMigratedV1] = true;
}

Future attemptToMigrateMissingCategoryAndObjectiveIcons() async {
  try {
    if (appStateSettings["migratedMissingVectorIcons"] != true) {
      print("Migrating missing category and objective icons to vector icons");
      final List<TransactionCategory> allCategories =
          await database.getAllCategories(includeSubCategories: true);
      final List<TransactionCategory> categoriesToUpdate = [];
      for (final TransactionCategory category in allCategories) {
        if (category.emojiIconName == null &&
            isPlaceholderOrEmptyIcon(category.iconName)) {
          final String suggested = category.categoryPk == "0"
              ? "${kVectorIconPrefix}balance"
              : suggestVectorIconName(
                  category.name,
                  isIncome: category.income,
                );
          categoriesToUpdate.add(
            category.copyWith(
              iconName: Value(suggested),
              dateTimeModified: Value(DateTime.now()),
            ),
          );
        }
      }
      if (categoriesToUpdate.isNotEmpty) {
        await database.updateBatchCategoriesOnly(categoriesToUpdate);
      }

      final List<Objective> allObjectives =
          await database.getAllObjectivesWithoutType();
      final List<Objective> objectivesToUpdate = [];
      for (final Objective objective in allObjectives) {
        if (objective.emojiIconName == null &&
            isPlaceholderOrEmptyIcon(objective.iconName)) {
          final bool isLoan = objective.type == ObjectiveType.loan;
          final bool isGoal = objective.type == ObjectiveType.goal;
          final String suggested = suggestVectorIconName(
            objective.name,
            isIncome: objective.income,
            isLoan: isLoan,
            isGoal: isGoal,
          );
          objectivesToUpdate.add(
            objective.copyWith(
              iconName: Value(suggested),
              dateTimeModified: Value(DateTime.now()),
            ),
          );
        }
      }
      if (objectivesToUpdate.isNotEmpty) {
        await database.updateBatchObjectivesOnly(objectivesToUpdate);
      }

      appStateSettings["migratedMissingVectorIcons"] = true;
    }
  } catch (e) {
    print("Error migrating missing category and objective icons: " +
        e.toString());
  }
}

// setAppStateSettings
Future<bool> updateSettings(
  String setting,
  value, {
  required bool updateGlobalState,
  List<int> pagesNeedingRefresh = const [],
  bool forceGlobalStateUpdate = false,
  bool setStateAllPageFrameworks = false,
}) async {
  bool isChanged = appStateSettings[setting] != value;

  appStateSettings[setting] = value;
  if (setting == 'hasOnboarded') {
    hasOnboardedNotifier.value = value == true;
  }
  await sharedPreferences.setString(
      'userSettings', json.encode(appStateSettings));

  if (_widgetRelevantSettingKeys.contains(setting)) {
    WidgetSyncCoordinator.scheduleRefresh(
      delay: const Duration(milliseconds: 120),
    );
  }

  if (updateGlobalState == true) {
    // Only refresh global state if the value is different
    if (isChanged || forceGlobalStateUpdate) {
      print("Rebuilt Main Request from: " +
          setting.toString() +
          " : " +
          value.toString());
      appStateKey.currentState?.refreshAppState();
    }
  } else {
    if (setStateAllPageFrameworks) {
      refreshPageFrameworks();
      // Since the transactions list page does not use PageFramework!
      transactionsListPageStateKey.currentState?.refreshState();
    }
    //Refresh any pages listed
    for (int page in pagesNeedingRefresh) {
      print("Pages Rebuilt and Refreshed: " + pagesNeedingRefresh.toString());
      if (page == 0) {
        homePageStateKey.currentState?.refreshState();
      } else if (page == 1) {
        transactionsListPageStateKey.currentState?.refreshState();
      } else if (page == 2) {
        budgetsListPageStateKey.currentState?.refreshState();
      } else if (page == 3) {
        settingsPageStateKey.currentState?.refreshState();
        settingsPageFrameworkStateKey.currentState?.refreshState();
      }
    }
  }

  return true;
}

Map<String, dynamic> getSettingConstants(Map<String, dynamic> userSettings) {
  Map<String, dynamic> themeSetting = {
    "system": ThemeMode.system,
    "light": ThemeMode.light,
    "dark": ThemeMode.dark,
    "black": ThemeMode.dark,
  };

  Map<String, dynamic> userSettingsNew = {...userSettings};
  userSettingsNew["theme"] = themeSetting[userSettings["theme"]];
  userSettingsNew["accentColor"] =
      HexColor(userSettings["accentColor"]).withOpacity(1);
  return userSettingsNew;
}

Future<Map<String, dynamic>> getUserSettings() async {
  Map<String, dynamic> userPreferencesDefault = await getDefaultPreferences();

  String? userSettings = sharedPreferences.getString('userSettings');
  try {
    if (userSettings == null) {
      throw ("no settings on file");
    }
    print("Found user settings on file");

    Map<String, dynamic> userSettingsJSON = json.decode(userSettings);

    //Set to defaults if a new setting is added, but no entry saved
    userPreferencesDefault.forEach((key, value) {
      userSettingsJSON =
          attemptToMigrateCyclePreferences(userSettingsJSON, key);
      if (userSettingsJSON[key] == null) {
        userSettingsJSON[key] = userPreferencesDefault[key];
      }
    });
    return userSettingsJSON;
  } catch (e) {
    print("There was an error, settings corrupted: " + e.toString());
    await sharedPreferences.setString(
        'userSettings', json.encode(userPreferencesDefault));
    return userPreferencesDefault;
  }
}

// Returns the name of the language given a key, if key is System will return system translated label
String languageDisplayFilter(String languageKey) {
  if (supportedLanguageNames[languageKey] != null) {
    return supportedLanguageNames[languageKey]!;
  }
  if (languageKey == "System") return "system".tr();
  return languageKey;
}

void openLanguagePicker(BuildContext context) {
  openBottomSheet(
    context,
    PopupFramework(
      title: "language".tr(),
      child: RadioItems(
        items: [
          "System",
          for (String localeKey in supportedLocales.keys) localeKey,
        ],
        initial: appStateSettings["locale"].toString(),
        displayFilter: languageDisplayFilter,
        onChanged: (value) async {
          appStateSettings["locale"] = value;
          if (value == "System") {
            context.resetLocale();
          } else if (supportedLocales[value] != null) {
            context.setLocale(supportedLocales[value]!);
          }
          updateSettings(
            "locale",
            value,
            pagesNeedingRefresh: [3],
            updateGlobalState: false,
          );
          WidgetSyncCoordinator.scheduleRefresh(
            delay: const Duration(milliseconds: 80),
          );
          await Future.delayed(const Duration(milliseconds: 50));
          initializeLocalizedMonthNames();
          popRoute(context);
        },
      ),
    ),
  );
}

Future<void> resetLanguageToSystem(BuildContext context) async {
  if (appStateSettings["locale"].toString() == "System") return;
  context.resetLocale();
  await updateSettings(
    "locale",
    "System",
    pagesNeedingRefresh: [],
    updateGlobalState: false,
  );
}

const String _backupExtraPrefsKey = '_ezwalletExtraPrefs';

const Set<String> _backupExcludedPrefKeys = {
  'userSettings',
  'clientID',
  'dateOfLastSyncedWithClient',
};

bool _shouldExcludePrefFromBackup(String key) {
  if (_backupExcludedPrefKeys.contains(key)) return true;
  final lower = key.toLowerCase();
  if (lower.startsWith('voice_model_') || lower.contains('sherpa')) return true;
  return false;
}

/// Captures all non-device-specific SharedPreferences entries with type tags
/// so they survive backup/restore across devices (excluding the 2 offline voice
/// model binaries which live separately on disk).
Map<String, dynamic> exportExtraSharedPreferences(SharedPreferences prefs) {
  final out = <String, dynamic>{};
  for (final key in prefs.getKeys()) {
    if (_shouldExcludePrefFromBackup(key)) continue;
    final value = prefs.get(key);
    if (value is bool) {
      out[key] = {'t': 'b', 'v': value};
    } else if (value is int) {
      out[key] = {'t': 'i', 'v': value};
    } else if (value is double) {
      out[key] = {'t': 'd', 'v': value};
    } else if (value is String) {
      out[key] = {'t': 's', 'v': value};
    } else if (value is List<String>) {
      out[key] = {'t': 'l', 'v': value};
    }
  }
  return out;
}

/// Restores type-tagged SharedPreferences entries from a backup map.
Future<int> restoreExtraSharedPreferences(
  SharedPreferences prefs,
  dynamic rawBackup,
) async {
  if (rawBackup is! Map) return 0;
  int count = 0;
  for (final entry in rawBackup.entries) {
    final key = entry.key.toString();
    if (_shouldExcludePrefFromBackup(key)) continue;
    final payload = entry.value;
    if (payload is! Map) continue;
    final type = payload['t'];
    final value = payload['v'];
    if (type == 'b' && value is bool) {
      await prefs.setBool(key, value);
      count++;
    } else if (type == 'i' && value is num) {
      await prefs.setInt(key, value.toInt());
      count++;
    } else if (type == 'd' && value is num) {
      await prefs.setDouble(key, value.toDouble());
      count++;
    } else if (type == 's' && value is String) {
      await prefs.setString(key, value);
      count++;
    } else if (type == 'l' && value is List) {
      await prefs.setStringList(
          key, value.map((e) => e.toString()).toList(growable: false));
      count++;
    }
  }
  return count;
}

// Backup user settings by creating an entry in the db
Future backupSettings() async {
  String userSettings = sharedPreferences.getString('userSettings') ?? "";
  if (userSettings == "") throw ("No settings stored");
  try {
    final decoded = json.decode(userSettings);
    if (decoded is Map<String, dynamic>) {
      decoded['appName'] = 'EZwallet';
      decoded['backupSource'] = 'EZwallet';
      decoded[_backupExtraPrefsKey] =
          exportExtraSharedPreferences(sharedPreferences);
      userSettings = json.encode(decoded);
    }
  } catch (_) {}
  await database.createOrUpdateSettings(
    AppSetting(
      settingsPk: 0,
      settingsJSON: userSettings,
      dateUpdated: DateTime.now(),
    ),
  );
  print("Created settings entry in DB");
}
