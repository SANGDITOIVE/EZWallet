import 'dart:convert';
import 'dart:io';

import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/v2_features/finamap/models/finamap_constants.dart';
import 'package:budget/v2_features/finamap/models/finamap_models.dart';
import 'package:budget/v2_features/finamap/services/finamap_fog_geometry.dart';
import 'package:budget/v2_features/finamap/services/finamap_storage_repository.dart';
import 'package:budget/v2_features/finamap/services/finamap_vector_map_service.dart';
import 'package:budget/v2_features/finamap/services/multi_source_poi_service.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_theme_helper.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_top_chrome.dart';
import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'finamap_test_helpers.dart';

double _signedRingArea(List<List<double>> closedRing) {
  double sum = 0.0;
  for (int i = 0; i < closedRing.length - 1; i++) {
    final a = closedRing[i];
    final b = closedRing[i + 1];
    sum += a[0] * b[1] - b[0] * a[1];
  }
  return sum * 0.5;
}

void main() {
  setUpAll(setupWindowsSqliteForTests);

  group('FinaMap v5.36 MapLibre GPU & POI Upgrade', () {
    test('minimal MapLibre style includes glyphs, Noto Sans, and omits POI/housenumber across all 5 themes',
        () {
      final snapshots = <String, PluginThemeSnapshot>{
        'okxLight': PluginThemeBridge.fromProTokens(ProTokens.okxLight),
        'okxDark': PluginThemeBridge.fromProTokens(ProTokens.okxDark),
        'pocketLight': PluginThemeBridge.fromProTokens(ProTokens.pocketLight),
        'pocketDark': PluginThemeBridge.fromProTokens(ProTokens.pocketDark),
        'classic': PluginThemeBridge.fromProTokens(ProTokens.okxLight),
      };

      for (final entry in snapshots.entries) {
        final name = entry.key;
        final snap = entry.value;
        final json = FinaMapVectorMapService.buildMinimalStyleJson(snap);

        expect(json['version'], 8);
        expect(
          json['glyphs'],
          'https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf',
        );
        final src = (json['sources'] as Map<String, dynamic>)['openmaptiles']
            as Map<String, dynamic>;
        expect(src['type'], 'vector');
        expect(src['url'], 'https://tiles.openfreemap.org/planet');

        final layers =
            (json['layers'] as List<dynamic>).cast<Map<String, dynamic>>();
        final sourceLayers = layers
            .map((l) => l['source-layer']?.toString())
            .whereType<String>()
            .toSet();

        expect(sourceLayers.contains('poi'), isFalse,
            reason: '$name must omit noisy poi layer');
        expect(sourceLayers.contains('housenumber'), isFalse,
            reason: '$name must omit housenumber layer');
        expect(sourceLayers.contains('water'), isTrue);
        expect(sourceLayers.contains('transportation'), isTrue);
        expect(sourceLayers.contains('place'), isTrue);

        // Every symbol layer must specify Noto Sans fonts hosted by OpenFreeMap.
        for (final layer in layers.where((l) => l['type'] == 'symbol')) {
          final layout = layer['layout'] as Map<String, dynamic>;
          final fonts = (layout['text-font'] as List<dynamic>).cast<String>();
          expect(fonts, isNotEmpty);
          expect(fonts.first.startsWith('Noto Sans'), isTrue,
              reason: '${layer['id']} must use OpenFreeMap Noto Sans glyphs');
        }

        // Valid JSON encoding.
        final encoded = FinaMapVectorMapService.buildMinimalStyleString(snap);
        expect(() => jsonDecode(encoded), returnsNormally);
      }
    });

    test('FinaMapFogGeometry builds closed RFC 7946 world polygon with holes and inner lakes',
        () {
      // Single cell at zoom-19 -> 1 occupied zoom-18 cell.
      final single = FinaMapFogGeometry.build(
        cells: const <FinaMapPixelCell>[
          FinaMapPixelCell(x: 832540, y: 461790, firstVisitedDay: 10),
        ],
      );
      expect(single.occupiedCellCount, 1);
      expect(single.loopCount, 1);
      final singleWorld =
          (single.fogFeatureCollection['features'] as List<dynamic>).first
              as Map<String, dynamic>;
      final singleCoords = ((singleWorld['geometry'] as Map<String, dynamic>)[
          'coordinates'] as List<dynamic>);
      expect(singleCoords.length, 2); // Outer world ring + 1 hole
      final hole = (singleCoords[1] as List<dynamic>).cast<List<double>>();
      expect(hole.first, hole.last); // Closed ring
      expect(_signedRingArea(hole), lessThan(0)); // CW winding for hole
      expect(
        (single.farTrailFeatureCollection['features'] as List<dynamic>).length,
        1,
      );

      // 3x3 hollow ring at zoom-18 (using zoom-19 coords * 2) -> 1 outer hole + 1 inner unvisited lake!
      const baseX = 416270;
      const baseY = 230894;
      final ringCells = <FinaMapPixelCell>[];
      for (int dx = 0; dx < 3; dx++) {
        for (int dy = 0; dy < 3; dy++) {
          if (dx == 1 && dy == 1) continue; // Unvisited center lake
          ringCells.add(
            FinaMapPixelCell(
              x: (baseX + dx) * 2,
              y: (baseY + dy) * 2,
              firstVisitedDay: dx == 0 ? 1 : 2,
            ),
          );
        }
      }

      final hollow = FinaMapFogGeometry.build(cells: ringCells);
      expect(hollow.occupiedCellCount, 8);
      expect(hollow.loopCount, 2);
      final features =
          hollow.fogFeatureCollection['features'] as List<dynamic>;
      expect(features.length, 2); // World polygon + 1 inner unvisited lake
      final lakeFeature = features[1] as Map<String, dynamic>;
      expect((lakeFeature['properties'] as Map)['kind'], 'lake');
      final lakeRing = (((lakeFeature['geometry'] as Map)['coordinates']
              as List<dynamic>)
          .first as List<dynamic>)
          .cast<List<double>>();
      expect(lakeRing.first, lakeRing.last);
      expect(_signedRingArea(lakeRing), greaterThan(0)); // CCW lake

      // Replay filtering excludes day 2 cells.
      final replayDay1 = FinaMapFogGeometry.build(
        cells: ringCells,
        maxReplayDay: 1,
      );
      expect(replayDay1.occupiedCellCount, 3);
      expect(replayDay1.loopCount, 1);

      // Empty cells -> world cover only, zero fake GPS blob.
      final empty = FinaMapFogGeometry.build(cells: const []);
      expect(empty.occupiedCellCount, 0);
      expect(empty.loopCount, 0);
      final emptyWorld = ((empty.fogFeatureCollection['features'] as List)
          .first as Map)['geometry']['coordinates'] as List;
      expect(emptyWorld.length, 1);
    });

    test('MultiSourcePoiService rejects non-VN Photon matches and parses ArcGIS & Google Maps URLs',
        () {
      // Photon returns Benagues (FR) and Beňuš (SK) plus a local VN cafe.
      final photonBody = jsonEncode(<String, dynamic>{
        'type': 'FeatureCollection',
        'features': <Map<String, dynamic>>[
          <String, dynamic>{
            'properties': <String, dynamic>{
              'name': 'Benagues',
              'countrycode': 'FR',
            },
            'geometry': <String, dynamic>{
              'coordinates': <double>[1.608, 43.095],
            },
          },
          <String, dynamic>{
            'properties': <String, dynamic>{
              'name': 'Beňuš',
              'countrycode': 'SK',
            },
            'geometry': <String, dynamic>{
              'coordinates': <double>[19.744, 48.833],
            },
          },
          <String, dynamic>{
            'properties': <String, dynamic>{
              'name': 'Beanbus Coffee',
              'street': 'Nguyễn Lương Bằng',
              'city': 'Hải Dương',
              'countrycode': 'VN',
            },
            'geometry': <String, dynamic>{
              'coordinates': <double>[106.302, 20.937],
            },
          },
        ],
      });
      final photonHits = MultiSourcePoiService.parsePhotonFeaturesJson(
        photonBody,
        query: 'beanbus',
        biasLat: 20.937,
        biasLng: 106.302,
      );
      expect(photonHits.length, 1);
      expect(photonHits.first.name, 'Beanbus Coffee');

      // ArcGIS nearby JSON parsing.
      final arcgisBody = jsonEncode(<String, dynamic>{
        'candidates': <Map<String, dynamic>>[
          <String, dynamic>{
            'address': 'Cafe Trà Sữa Tụi Mình',
            'location': <String, dynamic>{'x': 106.3139, 'y': 20.9375},
            'attributes': <String, dynamic>{
              'PlaceName': 'Cafe Trà Sữa Tụi Mình',
              'Place_addr': '230 Nguyễn Lương Bằng, Hải Phòng',
              'Distance': 74.0,
            },
          },
        ],
      });
      final arcgisHits = MultiSourcePoiService.parseArcGisCandidatesJson(
        arcgisBody,
        biasLat: 20.9373,
        biasLng: 106.3146,
      );
      expect(arcgisHits.length, 1);
      expect(arcgisHits.first.name, 'Cafe Trà Sữa Tụi Mình');
      expect(arcgisHits.first.distanceMeters, 74.0);

      // Google Maps URL parsing (@lat,lng and !3d...!4d...).
      final g1 = MultiSourcePoiService.parseGoogleMapsCoordinates(
        'https://www.google.com/maps/place/Beanbus+Coffee/@20.9371,106.3025,17z/data=!3d20.93725!4d106.30261',
      );
      expect(g1, isNotNull);
      expect(g1!.name, 'Beanbus Coffee');
      expect(g1.lat, closeTo(20.93725, 0.0001));
      expect(g1.lng, closeTo(106.30261, 0.0001));

      final g2 = MultiSourcePoiService.parseGoogleMapsCoordinates(
        'https://maps.google.com/?q=21.0285,105.8542',
      );
      expect(g2, isNotNull);
      expect(g2!.lat, closeTo(21.0285, 0.0001));
      expect(g2.lng, closeTo(105.8542, 0.0001));

      // LAST !3d...!4d... pair must win over earlier nested pair and @lat,lng.
      final gLastPin = MultiSourcePoiService.parseGoogleMapsCoordinates(
        'https://www.google.com/maps/place/Beanbus/@20.9000,106.3000,15z/data=!3d20.9111!4d106.3111!8m2!3d20.93725!4d106.30261',
      );
      expect(gLastPin, isNotNull);
      expect(gLastPin!.lat, closeTo(20.93725, 0.00001));
      expect(gLastPin.lng, closeTo(106.30261, 0.00001));
      expect(gLastPin.address, isEmpty);

      // Extract URL from Android Google Maps share text & detect raw coordinates.
      const shareText =
          'Beanbus Coffee Lab\nhttps://maps.app.goo.gl/abcXYZ?g_st=aw';
      expect(
        MultiSourcePoiService.extractUrlFromText(shareText),
        'https://maps.app.goo.gl/abcXYZ?g_st=aw',
      );
      expect(MultiSourcePoiService.looksLikeMapsLinkOrCoords(shareText), isTrue);
      expect(
        MultiSourcePoiService.looksLikeMapsLinkOrCoords(
          'https://share.google/xyz123',
        ),
        isTrue,
      );
      final rawCoords =
          MultiSourcePoiService.parseRawCoordinates('20.9373, 106.3146');
      expect(rawCoords, isNotNull);
      expect(rawCoords!.lat, closeTo(20.9373, 0.0001));
      expect(rawCoords.lng, closeTo(106.3146, 0.0001));
      expect(
        MultiSourcePoiService.parseRawCoordinates('95.0, 106.3146'),
        isNull,
      );
    });

    test('MultiSourcePoiService parses Google Maps HTML metadata and multi-hop share links',
        () async {
      // HTML og:title with "Name · Address" + og:image staticmap center.
      const htmlWithMeta = '''
<html><head>
<meta content="Beanbus Coffee Lab · 16 Hải Hưng, Hải Dương" property="og:title">
<meta content="https://maps.google.com/maps/api/staticmap?center=20.93725%2C106.30261&amp;zoom=17" property="og:image">
</head></html>
''';
      final parsedMeta = MultiSourcePoiService.parseGoogleMapsHtml(htmlWithMeta);
      expect(parsedMeta, isNotNull);
      expect(parsedMeta!.name, 'Beanbus Coffee Lab');
      expect(parsedMeta.address, '16 Hải Hưng, Hải Dương');
      expect(parsedMeta.lat, closeTo(20.93725, 0.0001));
      expect(parsedMeta.lng, closeTo(106.30261, 0.0001));

      // HTML APP_INITIALIZATION_STATE fallback when og:image absent.
      const htmlInitState = '''
<html><head><meta property="og:title" content="Google Maps"></head>
<body><script>window.APP_INITIALIZATION_STATE=[[[1234,106.3146,20.9373],[0,0,0],[null,null,20.93735,106.31465]]];</script></body></html>
''';
      final parsedInit = MultiSourcePoiService.parseGoogleMapsHtml(
        htmlInitState,
        fallbackName: 'HiHi Kafe',
      );
      expect(parsedInit, isNotNull);
      expect(parsedInit!.name, 'HiHi Kafe');
      expect(parsedInit.lat, closeTo(20.93735, 0.00001));
      expect(parsedInit.lng, closeTo(106.31465, 0.00001));

      // Multi-hop redirect chain: share.google -> maps.app.goo.gl -> google.com/maps?ftid=... -> HTML.
      final mockClient = MockClient((req) async {
        final u = req.url.toString();
        if (u.startsWith('https://share.google/')) {
          return http.Response(
            '',
            302,
            headers: const {'location': 'https://maps.app.goo.gl/hop2'},
          );
        }
        if (u == 'https://maps.app.goo.gl/hop2') {
          return http.Response(
            '',
            302,
            headers: const {
              'location':
                  'https://www.google.com/maps?ftid=0x31359b:0x1234&entry=tts'
            },
          );
        }
        if (u.contains('ftid=0x31359b:0x1234')) {
          return http.Response.bytes(
            utf8.encode(htmlWithMeta),
            200,
            headers: const {'content-type': 'text/html; charset=utf-8'},
          );
        }
        return http.Response('Not found', 404);
      });

      final service = MultiSourcePoiService(
        client: mockClient,
        googlePlacesApiKeyProvider: () => null,
      );
      final resolved = await service.tryParseGoogleMapsUrl(
        'Beanbus Coffee Lab\nhttps://share.google/abc123',
      );
      expect(resolved, isNotNull);
      expect(resolved!.name, 'Beanbus Coffee Lab');
      expect(resolved.address, '16 Hải Hưng, Hải Dương');
      expect(resolved.lat, closeTo(20.93725, 0.0001));
      expect(resolved.lng, closeTo(106.30261, 0.0001));
    });

    test('MultiSourcePoiService parses Google Places API (New) response & keeps key device-local',
        () {
      expect(
        kFinaMapPrefGooglePlacesApiKey.startsWith(kFinaMapDevicePrefPrefix),
        isTrue,
      );

      final placesBody = jsonEncode(<String, dynamic>{
        'places': <Map<String, dynamic>>[
          <String, dynamic>{
            'displayName': <String, dynamic>{'text': 'HiHi Kafe'},
            'formattedAddress': 'TP. Hải Dương, Việt Nam',
            'location': <String, dynamic>{
              'latitude': 20.9381,
              'longitude': 106.3152,
            },
          },
        ],
      });
      final hits = MultiSourcePoiService.parseGooglePlacesJson(
        placesBody,
        biasLat: 20.9373,
        biasLng: 106.3146,
      );
      expect(hits.length, 1);
      expect(hits.first.source, 'google_places');
      expect(hits.first.name, 'HiHi Kafe');
      expect(hits.first.address, 'TP. Hải Dương, Việt Nam');
      expect(hits.first.distanceMeters, isNotNull);
      expect(hits.first.distanceMeters!, lessThan(200));
    });

    test('FinaMapSettingsSheet copy has zero internal jargon or competitor references',
        () {
      final src = File(
        'lib/v2_features/finamap/widgets/finamap_settings_sheet.dart',
      ).readAsStringSync();
      expect(src.contains('Bump'), isFalse);
      expect(src.contains('clearEpoch'), isFalse);
      expect(src.contains('cài đặt riêng thiết bị'), isFalse);
      expect(src.contains('Delta Sync'), isFalse);
      expect(src.contains('.sqlite'), isFalse);
      expect(src.contains('POI'), isFalse);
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

    test('v5.38 splitPlaceNameAndAddress cleans comma-stuffed titles and preserves plain names',
        () {
      final pho = MultiSourcePoiService.splitPlaceNameAndAddress(
        'Phở Minh, 181 Phạm Văn Đồng, Khu dân cư, Hải Phòng',
      );
      expect(pho.name, 'Phở Minh');
      expect(pho.address, '181 Phạm Văn Đồng, Khu dân cư, Hải Phòng');

      final beanbus = MultiSourcePoiService.splitPlaceNameAndAddress(
        'Beanbus Coffee Roaster, 27-29 Đ. Thanh Bình, Hải Phòng',
        existingAddress: 'Thanh Bình, Lê Thanh Nghị, Hải Phòng',
      );
      expect(beanbus.name, 'Beanbus Coffee Roaster');
      expect(beanbus.address, '27-29 Đ. Thanh Bình, Hải Phòng');

      final hihi = MultiSourcePoiService.splitPlaceNameAndAddress(
        'HiHi Kafe, 5/133 Trương Mỹ, Lê Thanh Nghị, Hải Phòng',
      );
      expect(hihi.name, 'HiHi Kafe');
      expect(hihi.address, '5/133 Trương Mỹ, Lê Thanh Nghị, Hải Phòng');

      final dot = MultiSourcePoiService.splitPlaceNameAndAddress(
        'Cafe · 12 Nguyễn Trãi',
      );
      expect(dot.name, 'Cafe');
      expect(dot.address, '12 Nguyễn Trãi');

      final plain = MultiSourcePoiService.splitPlaceNameAndAddress('Nhà Trà');
      expect(plain.name, 'Nhà Trà');
      expect(plain.address, isEmpty);
    });

    test('v5.38 formatVietnameseAddress prefixes bare ward with Phường and strips noise',
        () {
      final wardFormatted = MultiSourcePoiService.formatVietnameseAddress(
        houseNumber: '5/133',
        street: 'Trương Mỹ',
        ward: 'Lê Thanh Nghị',
        province: 'Hải Phòng',
        rawLine: '5/133 Trương Mỹ, Lê Thanh Nghị, 170000, Việt Nam',
      );
      expect(wardFormatted, '5/133 Trương Mỹ, Phường Lê Thanh Nghị, Hải Phòng');

      final xaPreserved = MultiSourcePoiService.formatVietnameseAddress(
        street: 'QL5',
        ward: 'Ái Quốc',
        province: 'Hải Dương',
        rawLine: 'QL5, Xã Ái Quốc, Hải Dương, Việt Nam',
      );
      expect(xaPreserved, 'QL5, Xã Ái Quốc, Hải Dương');

      final ttPreserved = MultiSourcePoiService.formatVietnameseAddress(
        street: 'Trần Phú',
        ward: 'Nam Sách',
        province: 'Hải Dương',
        rawLine: 'Trần Phú, Thị trấn Nam Sách, Hải Dương',
      );
      expect(ttPreserved, 'Trần Phú, Thị trấn Nam Sách, Hải Dương');

      final noDupHouse = MultiSourcePoiService.formatVietnameseAddress(
        houseNumber: '181',
        street: '181 Phạm Văn Đồng',
        ward: 'V89F+4X',
        province: 'Hải Phòng',
        rawLine: 'V89F+4X, 181 Phạm Văn Đồng, Hải Phòng, Vietnam',
      );
      expect(noDupHouse, '181 Phạm Văn Đồng, Hải Phòng');
    });

    test('v5.38 looksLikeMapsLinkOrCoords accepts g.co and goo.gl shortlinks',
        () {
      expect(
        MultiSourcePoiService.looksLikeMapsLinkOrCoords('https://g.co/kgs/abc123'),
        isTrue,
      );
      expect(
        MultiSourcePoiService.looksLikeMapsLinkOrCoords('https://goo.gl/maps/xyz'),
        isTrue,
      );
    });

    test('v5.38 repairLegacyDanglingLinksAndNames drops lk:-1 while preserving Nhà Trà and splits legacy names',
        () async {
      final db = FinanceDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = FinaMapStorageRepository(
        db,
        deviceIdProvider: () async => 'test-device',
      );

      final nhaTra = await repo.savePlace(
        FinaMapPlace(
          placeId: 'p-nhatra',
          name: 'Nhà Trà',
          address: '',
          createdAt: DateTime.utc(2026, 12, 30),
          updatedAt: DateTime.utc(2026, 12, 30),
          hadLinkedTransactions: true,
        ),
      );
      await repo.linkTransactionToPlace(
        transactionPk: '-1',
        placeId: nhaTra.placeId,
        source: 'manual',
      );

      final legacy = await repo.savePlace(
        FinaMapPlace(
          placeId: 'p-hihi',
          name: 'HiHi Kafe, 5/133 Trương Mỹ, Lê Thanh Nghị, Hải Phòng',
          address: 'Lê Thanh Nghị, Hải Phòng',
          lat: 20.9381,
          lng: 106.3152,
          createdAt: DateTime.utc(2026, 12, 27),
          updatedAt: DateTime.utc(2026, 12, 27),
        ),
      );
      await repo.linkTransactionToPlace(
        transactionPk: 'real-tx-uuid',
        placeId: legacy.placeId,
        source: 'manual',
      );

      final repaired = await repo.repairLegacyDanglingLinksAndNames();
      expect(repaired, 2);

      // Broken lk:-1 removed, Nhà Trà preserved!
      expect(await repo.getLinkForTransaction('-1'), isNull);
      final nhaTraAfter = await repo.getPlace('p-nhatra');
      expect(nhaTraAfter, isNotNull);
      expect(nhaTraAfter!.name, 'Nhà Trà');

      // Legacy name split cleanly while preserving coordinates & valid link.
      final hihiAfter = await repo.getPlace('p-hihi');
      expect(hihiAfter, isNotNull);
      expect(hihiAfter!.name, 'HiHi Kafe');
      expect(hihiAfter.address, '5/133 Trương Mỹ, Lê Thanh Nghị, Hải Phòng');
      expect(hihiAfter.lat, closeTo(20.9381, 0.0001));
      expect(hihiAfter.lng, closeTo(106.3152, 0.0001));
      expect((await repo.getLinkForTransaction('real-tx-uuid'))?.placeId, 'p-hihi');
    });

    test('v5.38.1 extractGoogleFeatureId & parseGooglePreviewPlaceJson resolve exact Hải Phòng pin',
        () {
      expect(
        MultiSourcePoiService.extractGoogleFeatureId(
          'https://www.google.com/maps?ftid=0x31359b7a73d46b89:0xdaca613355f5a7a7&entry=tts',
        ),
        '0x31359b7a73d46b89:0xdaca613355f5a7a7',
      );
      expect(
        MultiSourcePoiService.extractGoogleFeatureId(
          'https://www.google.com/maps/place/data=!4m2!3m1!1s0x3135ab953357c995:0x1babf6bb4f9a20e',
        ),
        '0x3135ab953357c995:0x1babf6bb4f9a20e',
      );
      expect(
        MultiSourcePoiService.extractGoogleFeatureId(
          'https://maps.google.com/?cid=124622409024774670',
        ),
        '0x0:0x1babf6bb4f9a20e',
      );

      final previewBody = ")]}'\n" +
          jsonEncode(<dynamic>[
            null,
            [],
            null,
            null,
            [],
            null,
            <dynamic>[
              null,
              null,
              <String>[
                '30 Nguyễn Thị Duệ',
                'Lê Thanh Nghị',
                'Hải Phòng 03000',
                'Việt Nam',
              ],
              null,
              null,
              null,
              null,
              null,
              null,
              <dynamic>[null, null, 20.9378591, 106.3129865],
              '0x31359b7a73d46b89:0xdaca613355f5a7a7',
              'Bún Cá Cay Nam Béo',
              for (int i = 12; i < 39; i++) null,
              '30 Nguyễn Thị Duệ, Lê Thanh Nghị, Hải Phòng 03000, Việt Nam',
            ],
          ]);

      final parsed = MultiSourcePoiService.parseGooglePreviewPlaceJson(
        previewBody,
      );
      expect(parsed, isNotNull);
      expect(parsed!.name, 'Bún Cá Cay Nam Béo');
      expect(
        parsed.address,
        '30 Nguyễn Thị Duệ, Phường Lê Thanh Nghị, Hải Phòng',
      );
      expect(parsed.lat, closeTo(20.9378591, 0.00001));
      expect(parsed.lng, closeTo(106.3129865, 0.00001));
      expect(parsed.source, 'gmaps');
    });

    test('v5.38.1 tryParseGoogleMapsUrl resolves ftid via preview/place and rejects IP-center / blind ArcGIS',
        () async {
      final previewPayload = ")]}'\n" +
          jsonEncode(<dynamic>[
            null,
            [],
            null,
            null,
            [],
            null,
            <dynamic>[
              null,
              null,
              <String>[
                '30 Nguyễn Thị Duệ',
                'Lê Thanh Nghị',
                'Hải Phòng 03000',
                'Việt Nam',
              ],
              null,
              null,
              null,
              null,
              null,
              null,
              <dynamic>[null, null, 20.9378591, 106.3129865],
              '0x31359b7a73d46b89:0xdaca613355f5a7a7',
              'Bún Cá Cay Nam Béo',
            ],
          ]);

      final okClient = MockClient((req) async {
        final u = req.url.toString();
        if (u == 'https://maps.app.goo.gl/nambeo') {
          return http.Response(
            '',
            302,
            headers: const {
              'location':
                  'https://www.google.com/maps?ftid=0x31359b7a73d46b89:0xdaca613355f5a7a7&entry=tts'
            },
          );
        }
        if (u.contains('ftid=0x31359b7a73d46b89')) {
          return http.Response('<html></html>', 200);
        }
        if (u.contains('/maps/preview/place')) {
          return http.Response.bytes(
            utf8.encode(previewPayload),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('Unexpected: $u', 404);
      });

      final serviceOk = MultiSourcePoiService(
        client: okClient,
        googlePlacesApiKeyProvider: () => null,
      );
      final resolved = await serviceOk.tryParseGoogleMapsUrl(
        'Bún Cá Cay Nam Béo\nhttps://maps.app.goo.gl/nambeo',
      );
      expect(resolved, isNotNull);
      expect(resolved!.name, 'Bún Cá Cay Nam Béo');
      expect(
        resolved.address,
        '30 Nguyễn Thị Duệ, Phường Lê Thanh Nghị, Hải Phòng',
      );
      expect(resolved.lat, closeTo(20.9378591, 0.00001));
      expect(resolved.lng, closeTo(106.3129865, 0.00001));

      // Negative test: generic Google Maps shell with IP staticmap?center=
      // and failed preview/place MUST return null (never IP center or Lai Châu!).
      var calledArcGis = false;
      final badClient = MockClient((req) async {
        final u = req.url.toString();
        if (u.contains('arcgis.com')) {
          calledArcGis = true;
          return http.Response(
            jsonEncode({
              'candidates': [
                {
                  'address': 'Nậm Béo, Lai Châu',
                  'location': {'x': 103.5, 'y': 22.4},
                  'attributes': {'PlaceName': 'Nậm Béo, Lai Châu'},
                }
              ]
            }),
            200,
          );
        }
        if (u.contains('/maps/preview/place')) {
          return http.Response('Not found', 404);
        }
        return http.Response(
          '''
<html><head>
<meta property="og:title" content="Google Maps">
<meta property="og:image" content="https://maps.google.com/maps/api/staticmap?center=21.1222%2C105.9440&amp;zoom=12">
</head></html>
''',
          200,
        );
      });

      final serviceBad = MultiSourcePoiService(
        client: badClient,
        googlePlacesApiKeyProvider: () => null,
      );
      final badResult = await serviceBad.tryParseGoogleMapsUrl(
        'Bún Cá Cay Nam Béo\nhttps://maps.app.goo.gl/broken',
      );
      expect(badResult, isNull);
      expect(calledArcGis, isFalse);
    });
  });
}
