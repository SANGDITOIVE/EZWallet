import 'dart:io';

import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/classic_icon_mapping.dart';
import 'package:budget/core/theme/ez_icon.dart';
import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/core/theme/pro_assets.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/pages/homePage/homePageUsername.dart';
import 'package:budget/struct/categoryVectorIcons.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/plugins/models/plugin_catalog_meta.dart';
import 'package:budget/v2_features/plugins/models/plugin_manifest.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/widgets/categoryEntry.dart';
import 'package:budget/widgets/categoryIcon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

TransactionCategory _cat({
  required String pk,
  required String name,
  required String iconName,
  String colour = '#22C55E',
  bool income = false,
}) {
  return TransactionCategory(
    categoryPk: pk,
    name: name,
    colour: colour,
    iconName: iconName,
    dateCreated: DateTime(2026, 1, 1),
    order: 0,
    income: income,
  );
}

Widget _wrapPro(Widget child, {Brightness brightness = Brightness.dark}) {
  final tokens = ProTokens.resolve(ProStyle.okx, brightness);
  return MaterialApp(
    theme: ThemeData(
      brightness: brightness,
      extensions: <ThemeExtension<dynamic>>[tokens],
    ),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  setUp(() {
    appStateSettings['font'] = 'Inter';
    appStateSettings['colorTintCategoryIcon'] = false;
    appStateSettings['disableShadows'] = true;
    AssetPackRuntime.activeIconPack.value = ActiveIconPackState.none;
    AssetPackRuntime.activeFontPack.value = ActiveFontPackState.defaultInter;
    AssetPackRuntime.activeDecorations.value =
        const <String, ActiveDecorationPackState>{};
  });

  tearDown(() {
    AssetPackRuntime.activeIconPack.value = ActiveIconPackState.none;
    AssetPackRuntime.activeFontPack.value = ActiveFontPackState.defaultInter;
    AssetPackRuntime.activeDecorations.value =
        const <String, ActiveDecorationPackState>{};
  });

  group('Classic color mapping integrity', () {
    test('every mapped classic PNG stem exists in plugin_samples/icon_pack_classic_color/icons', () {
      final dir = Directory('plugin_samples/icon_pack_classic_color/icons');
      expect(dir.existsSync(), isTrue);
      final stems = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.png'))
          .map((f) => p.basenameWithoutExtension(f.path))
          .toSet();
      expect(stems.length, 277);
      for (final entry in kSemanticToClassicColorPng.entries) {
        expect(
          stems.contains(entry.value),
          isTrue,
          reason: 'Missing PNG "${entry.value}.png" for key "${entry.key}"',
        );
      }
    });
  });

  group('Icon parity across Transactions, Spending Overview & Vector Helper', () {
    testWidgets('default Pro Dark renders monochrome EzLucide across all 3 widgets', (tester) async {
      final food = _cat(pk: 'c1', name: 'Ăn uống', iconName: 'mi:restaurant');

      await tester.pumpWidget(_wrapPro(Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CategoryIcon(category: food, size: 24, canEditByLongPress: false),
          CategoryIconPercent(
            category: food,
            percent: 45,
            size: 24,
            progressBackgroundColor: Colors.grey,
            percentageOffset: 0,
          ),
          CategoryVectorOrAssetIcon(
            iconName: food.iconName,
            categoryName: food.name,
            size: 24,
          ),
        ],
      )));

      final icons = tester.widgetList<Icon>(find.byType(Icon)).toList();
      expect(icons.length, 3);
      for (final icon in icons) {
        expect(icon.icon, equals(EzLucide.utensils));
        expect(icon.color, equals(icons.first.color));
      }
      expect(find.byType(Image), findsNothing);
    });

    testWidgets('classic-color pack switches BOTH CategoryIcon and CategoryIconPercent live for mi: AND legacy PNG', (tester) async {
      final classicDir = Directory('plugin_samples/icon_pack_classic_color/icons');
      final Map<String, String> imageMap = {};
      for (final entity in classicDir.listSync().whereType<File>()) {
        imageMap[p.basename(entity.path)] = entity.path;
        imageMap[p.basenameWithoutExtension(entity.path)] = entity.path;
      }

      final modernFood = _cat(pk: 'c1', name: 'Ăn uống', iconName: 'mi:restaurant');
      final legacyCafe = _cat(pk: 'c2', name: 'Cà phê', iconName: 'coffee.png');

      await tester.pumpWidget(_wrapPro(Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CategoryIcon(category: modernFood, size: 24, canEditByLongPress: false),
          CategoryIconPercent(
            category: modernFood,
            percent: 60,
            size: 24,
            progressBackgroundColor: Colors.grey,
            percentageOffset: 0,
          ),
          CategoryIcon(category: legacyCafe, size: 24, canEditByLongPress: false),
        ],
      )));

      expect(find.byType(Image), findsNothing);

      // Activate classic color pack live
      AssetPackRuntime.activeIconPack.value = ActiveIconPackState(
        pluginId: kPluginIdClassicColor,
        name: 'Icon Danh Mục Màu Cổ Điển',
        version: '1.0.0',
        style: 'images',
        imagePaths: imageMap,
      );
      await tester.pump();

      expect(find.byType(Image), findsNWidgets(3));
      expect(find.byType(EzCategoryGraphic), findsNWidgets(3));
    });

    testWidgets('material-symbols font pack switches CategoryIcon and CategoryIconPercent live via Text glyphs', (tester) async {
      final food = _cat(pk: 'c1', name: 'Ăn uống', iconName: 'mi:restaurant');
      await tester.pumpWidget(_wrapPro(Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CategoryIcon(category: food, size: 24, canEditByLongPress: false),
          CategoryIconPercent(
            category: food,
            percent: 30,
            size: 24,
            progressBackgroundColor: Colors.grey,
            percentageOffset: 0,
          ),
        ],
      )));

      AssetPackRuntime.activeIconPack.value = const ActiveIconPackState(
        pluginId: kPluginIdMaterialSymbols,
        name: 'Material Symbols Rounded',
        version: '1.0.0',
        style: 'font',
        fontFamily: 'EzMaterialSymbolsRounded',
        glyphCodepoints: {'restaurant': 58732, 'food': 58732},
      );
      await tester.pump();

      final glyphTexts = tester
          .widgetList<Text>(find.byType(Text))
          .where((t) => t.style?.fontFamily == 'EzMaterialSymbolsRounded')
          .toList();
      expect(glyphTexts.length, 2);
      expect(glyphTexts.first.data, String.fromCharCode(58732));
    });
  });

  group('Independent decorations, ProAssets fallback & PartyHat', () {
    test('role classification and combined overlay warning invariants', () {
      expect(classifyPackRole(kPluginIdClassicColor, PluginKind.iconPack), AssetPackRole.categoryIcons);
      expect(classifyPackRole(kPluginIdMaterialSymbols, PluginKind.iconPack), AssetPackRole.categoryIcons);
      expect(classifyPackRole(kPluginIdPro3d, PluginKind.iconPack), AssetPackRole.pro3d);
      expect(classifyPackRole(kPluginIdFestiveFun, PluginKind.iconPack), AssetPackRole.festive);
      expect(classifyPackRole('font-pack-avenir', PluginKind.fontPack), AssetPackRole.font);

      expect(AssetPackRuntime.hasCombinedVisualOverlays, isFalse);

      // Enable Pro 3D only -> no warning
      AssetPackRuntime.activeDecorations.value = {
        kPluginIdPro3d: const ActiveDecorationPackState(
          pluginId: kPluginIdPro3d,
          name: '3D Pro',
          version: '1.0.0',
          role: AssetPackRole.pro3d,
          versionDirPath: '.',
        ),
      };
      expect(AssetPackRuntime.isPro3dActive, isTrue);
      expect(AssetPackRuntime.hasCombinedVisualOverlays, isFalse);

      // Enable Festive alongside Pro 3D -> allowed + triggers warning!
      AssetPackRuntime.activeDecorations.value = {
        ...AssetPackRuntime.activeDecorations.value,
        kPluginIdFestiveFun: const ActiveDecorationPackState(
          pluginId: kPluginIdFestiveFun,
          name: 'Festive',
          version: '1.0.0',
          role: AssetPackRole.festive,
          versionDirPath: '.',
        ),
      };
      expect(AssetPackRuntime.isPro3dActive, isTrue);
      expect(AssetPackRuntime.isFestiveActive, isTrue);
      expect(AssetPackRuntime.hasCombinedVisualOverlays, isTrue);
    });

    testWidgets('ProAssets.image shows fallback when inactive and upgrades live when Pro 3D enabled', (tester) async {
      final badgeFile = File('plugin_samples/icon_pack_pro_3d/icons/badge_ez_dark.webp');
      expect(badgeFile.existsSync(), isTrue);

      await tester.pumpWidget(_wrapPro(
        ProAssets.image(
          'badge_ez_dark.webp',
          width: 48,
          height: 48,
          fallback: const Icon(EzLucide.layoutGrid, key: ValueKey('fallback-badge')),
        ),
      ));

      expect(find.byKey(const ValueKey('fallback-badge')), findsOneWidget);
      expect(find.byType(Image), findsNothing);

      AssetPackRuntime.activeDecorations.value = {
        kPluginIdPro3d: ActiveDecorationPackState(
          pluginId: kPluginIdPro3d,
          name: 'Bộ Icon 3D Pro',
          version: '1.0.0',
          role: AssetPackRole.pro3d,
          versionDirPath: badgeFile.parent.path,
          imagePaths: {'badge_ez_dark.webp': badgeFile.path},
        ),
      };
      await tester.pump();

      expect(find.byType(Image), findsOneWidget);
      expect(find.byKey(const ValueKey('fallback-badge')), findsNothing);
    });

    testWidgets('PartyHat shows immediately on Pro theme phone when Festive Fun is enabled', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final santaFile = File('plugin_samples/icon_pack_festive_fun/icons/santa-hat.png');
      final partyFile = File('plugin_samples/icon_pack_festive_fun/icons/party-hat.png');
      expect(santaFile.existsSync(), isTrue);
      expect(partyFile.existsSync(), isTrue);

      await tester.pumpWidget(_wrapPro(
        const PartyHat(child: Text('Xin chào')),
      ));
      expect(find.byType(Image), findsNothing);

      AssetPackRuntime.activeDecorations.value = {
        kPluginIdFestiveFun: ActiveDecorationPackState(
          pluginId: kPluginIdFestiveFun,
          name: 'Trang Trí Lễ Hội',
          version: '1.0.0',
          role: AssetPackRole.festive,
          versionDirPath: santaFile.parent.path,
          imagePaths: {
            'santa-hat.png': santaFile.path,
            'party-hat.png': partyFile.path,
          },
        ),
      };
      await tester.pump();

      expect(find.byType(Image), findsOneWidget);
    });
  });

  group('Font Pack resolution & preview assets integrity', () {
    test('getResolvedFontFamily tracks AssetPackRuntime live', () {
      expect(getResolvedFontFamily(), 'Inter');
      AssetPackRuntime.activeFontPack.value = const ActiveFontPackState(
        pluginId: 'font-pack-roboto-condensed',
        name: 'Font Roboto Condensed',
        version: '1.0.0',
        effectiveFontFamily: 'RobotoCondensed',
      );
      expect(getResolvedFontFamily(), 'RobotoCondensed');
      AssetPackRuntime.activeFontPack.value = ActiveFontPackState.defaultInter;
      expect(getResolvedFontFamily(), 'Inter');
    });

    test('all 8 bundled thumbnails and 8 GitHub preview cards exist and stay lean', () {
      const packIds = [
        'icon-pack-classic-color',
        'icon-pack-material-symbols',
        'icon-pack-pro-3d',
        'icon-pack-festive-fun',
        'font-pack-avenir',
        'font-pack-dm-sans',
        'font-pack-metropolis',
        'font-pack-roboto-condensed',
      ];
      int totalArtBytes = 0;
      for (final id in packIds) {
        final artPath = PluginCatalogMeta.artAssetPathOf(id);
        expect(artPath, isNotNull);
        final artFile = File(artPath!);
        expect(artFile.existsSync(), isTrue, reason: 'Missing thumbnail: $artPath');
        totalArtBytes += artFile.lengthSync();

        final prevFile = File('../plugins/previews/$id.webp');
        expect(prevFile.existsSync(), isTrue, reason: 'Missing preview: ${prevFile.path}');
        expect(PluginCatalogMeta.previewImageUrlOf(id), contains('$id.webp'));
      }
      expect(totalArtBytes, lessThanOrEqualTo(80 * 1024));
    });
  });
}
