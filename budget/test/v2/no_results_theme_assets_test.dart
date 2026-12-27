import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_primitives.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/widgets/noResults.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrapWithTokens({
  required ProStyle style,
  required Brightness brightness,
  required Widget child,
}) {
  final ProTokens tokens = ProTokens.resolve(style, brightness);
  final ThemeData theme = ThemeData(
    brightness: brightness,
    useMaterial3: true,
    extensions: <ThemeExtension<dynamic>>[tokens],
  );
  return ProExperienceScope(
    motion: const MotionSettings(enabled: false),
    haptics: HapticService(settings: const HapticSettings(enabled: false)),
    child: MaterialApp(
      theme: theme,
      themeAnimationDuration: Duration.zero,
      home: Scaffold(body: Center(child: child)),
    ),
  );
}

void main() {
  late Map<String, dynamic> settingsBackup;
  late Map<String, ActiveDecorationPackState> decorBackup;

  setUp(() {
    settingsBackup = Map<String, dynamic>.from(appStateSettings);
    decorBackup =
        Map<String, ActiveDecorationPackState>.from(AssetPackRuntime.activeDecorations.value);
    appStateSettings['font'] = 'Inter';
    appStateSettings['batterySaver'] = false;
    appStateSettings['appAnimations'] = 0;
    AssetPackRuntime.activeDecorations.value = const <String, ActiveDecorationPackState>{};
  });

  tearDown(() {
    appStateSettings
      ..clear()
      ..addAll(settingsBackup);
    AssetPackRuntime.activeDecorations.value = decorBackup;
  });

  group('NoResults theme-aware 3D glass WebP assets', () {
    test('resolveAssetPath returns exact path for all 8 combinations', () {
      expect(
        NoResults.resolveAssetPath(
          noSearchResultsVariation: false,
          isPocket: false,
          isDark: true,
        ),
        'assets/images/empty_tx_web3_dark.webp',
      );
      expect(
        NoResults.resolveAssetPath(
          noSearchResultsVariation: false,
          isPocket: false,
          isDark: false,
        ),
        'assets/images/empty_tx_web3_light.webp',
      );
      expect(
        NoResults.resolveAssetPath(
          noSearchResultsVariation: false,
          isPocket: true,
          isDark: false,
        ),
        'assets/images/empty_tx_pocket_light.webp',
      );
      expect(
        NoResults.resolveAssetPath(
          noSearchResultsVariation: false,
          isPocket: true,
          isDark: true,
        ),
        'assets/images/empty_tx_pocket_dark.webp',
      );
      expect(
        NoResults.resolveAssetPath(
          noSearchResultsVariation: true,
          isPocket: false,
          isDark: true,
        ),
        'assets/images/empty_search_web3_dark.webp',
      );
      expect(
        NoResults.resolveAssetPath(
          noSearchResultsVariation: true,
          isPocket: false,
          isDark: false,
        ),
        'assets/images/empty_search_web3_light.webp',
      );
      expect(
        NoResults.resolveAssetPath(
          noSearchResultsVariation: true,
          isPocket: true,
          isDark: false,
        ),
        'assets/images/empty_search_pocket_light.webp',
      );
      expect(
        NoResults.resolveAssetPath(
          noSearchResultsVariation: true,
          isPocket: true,
          isDark: true,
        ),
        'assets/images/empty_search_pocket_dark.webp',
      );
    });

    final cases = <(ProStyle, Brightness, bool, String)>[
      (ProStyle.okx, Brightness.dark, false, 'assets/images/empty_tx_web3_dark.webp'),
      (ProStyle.okx, Brightness.light, false, 'assets/images/empty_tx_web3_light.webp'),
      (ProStyle.pocketGlass, Brightness.light, false, 'assets/images/empty_tx_pocket_light.webp'),
      (ProStyle.pocketGlass, Brightness.dark, false, 'assets/images/empty_tx_pocket_dark.webp'),
      (ProStyle.okx, Brightness.dark, true, 'assets/images/empty_search_web3_dark.webp'),
      (ProStyle.okx, Brightness.light, true, 'assets/images/empty_search_web3_light.webp'),
      (ProStyle.pocketGlass, Brightness.light, true, 'assets/images/empty_search_pocket_light.webp'),
      (ProStyle.pocketGlass, Brightness.dark, true, 'assets/images/empty_search_pocket_dark.webp'),
    ];

    for (final (style, brightness, isSearch, expectedAsset) in cases) {
      testWidgets('renders $expectedAsset for $style / $brightness / search=$isSearch',
          (tester) async {
        await tester.pumpWidget(_wrapWithTokens(
          style: style,
          brightness: brightness,
          child: NoResults(
            message: 'Empty',
            noSearchResultsVariation: isSearch,
          ),
        ));

        expect(find.byType(EmptyStateBreathing), findsOneWidget);
        expect(find.byType(ShaderMask), findsNothing);

        final imageFinder = find.byType(Image);
        expect(imageFinder, findsOneWidget);
        final Image img = tester.widget<Image>(imageFinder);
        final ImageProvider provider = img.image;
        String? assetName;
        if (provider is ResizeImage && provider.imageProvider is AssetImage) {
          assetName = (provider.imageProvider as AssetImage).assetName;
        } else if (provider is AssetImage) {
          assetName = provider.assetName;
        }
        expect(assetName, expectedAsset);
      });
    }

    testWidgets(
      'Pocket Glass ignores active icon-pack-pro-3d override while Web3 uses ShaderMask path',
      (tester) async {
        AssetPackRuntime.activeDecorations.value = <String, ActiveDecorationPackState>{
          kPluginIdPro3d: const ActiveDecorationPackState(
            pluginId: kPluginIdPro3d,
            name: 'Pro 3D',
            version: '1.0.0',
            role: AssetPackRole.pro3d,
            versionDirPath: '/nonexistent',
          ),
        };

        // Pocket Glass keeps bundled Pocket Glass WebP (no ShaderMask)
        await tester.pumpWidget(_wrapWithTokens(
          style: ProStyle.pocketGlass,
          brightness: Brightness.light,
          child: const NoResults(message: 'Empty'),
        ));
        expect(find.byType(ShaderMask), findsNothing);
        final Image pocketImg = tester.widget<Image>(find.byType(Image));
        final pocketProvider = pocketImg.image;
        final String pocketAsset = pocketProvider is ResizeImage
            ? (pocketProvider.imageProvider as AssetImage).assetName
            : (pocketProvider as AssetImage).assetName;
        expect(pocketAsset, 'assets/images/empty_tx_pocket_light.webp');

        // Web3 enters the Pro 3D plugin ShaderMask path (and falls back cleanly to bundled Web3 WebP when file absent)
        await tester.pumpWidget(_wrapWithTokens(
          style: ProStyle.okx,
          brightness: Brightness.dark,
          child: const NoResults(message: 'Empty'),
        ));
        expect(find.byType(ShaderMask), findsOneWidget);
        expect(find.byType(EmptyStateBreathing), findsOneWidget);
        final Image web3Img = tester.widget<Image>(find.byType(Image));
        final web3Provider = web3Img.image;
        final String web3Asset = web3Provider is ResizeImage
            ? (web3Provider.imageProvider as AssetImage).assetName
            : (web3Provider as AssetImage).assetName;
        expect(web3Asset, 'assets/images/empty_tx_web3_dark.webp');
      },
    );
  });
}
