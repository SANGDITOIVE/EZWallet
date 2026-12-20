import 'dart:convert';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/main.dart';
import 'package:budget/pages/editHomePage.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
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
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/radioItems.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/pages/activityPage.dart';
import 'package:budget/v2_features/widgets/widget_snapshot_service.dart';

Map<String, dynamic> appStateSettings = {};
bool isDatabaseCorrupted = false;
String databaseCorruptedError = "";
bool isDatabaseImportedOnThisSession = false;
PackageInfo? packageInfoGlobal;

/// Bundled font families that lack full Vietnamese diacritic/currency glyphs.
const Set<String> _nonVietnameseFonts = {"Avenir", "DMSans", "Metropolis"};

/// Resolves the active font family safely for Vietnamese & Latin text.
/// Returns `null` for `(Platform)` so Flutter uses the native OS font (Roboto/SF),
/// and remaps legacy non-Vietnamese fonts to `Inter`.
String? getResolvedFontFamily([String? rawFont]) {
  final String font =
      (rawFont ?? appStateSettings["font"]?.toString() ?? "Inter").trim();
  if (font.isEmpty || font == "(Platform)") {
    return null;
  }
  if (_nonVietnameseFonts.contains(font)) {
    return "Inter";
  }
  return font;
}

Future<bool> initializeSettings() async {
  packageInfoGlobal = await PackageInfo.fromPlatform();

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
    appStateSettings["accentColor"] = await getAccentColorSystemString();
  }

  await attemptToMigrateSetLongTermLoansAmountTo0();
  await attemptToMigrateMissingCategoryAndObjectiveIcons();
  attemptToMigrateCustomNumberFormattingSettings();
  attemptToMigrateProExperienceSettings();

  // Avenir, DM Sans and Metropolis lack Vietnamese glyphs (ệ, ặ, ư, ơ, ₫ ...),
  // which caused mixed/broken fonts. Move users to Inter, which has full coverage.
  if (const ["Avenir", "DMSans", "Metropolis"]
      .contains(appStateSettings["font"])) {
    appStateSettings["font"] = "Inter";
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
    appStateSettings["numLogins"] = appStateSettings["numLogins"] + 1;
  }

  appStateSettings["appOpenedHour"] = DateTime.now().hour;
  appStateSettings["appOpenedMinute"] = DateTime.now().minute;

  String? retrievedClientID = await sharedPreferences.getString("clientID");
  if (retrievedClientID == null) {
    String systemID = await getDeviceInfo();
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

  timeDilation = double.parse(appStateSettings["animationSpeed"].toString());

  selectedWalletPkController.add(SelectedWalletPk(
      selectedWalletPk: appStateSettings["selectedWalletPk"] ?? "0"));

  Map<String, dynamic> defaultPreferences = await getDefaultPreferences();

  fixHomePageOrder(defaultPreferences, "homePageOrder");
  fixHomePageOrder(defaultPreferences, "homePageOrderFullScreen");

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
  'appStyle',
  'appBrightness',
  'widgetTheme',
  'showTotalSpentForBudget',
  'showTotalSpentForObjective',
  'selectedPeriodCycleTypeNetWorth',
  'cyclePeriodLengthNetWorth',
  'cycleStartDateNetWorth',
};

