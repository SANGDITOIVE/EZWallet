import 'dart:convert';
import 'dart:ffi' hide Size;
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:budget/v2_features/plugins/ginger_cat/ginger_cat_stage_overlay.dart';
import 'package:budget/v2_features/plugins/ginger_cat/ginger_cat_state_machine.dart';
import 'package:budget/v2_features/plugins/services/asset_pack_controllers.dart';
import 'package:budget/v2_features/plugins/services/plugin_manager.dart';
import 'package:budget/v2_features/plugins/services/plugin_package_validator.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    if (Platform.isWindows) {
      final winSqlite = File(r'C:\Windows\System32\winsqlite3.dll');
      if (winSqlite.existsSync()) {
        open.overrideFor(
          OperatingSystem.windows,
          () => DynamicLibrary.open(winSqlite.path),
        );
      }
    }
  });

  late Directory tempRoot;
  late FinanceDatabase db;
  late PluginManager manager;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    sharedPreferences = await SharedPreferences.getInstance();
    tempRoot = Directory.systemTemp.createTempSync('ezwallet_ginger_p3_');
    db = FinanceDatabase(NativeDatabase.memory());
    manager = PluginManager(db, rootDirProvider: () async => tempRoot);
    AssetPackRuntime.activeDecorations.value = const {};
  });

  tearDown(() async {
    AssetPackRuntime.activeDecorations.value = const {};
    await db.close();
    if (tempRoot.existsSync()) {
      tempRoot.deleteSync(recursive: true);
    }
  });

  test('signed decor-ginger-cat-1.1.0.ezplugin contains all 6 444x256 RGBA poses',
      () async {
    final pkgFile = File('../plugins/packages/decor-ginger-cat-1.1.0.ezplugin');
    expect(pkgFile.existsSync(), isTrue);
    final bytes = pkgFile.readAsBytesSync();
    expect(bytes.length, lessThan(2 * 1024 * 1024));

    final validated = PluginPackageValidator.validateZipBytes(bytes);
    expect(validated.manifest.id, kPluginIdGingerCat);
    expect(validated.manifest.version, '1.1.0');
    expect(validated.manifest.pack['assetDir'], 'poses');

    final packJson = jsonDecode(utf8.decode(validated.files['pack.json']!))
        as Map<String, dynamic>;
    expect(packJson['mode'], 'sprites');
    final poses = Map<String, dynamic>.from(packJson['poses'] as Map);

    for (final pose in GingerCatPose.values) {
      final relPath = poses[pose.stem] as String?;
      expect(relPath, 'poses/${pose.fileName}');
      final pngBytes = validated.files[relPath];
      expect(pngBytes, isNotNull, reason: 'Missing $relPath in archive');
      final codec = await ui.instantiateImageCodec(pngBytes!);
      final frame = await codec.getNextFrame();
      expect(frame.image.width, 444);
      expect(frame.image.height, 256);
      frame.image.dispose();
      codec.dispose();
    }
  });

  test('install & live reload switches all 6 sprites on without app restart',
      () async {
    final pkgBytes =
        File('../plugins/packages/decor-ginger-cat-1.1.0.ezplugin')
            .readAsBytesSync();
    final installed = await manager.installFromBytes(
      pkgBytes,
      isOfficialSigned: true,
    );
    await manager.markLaunchVerified(installed.pluginId);
    await AssetPackRuntime.toggleDecorationPack(
      installed,
      enable: true,
      manager: manager,
    );
    await AssetPackRuntime.reloadInstalledPackIfActive(
      installed,
      manager: manager,
    );

    expect(AssetPackRuntime.isGingerCatActive, isTrue);
    for (final pose in GingerCatPose.values) {
      final resolved = AssetPackRuntime.resolveGingerCatImage(pose.fileName);
      expect(resolved, isNotNull, reason: 'Pose ${pose.fileName} not resolved');
      expect(resolved!.existsSync(), isTrue);
    }
  });

  testWidgets('GingerCatStageOverlay renders real v1.1.0 PNG sprites smoothly',
      (tester) async {
    await tester.runAsync(() async {
      final pkgBytes =
          File('../plugins/packages/decor-ginger-cat-1.1.0.ezplugin')
              .readAsBytesSync();
      final installed = await manager.installFromBytes(
        pkgBytes,
        isOfficialSigned: true,
      );
      await manager.markLaunchVerified(installed.pluginId);
      await AssetPackRuntime.toggleDecorationPack(
        installed,
        enable: true,
        manager: manager,
      );
    });

    final c1 = AnimationController(vsync: const TestVSync(), value: 1.0);
    final c2 = AnimationController(vsync: const TestVSync(), value: 1.0);
    addTearDown(c1.dispose);
    addTearDown(c2.dispose);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(412, 915)),
        child: MaterialApp(
          theme: ThemeData(
            extensions: [
              AppThemeTokens.solid(
                brightness: Brightness.light,
                accentColor: const Color(0xFFD97706),
              ),
            ],
          ),
          home: Scaffold(
            body: GingerCatStageOverlay(
              animationControllerHeader: c1,
              animationControllerHeader2: c2,
              showUsername: true,
              showGreeting: true,
              username: 'An',
              randomSeed: 7,
              showDebugControlsOverride: true,
              child: const SizedBox(height: 60),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(Image), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Confirm state machine with real sprites completes cleanly across 10 loops.
    final sm = GingerCatStateMachine(
      metrics: const GingerCatStageMetrics(
        availableWidth: 412,
        stageHeight: 96,
        textWidth: 100,
        textHeight: 56,
        textOriginX: 9,
        baselineY: 96,
        catHeight: 94,
        catBodyWidth: 98.7,
        catRenderWidth: 163,
        hasFestiveHat: false,
        isTablet: false,
      ),
      random: math.Random(99),
    );
    for (int i = 0; i < 10; i++) {
      final startLoops = sm.completedLoops;
      for (int s = 0; s < 5000 && sm.completedLoops == startLoops; s++) {
        sm.step(0.03);
      }
      for (int s = 0; s < 2000 && sm.currentPhase == GingerCatPhase.rest; s++) {
        sm.step(0.03);
      }
    }
    expect(sm.completedLoops, 10);
  });
}
