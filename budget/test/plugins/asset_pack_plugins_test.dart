import 'dart:io';

import 'package:budget/v2_features/plugins/models/plugin_manifest.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/v2_features/plugins/services/plugin_package_validator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Official .ezplugin archive validation (all 21 packages)', () {
    test('every .ezplugin in ../plugins/packages validates cleanly', () {
      final pkgDir = Directory('../plugins/packages');
      expect(pkgDir.existsSync(), isTrue);

      final archives = pkgDir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.ezplugin'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

      expect(archives.length, 21);

      int apps = 0;
      int iconPacks = 0;
      int fontPacks = 0;
      int featureModules = 0;

      for (final file in archives) {
        final bytes = file.readAsBytesSync();
        final validated = PluginPackageValidator.validateZipBytes(bytes);
        expect(validated.packageSha256.length, 64);
        switch (validated.manifest.kind) {
          case PluginKind.app:
            apps++;
            expect(validated.manifest.entry.endsWith('.html'), isTrue);
            break;
          case PluginKind.iconPack:
            iconPacks++;
            expect(validated.manifest.pack['style'], isIn(['font', 'images']));
            break;
          case PluginKind.fontPack:
            fontPacks++;
            expect(
              validated.manifest.pack['fontFamily'],
              isA<String>().having((s) => s.isNotEmpty, 'non-empty', isTrue),
            );
            break;
          case PluginKind.featureModule:
            featureModules++;
            expect(validated.manifest.entry.endsWith('.json'), isTrue);
            break;
        }
      }

      expect(apps, 11);
      expect(iconPacks, 5);
      expect(fontPacks, 3);
      expect(featureModules, 2);
    });
  });

  group('AssetPackRuntime mutual exclusion & fallback invariants', () {
    tearDown(() async {
      AssetPackRuntime.activeIconPack.value = ActiveIconPackState.none;
      AssetPackRuntime.activeFontPack.value = ActiveFontPackState.defaultInter;
    });

    test('icon pack defaults to none (EzLucide) and switches exclusively', () {
      expect(AssetPackRuntime.activeIconPack.value.isActive, isFalse);

      AssetPackRuntime.activeIconPack.value = const ActiveIconPackState(
        pluginId: 'icon-pack-a',
        name: 'Pack A',
        version: '1.0.0',
        style: 'font',
        fontFamily: 'PackA',
        glyphCodepoints: {'food': 0xe56c},
      );
      expect(AssetPackRuntime.activeIconPack.value.pluginId, 'icon-pack-a');
      expect(
        AssetPackRuntime.activeIconPack.value.resolveFontCodepoint('food'),
        0xe56c,
      );

      // Switching to Pack B replaces Pack A exclusively.
      AssetPackRuntime.activeIconPack.value = const ActiveIconPackState(
        pluginId: 'icon-pack-b',
        name: 'Pack B',
        version: '1.0.0',
        style: 'images',
      );
      expect(AssetPackRuntime.activeIconPack.value.pluginId, 'icon-pack-b');
      expect(
        AssetPackRuntime.activeIconPack.value.resolveFontCodepoint('food'),
        isNull,
      );

      // Disabling reverts cleanly to built-in EzLucide.
      AssetPackRuntime.activeIconPack.value = ActiveIconPackState.none;
      expect(AssetPackRuntime.activeIconPack.value.isActive, isFalse);
    });

    test('font pack defaults to Inter and reverts cleanly on disable', () {
      expect(AssetPackRuntime.effectiveFontFamily, kDefaultFontFamily);

      AssetPackRuntime.activeFontPack.value = const ActiveFontPackState(
        pluginId: 'font-pack-dm-sans',
        name: 'Font DM Sans',
        version: '1.0.0',
        effectiveFontFamily: 'DMSans',
      );
      expect(AssetPackRuntime.effectiveFontFamily, 'DMSans');
      expect(AssetPackRuntime.activeFontPack.value.isCustomActive, isTrue);

      // Switching replaces previous pack exclusively.
      AssetPackRuntime.activeFontPack.value = const ActiveFontPackState(
        pluginId: 'font-pack-metropolis',
        name: 'Font Metropolis',
        version: '1.0.0',
        effectiveFontFamily: 'Metropolis',
      );
      expect(AssetPackRuntime.effectiveFontFamily, 'Metropolis');

      // Disabling reverts to Inter.
      AssetPackRuntime.activeFontPack.value = ActiveFontPackState.defaultInter;
      expect(AssetPackRuntime.effectiveFontFamily, 'Inter');
      expect(AssetPackRuntime.activeFontPack.value.isCustomActive, isFalse);
    });
  });
}