/// One-time migration for Pro Experience settings (pure SharedPreferences).
/// Preserves Classic as default and enables Haptics at `light` intensity if the
/// user had explicitly enabled any of the 4 legacy haptic toggles.
void attemptToMigrateProExperienceSettings() {
  // Always ensure newly introduced Pro style keys have safe defaults for both
  // fresh installs and existing users (without overwriting saved choices).
  appStateSettings[ProSettingKeys.proStyle] ??= ProStyle.okx.storageKey;
  appStateSettings[ProSettingKeys.proLightGlass] ??= false;
  appStateSettings[ProSettingKeys.subscriptionsStringCut] ??= true;

  if (appStateSettings[ProSettingKeys.hapticsMigratedV1] == true) return;
  appStateSettings[ProSettingKeys.appStyle] ??= AppStyle.classic.storageKey;
  appStateSettings[ProSettingKeys.appBrightness] ??=
      AppBrightness.system.storageKey;
  appStateSettings[ProSettingKeys.motionEnabled] ??= true;
  appStateSettings[ProSettingKeys.hapticsPromptDismissed] ??= false;

  final bool hadLegacyHaptic = ProSettingKeys.legacyHapticKeys
      .any((String key) => appStateSettings[key] == true);
  if (hadLegacyHaptic) {
    appStateSettings[ProSettingKeys.hapticsEnabled] = true;
    appStateSettings[ProSettingKeys.hapticIntensity] = 'light';
  } else {
    appStateSettings[ProSettingKeys.hapticsEnabled] ??= false;
    appStateSettings[ProSettingKeys.hapticIntensity] ??= 'normal';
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
        purchasesStateKey.currentState?.refreshState();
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
  if (languageNamesJSON[languageKey] != null) {
    return languageNamesJSON[languageKey].toString().capitalizeFirstofEach;
  }
  // if (supportedLanguagesSet.contains(item))
  //   return supportedLanguagesSet[item];
  if (languageKey == "System") return "system".tr();
  return languageKey;
}

void openLanguagePicker(BuildContext context) {
  print(appStateSettings["locale"]);
  openBottomSheet(
    context,
    PopupFramework(
      title: "language".tr(),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: 10),
            child: TranslationsHelp(),
          ),
          RadioItems(
            items: [
              "System",
              for (String localeKey in supportedLocales.keys) localeKey,
            ],
            initial: appStateSettings["locale"].toString(),
            displayFilter: languageDisplayFilter,
            onChanged: (value) async {
              // Need to update this value first because our RootBundleAssetLoaderCustomLocaleLoader
              // makes use of this value for some languages
              appStateSettings["locale"] = value;
              if (value == "System") {
                context.resetLocale();
              } else {
                if (supportedLocales[value] != null)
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
              await Future.delayed(Duration(milliseconds: 50));
              initializeLocalizedMonthNames();
              popRoute(context);
            },
          ),
        ],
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

class TranslationsHelp extends StatelessWidget {
  const TranslationsHelp({
    super.key,
    this.showIcon = true,
    this.backgroundColor,
  });

  final bool showIcon;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Tappable(
      onTap: () {
        openUrl('https://github.com/SANGDITOIVE/EZWallet/issues');
      },
      onLongPress: () {
        copyToClipboard("https://github.com/SANGDITOIVE/EZWallet/issues");
      },
      color: backgroundColor ??
          Theme.of(context).colorScheme.secondaryContainer.withOpacity(0.7),
      borderRadius: getPlatform() == PlatformOS.isIOS ? 10 : 15,
      child: Padding(
        padding:
            const EdgeInsetsDirectional.symmetric(horizontal: 15, vertical: 12),
        child: Row(
          children: [
            if (showIcon)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 12),
                child: Icon(
                  appStateSettings["outlinedIcons"]
                      ? Icons.connect_without_contact_outlined
                      : Icons.connect_without_contact_rounded,
                  color: Theme.of(context).colorScheme.secondary,
                  size: 31,
                ),
              ),
            Expanded(
              child: TextFont(
                text: "",
                textColor: getColor(context, "black"),
                textAlign:
                    showIcon == true ? TextAlign.start : TextAlign.center,
                richTextSpan: [
                  TextSpan(
                    text: "translations-help".tr() + " ",
                    style: TextStyle(
                      color: getColor(context, "black"),
                      fontFamily: getResolvedFontFamily(),
                      fontFamilyFallback: const ['Inter'],
                    ),
                  ),
                  TextSpan(
                    text: 'github.com/SANGDITOIVE/EZWallet',
                    style: TextStyle(
                      decoration: TextDecoration.underline,
                      decorationStyle: TextDecorationStyle.solid,
                      decorationColor:
                          getColor(context, "unPaidOverdue").withOpacity(0.8),
                      color:
                          getColor(context, "unPaidOverdue").withOpacity(0.8),
                      fontFamily: getResolvedFontFamily(),
                      fontFamilyFallback: const ['Inter'],
                    ),
                  ),
                ],
                maxLines: 5,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
