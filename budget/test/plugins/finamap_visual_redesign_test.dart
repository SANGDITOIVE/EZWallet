import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_vector_map_service.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_my_location_layer.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_pixel_layer.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_theme_helper.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_top_chrome.dart';
import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:vector_tile_renderer/vector_tile_renderer.dart' as vtr;

void main() {
  group('FinaMap v5.35 Visual Redesign', () {
    test('minimal vector style omits POI/housenumber and parses cleanly across themes',
        () {
      final snapshots = <String, PluginThemeSnapshot>{
        'okxLight': PluginThemeBridge.fromProTokens(ProTokens.okxLight),
        'okxDark': PluginThemeBridge.fromProTokens(ProTokens.okxDark),
        'pocketLight': PluginThemeBridge.fromProTokens(ProTokens.pocketLight),
      };

      for (final entry in snapshots.entries) {
        final name = entry.key;
        final snap = entry.value;
        final json = FinaMapVectorMapService.buildMinimalStyleJson(snap);
        final layers = (json['layers'] as List<dynamic>)
            .cast<Map<String, dynamic>>();

        final sourceLayers = layers
            .map((l) => l['source-layer']?.toString())
            .whereType<String>()
            .toSet();

        expect(sourceLayers.contains('poi'), isFalse,
            reason: '$name must omit noisy poi layer');
        expect(sourceLayers.contains('housenumber'), isFalse,
            reason: '$name must omit housenumber layer');
        expect(sourceLayers.contains('water'), isTrue,
            reason: '$name must include water');
        expect(sourceLayers.contains('transportation'), isTrue,
            reason: '$name must include transportation');
        expect(sourceLayers.contains('place'), isTrue,
            reason: '$name must include place');

        final bgLayer = layers.firstWhere((l) => l['id'] == 'background');
        final bgHex =
            (bgLayer['paint'] as Map<String, dynamic>)['background-color']
                as String;
        final parsedColor = Color(
          int.parse(bgHex.replaceFirst('#', ''), radix: 16) + 0xFF000000,
        );
        final luminance = parsedColor.computeLuminance();
        if (snap.isDark) {
          expect(luminance, lessThan(0.25),
              reason: '$name dark theme bg should be dark');
        } else {
          expect(luminance, greaterThan(0.60),
              reason: '$name light theme bg should be light');
        }

        // Verify vector_tile_renderer parses our style JSON cleanly.
        final parsedTheme = vtr.ThemeReader().read(json);
        expect(parsedTheme.tileSources, contains('openmaptiles'),
            reason: '$name must resolve openmaptiles source');
        expect(parsedTheme.layers, isNotEmpty);
      }
    });

    test('formatCompactCurrency formats VND and non-VND concisely', () {
      expect(FinaMapThemeHelper.formatCompactCurrency(0), '0 đ');
      expect(FinaMapThemeHelper.formatCompactCurrency(950), '950 đ');
      expect(FinaMapThemeHelper.formatCompactCurrency(45000), '45k đ');
      expect(FinaMapThemeHelper.formatCompactCurrency(1250000), '1,3tr đ');
      expect(FinaMapThemeHelper.formatCompactCurrency(2500000000), '2,5tỷ đ');
      expect(
        FinaMapThemeHelper.formatCompactCurrency(12.5, currency: 'USD'),
        '12,5 USD',
      );
      expect(
        FinaMapThemeHelper.formatCompactCurrency(1500, currency: 'USD'),
        '1,5k USD',
      );
    });

    testWidgets('FinaMapTopChrome renders 4 tabs and tilted FinaMap signboard cleanly',
        (tester) async {
      final snap = PluginThemeBridge.fromProTokens(ProTokens.okxLight);
      int tapped = -1;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: FinaMapTopChrome(
                    theme: snap,
                    activeIndex: 0,
                    reviewBadgeCount: 3,
                    onTabSelected: (i) => tapped = i,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bản đồ'), findsOneWidget);
      expect(find.text('Địa điểm'), findsOneWidget);
      expect(find.text('Cần duyệt (3)'), findsOneWidget);
      expect(find.text('Khám phá'), findsOneWidget);
      expect(find.text('FinaMap'), findsOneWidget);

      await tester.tap(find.text('Địa điểm'));
      expect(tapped, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('FinaMapPixelLayer and FinaMapMyLocationLayer paint inside FlutterMap',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 390,
              height: 844,
              child: FlutterMap(
                options: const MapOptions(
                  initialCenter: LatLng(21.0285, 105.8542),
                  initialZoom: 15.0,
                ),
                children: [
                  FinaMapPixelLayer(
                    cells: const <FinaMapPixelCell>[
                      FinaMapPixelCell(x: 832541, y: 461790, firstVisitedDay: 10),
                    ],
                    fogColor: const Color(0x66DCE4EE),
                    rimColor: const Color(0x660369A1),
                    livePosition: const LatLng(21.0285, 105.8542),
                    pinnedPoints: const <LatLng>[LatLng(21.0290, 105.8550)],
                  ),
                  const FinaMapMyLocationLayer(
                    position: LatLng(21.0285, 105.8542),
                    accuracyMeters: 18,
                    headingDegrees: 42,
                    dotColor: Color(0xFF0369A1),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(FinaMapPixelLayer), findsOneWidget);
      expect(find.byType(FinaMapMyLocationLayer), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
