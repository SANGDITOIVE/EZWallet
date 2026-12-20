// Path: test/settings_redesign_widget_test.dart
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/features/settings/components/health_ring.dart';
import 'package:budget/features/settings/components/live_preview_card.dart';
import 'package:budget/features/settings/components/settings_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrapWithTheme({
  required Widget child,
  ProTokens? proTokens,
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
}) {
  final ThemeData base = ThemeData(
    brightness: brightness,
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: const Color(0xFF0075DE),
      brightness: brightness,
    ),
    extensions: <ThemeExtension<dynamic>>[
      if (proTokens != null) proTokens,
    ],
  );

  return ProExperienceScope(
    motion: const MotionSettings(),
    haptics: HapticService.instance,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: base,
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(body: child),
      ),
    ),
  );
}

void main() {
  group('Settings v3 Components across 3 styles (Classic, OKX, Pocket Glass)', () {
    final List<({String name, ProTokens? tokens, Brightness brightness})>
        themes = <({String name, ProTokens? tokens, Brightness brightness})>[
      (name: 'Classic Light', tokens: null, brightness: Brightness.light),
      (name: 'Classic Dark', tokens: null, brightness: Brightness.dark),
      (
        name: 'Pro OKX Dark',
        tokens: ProTokens.okxDark,
        brightness: Brightness.dark
      ),
      (
        name: 'Pro OKX Light',
        tokens: ProTokens.okxLight,
        brightness: Brightness.light
      ),
      (
        name: 'Pro Pocket Glass Light',
        tokens: ProTokens.pocketLight,
        brightness: Brightness.light
      ),
      (
        name: 'Pro Pocket Glass Dark',
        tokens: ProTokens.pocketDark,
        brightness: Brightness.dark
      ),
    ];

    for (final t in themes) {
      testWidgets('renders HealthStripCard + HubTiles + SettingRows cleanly in ${t.name}',
          (WidgetTester tester) async {
        bool switched = false;
        int detent = 1;

        await tester.pumpWidget(
          _wrapWithTheme(
            proTokens: t.tokens,
            brightness: t.brightness,
            child: StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: <Widget>[
                    HealthStripCard(
                      subsystems: const <HealthSubsystem>[
                        HealthSubsystem(
                          id: 'auto',
                          label: 'Auto-capture',
                          statusText: 'Ready (2/2)',
                          status: HealthStatus.healthy,
                          icon: Icons.notifications_active_outlined,
                        ),
                        HealthSubsystem(
                          id: 'sync',
                          label: 'Sync',
                          statusText: 'Connected',
                          status: HealthStatus.healthy,
                          icon: Icons.cloud_sync_outlined,
                        ),
                      ],
                      onOpenSheet: () {},
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: HubTile(
                            icon: Icons.palette_outlined,
                            title: 'Appearance & Feel',
                            liveStatus: t.name,
                            onTap: () {},
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: HubTile(
                            icon: Icons.cloud_sync_outlined,
                            title: 'Data & Sync',
                            liveStatus: 'Connected',
                            onTap: () {},
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SettingGroupCard(
                      title: 'Controls',
                      children: <Widget>[
                        SettingRow.toggle(
                          title: 'Light glass',
                          description: 'Disable backdrop blur',
                          icon: Icons.blur_off_rounded,
                          value: switched,
                          onChanged: (bool v) => setState(() => switched = v),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: DetentSlider(
                            selectedIndex: detent,
                            labels: const <String>[
                              'Off',
                              'Light',
                              'Normal',
                              'Strong',
                            ],
                            onChanged: (int idx) => setState(() => detent = idx),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DangerZone(
                      actionLabel: 'Delete All Data',
                      onAction: () {},
                    ),
                  ],
                );
              },
            ),
          ),
        );

        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Toggle DetentSwitch
        await tester.tap(find.byType(DetentSwitch));
        await tester.pumpAndSettle();
        expect(switched, isTrue);

        // Expand DangerZone
        expect(find.text('Delete All Data'), findsOneWidget);
      });
    }

    testWidgets('HealthStripCard expands with direct action when subsystem has error',
        (WidgetTester tester) async {
      bool fixed = false;
      await tester.pumpWidget(
        _wrapWithTheme(
          proTokens: ProTokens.okxDark,
          brightness: Brightness.dark,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: HealthStripCard(
              subsystems: <HealthSubsystem>[
                HealthSubsystem(
                  id: 'auto',
                  label: 'Auto-capture',
                  statusText: 'Missing notification access',
                  status: HealthStatus.error,
                  icon: Icons.notifications_active_outlined,
                  actionLabel: 'Grant Access',
                  onAction: () => fixed = true,
                ),
                const HealthSubsystem(
                  id: 'sync',
                  label: 'Sync',
                  statusText: 'Connected',
                  status: HealthStatus.healthy,
                  icon: Icons.cloud_sync_outlined,
                ),
              ],
              onOpenSheet: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Grant Access'), findsOneWidget);
      await tester.tap(find.text('Grant Access'));
      await tester.pumpAndSettle();
      expect(fixed, isTrue);
    });

    testWidgets('LivePreviewCard switches OKX <-> Pocket Glass on horizontal swipe',
        (WidgetTester tester) async {
      ProStyle style = ProStyle.okx;
      await tester.pumpWidget(
        _wrapWithTheme(
          proTokens: ProTokens.okxDark,
          brightness: Brightness.dark,
          child: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: LivePreviewCard(
                  isPro: true,
                  proStyle: style,
                  isDark: true,
                  lightGlass: false,
                  onSwipeProStyle: (ProStyle next) =>
                      setState(() => style = next),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.fling(
        find.byType(LivePreviewCard),
        const Offset(-250, 0),
        900,
      );
      await tester.pumpAndSettle();
      expect(style, ProStyle.pocketGlass);
    });

    testWidgets('handles font scale 1.35 without layout overflow',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        _wrapWithTheme(
          proTokens: ProTokens.pocketLight,
          brightness: Brightness.light,
          textScale: 1.35,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              HealthStripCard(
                subsystems: const <HealthSubsystem>[
                  HealthSubsystem(
                    id: 'auto',
                    label: 'Auto-capture',
                    statusText: 'Ready (2/2)',
                    status: HealthStatus.healthy,
                    icon: Icons.notifications_active_outlined,
                  ),
                ],
                onOpenSheet: () {},
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: HubTile(
                      icon: Icons.palette_outlined,
                      title: 'Appearance & Feel',
                      liveStatus: 'Pocket Glass · Light',
                      onTap: () {},
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: HubTile(
                      icon: Icons.notifications_active_outlined,
                      title: 'Auto-capture & Alerts',
                      liveStatus: 'Ready (2/2)',
                      onTap: () {},
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
