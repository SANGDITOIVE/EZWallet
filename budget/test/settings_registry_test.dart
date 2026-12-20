// Path: test/settings_registry_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:budget/features/settings/registry/settings_registry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Map<String, dynamic> enMap;
  late Map<String, dynamic> viMap;

  setUpAll(() {
    enMap = jsonDecode(
      File('assets/translations/generated/en.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    viMap = jsonDecode(
      File('assets/translations/generated/vi.json').readAsStringSync(),
    ) as Map<String, dynamic>;
  });

  group('SettingsRegistry integrity', () {
    test('has no duplicate setting IDs', () {
      final Set<String> seen = <String>{};
      final List<String> dupes = <String>[];
      for (final SettingDescriptor d in SettingsRegistry.all) {
        if (!seen.add(d.id)) {
          dupes.add(d.id);
        }
      }
      expect(dupes, isEmpty, reason: 'Duplicate setting IDs found: $dupes');
    });

    test('has no duplicate titleKeys within the same hub', () {
      for (final SettingHub hub in SettingHub.values) {
        final Set<String> seen = <String>{};
        final List<String> dupes = <String>[];
        for (final SettingDescriptor d in SettingsRegistry.byHub(hub)) {
          if (!seen.add(d.titleKey)) {
            dupes.add('${hub.id}:${d.titleKey}');
          }
        }
        expect(dupes, isEmpty, reason: 'Duplicate titles in hub: $dupes');
      }
    });

    test('every hub titleKey and descriptor titleKey/descriptionKey exists in vi and en', () {
      final List<String> missingEn = <String>[];
      final List<String> missingVi = <String>[];

      void checkKey(String key) {
        if (!enMap.containsKey(key)) missingEn.add(key);
        if (!viMap.containsKey(key)) missingVi.add(key);
      }

      for (final SettingHub hub in SettingHub.values) {
        checkKey(hub.titleKey);
      }
      for (final SettingDescriptor d in SettingsRegistry.all) {
        checkKey(d.titleKey);
        if (d.descriptionKey != null) {
          checkKey(d.descriptionKey!);
        }
      }

      expect(missingEn, isEmpty, reason: 'Missing in en.json: $missingEn');
      expect(missingVi, isEmpty, reason: 'Missing in vi.json: $missingVi');
    });

    test('every hub has at least one descriptor', () {
      for (final SettingHub hub in SettingHub.values) {
        expect(SettingsRegistry.byHub(hub), isNotEmpty, reason: 'Empty hub: ${hub.id}');
      }
    });
  });

  group('Accent-insensitive & fuzzy search', () {
    String trVi(String key) => (viMap[key] ?? key).toString();
    String trEn(String key) => (enMap[key] ?? key).toString();

    test('finds Vietnamese settings without diacritics ("sao luu", "rung", "pin")', () {
      final resBackup = SettingsRegistry.searchGrouped('sao luu', translate: trVi);
      expect(resBackup[SettingHub.dataSync], isNotEmpty);

      final resHaptic = SettingsRegistry.searchGrouped('rung', translate: trVi);
      expect(resHaptic[SettingHub.appearance], isNotEmpty);

      final resBattery = SettingsRegistry.searchGrouped('pin', translate: trVi);
      expect(resBattery[SettingHub.automation], isNotEmpty);
    });

    test('finds English keywords and tolerates minor typos ("bakcup")', () {
      final resEn = SettingsRegistry.searchGrouped('battery', translate: trEn);
      expect(resEn[SettingHub.automation], isNotEmpty);

      final resTypo = SettingsRegistry.searchGrouped('bakcup', translate: trEn);
      expect(resTypo[SettingHub.dataSync], isNotEmpty);
    });

    test('respects visibility context during search', () {
      const ctxClassic = SettingVisibilityContext(
        isPro: false,
        isWeb: false,
        isIOS: false,
        isAndroid: true,
        isFullScreen: false,
      );
      final resClassic = SettingsRegistry.searchGrouped(
        'pocket glass',
        translate: trEn,
        visibilityContext: ctxClassic,
      );
      expect(resClassic, isEmpty);

      const ctxPro = SettingVisibilityContext(
        isPro: true,
        isWeb: false,
        isIOS: false,
        isAndroid: true,
        isFullScreen: false,
      );
      final resPro = SettingsRegistry.searchGrouped(
        'pocket glass',
        translate: trEn,
        visibilityContext: ctxPro,
      );
      expect(resPro[SettingHub.appearance], isNotEmpty);
    });
  });

  group('SettingsRecentsStore', () {
    test('records up to 3 unique recents in MRU order and clears cleanly', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();

      await SettingsRecentsStore.record(prefs, 'general.language');
      await SettingsRecentsStore.record(prefs, 'feel.haptics_enabled');
      await SettingsRecentsStore.record(prefs, 'sync.drive_account');
      await SettingsRecentsStore.record(prefs, 'security.biometric_lock');

      expect(
        SettingsRecentsStore.load(prefs),
        equals(<String>[
          'security.biometric_lock',
          'sync.drive_account',
          'feel.haptics_enabled',
        ]),
      );

      // Re-recording an existing item moves it to front without duplicating
      await SettingsRecentsStore.record(prefs, 'feel.haptics_enabled');
      expect(
        SettingsRecentsStore.load(prefs),
        equals(<String>[
          'feel.haptics_enabled',
          'security.biometric_lock',
          'sync.drive_account',
        ]),
      );

      await SettingsRecentsStore.clear(prefs);
      expect(SettingsRecentsStore.load(prefs), isEmpty);
    });
  });
}
