import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/pages/onboarding/feature_discovery_hub_page.dart';
import 'package:budget/pages/onboarding/feature_scene_media.dart';
import 'package:budget/pages/onboarding/onboarding_motion_media.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_features/home/voice_onboarding_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrapWithTheme(
  Widget child, {
  required Brightness brightness,
  ProTokens? tokens,
}) {
  final ProTokens pro = tokens ??
      (brightness == Brightness.dark ? ProTokens.dark : ProTokens.light);
  return MaterialApp(
    theme: ThemeData(
      useMaterial3: true,
      brightness: brightness,
      extensions: <ThemeExtension<dynamic>>[pro],
    ),
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    appStateSettings = <String, dynamic>{
      'proMotionEnabled': true,
      'language': 'en',
    };
    FeatureSceneMedia.disableVideoForTesting = true;
    PowerSaveModeDetector.overrideValue = false;
  });

  tearDown(() {
    FeatureSceneMedia.disableVideoForTesting = false;
    PowerSaveModeDetector.overrideValue = null;
  });

  testWidgets('FeatureSceneMedia renders cleanly in Dark Web3 and Light Pocket Glass',
      (tester) async {
    await tester.pumpWidget(
      _wrapWithTheme(
        const Scaffold(
          body: Center(
            child: FeatureSceneMedia(
              scene: OnboardingMediaScene.notifications,
              width: 320,
              height: 184,
              showBottomScrim: true,
            ),
          ),
        ),
        brightness: Brightness.dark,
        tokens: ProTokens.dark,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(FeatureSceneMedia), findsOneWidget);
    expect(find.byType(OnboardingMediaLayer), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      _wrapWithTheme(
        const Scaffold(
          body: Center(
            child: FeatureSceneMedia(
              scene: OnboardingMediaScene.stocks,
              width: 320,
              height: 176,
              showBottomScrim: true,
            ),
          ),
        ),
        brightness: Brightness.light,
        tokens: ProTokens.light,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(FeatureSceneMedia), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('FeatureScenePoster resolves exact dark and light 1080p WebP paths',
      (tester) async {
    await tester.pumpWidget(
      _wrapWithTheme(
        const Scaffold(
          body: FeatureScenePoster(
            scene: OnboardingMediaScene.plugins,
            width: 180,
            height: 220,
            showBottomScrim: true,
          ),
        ),
        brightness: Brightness.dark,
      ),
    );
    await tester.pumpAndSettle();

    final darkImage = tester.widget<Image>(find.byType(Image).first);
    expect(
      (darkImage.image as AssetImage).assetName,
      'assets/onboarding/media/v6_plugin_dark_poster.webp',
    );

    await tester.pumpWidget(
      _wrapWithTheme(
        const Scaffold(
          body: FeatureScenePoster(
            scene: OnboardingMediaScene.plugins,
            width: 180,
            height: 220,
            showBottomScrim: true,
          ),
        ),
        brightness: Brightness.light,
      ),
    );
    await tester.pumpAndSettle();

    final lightImage = tester.widget<Image>(find.byType(Image).first);
    expect(
      (lightImage.image as AssetImage).assetName,
      'assets/onboarding/media/v6_plugin_light_poster.webp',
    );
  });

  testWidgets('FeatureDiscoveryHubPage renders hero + 6 poster cards on phone and opens spotlight sheet',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      _wrapWithTheme(
        const FeatureDiscoveryHubPage(),
        brightness: Brightness.dark,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FeatureScenePoster), findsNWidgets(6));
    expect(find.byType(FeatureSceneMedia), findsOneWidget); // Hero V0 only
    expect(tester.takeException(), isNull);

    await tester.tap(find.byType(FeatureScenePoster).first);
    await tester.pumpAndSettle();

    expect(find.byType(FeatureSceneMedia), findsNWidgets(2)); // Hero + Spotlight sheet
    expect(find.text('Mở cài đặt giọng nói'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('FeatureDiscoveryHubPage renders 3-column grid cleanly on tablet',
      (tester) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      _wrapWithTheme(
        const FeatureDiscoveryHubPage(),
        brightness: Brightness.light,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FeatureScenePoster), findsNWidgets(6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('showVoiceModelOnboardingDialog renders with FeatureSceneMedia without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      _wrapWithTheme(
        Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => showVoiceModelOnboardingDialog(ctx),
                child: const Text('Open Voice Dialog'),
              ),
            ),
          ),
        ),
        brightness: Brightness.dark,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Voice Dialog'));
    await tester.pumpAndSettle();

    expect(find.byType(FeatureSceneMedia), findsOneWidget);
    expect(find.text('Nhập giao dịch bằng giọng nói'), findsOneWidget);
    expect(find.text('Tải ngay'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
