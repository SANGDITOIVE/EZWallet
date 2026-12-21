import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/layout/nav_tokens.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/widgets/adaptive_nav/action_orb.dart';
import 'package:budget/widgets/adaptive_nav/floating_nav_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _buildMockupFrame({
  required ThemeData theme,
  required String title,
  required String selectedId,
  required ValueChanged<String> onSelect,
  required VoidCallback onAdd,
}) {
  final ProTokens? pro = theme.extension<ProTokens>();
  final Color bg = pro?.bgBase ?? theme.colorScheme.background;
  final Color card = pro?.surface ?? theme.colorScheme.surface;
  final Color border = pro?.borderSubtle ?? theme.colorScheme.outlineVariant;
  final Color fg = pro?.textPrimary ?? theme.colorScheme.onSurface;
  final Color fgMuted =
      pro?.textSecondary ?? theme.colorScheme.onSurfaceVariant;

  const items = <TabletNavItem>[
    TabletNavItem(
      id: 'home',
      label: 'Home',
      tooltip: 'Home',
      fallbackIcon: Icons.home_rounded,
    ),
    TabletNavItem(
      id: 'transactions',
      label: 'Transactions',
      tooltip: 'Transactions',
      fallbackIcon: Icons.payments_rounded,
    ),
    TabletNavItem(
      id: 'allSpending',
      label: 'Summary',
      tooltip: 'All Spending Summary',
      fallbackIcon: Icons.receipt_long_rounded,
    ),
    TabletNavItem(
      id: 'more',
      label: 'More',
      tooltip: 'More',
      fallbackIcon: Icons.more_horiz_rounded,
    ),
  ];

  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    home: ProExperienceScope(
      haptics: HapticService(),
      motion: const MotionSettings(enabled: false),
      child: Scaffold(
        backgroundColor: bg,
        body: Stack(
          children: <Widget>[
            // Simulated tablet content respecting the 112dp left gutter
            Padding(
              padding: const EdgeInsets.fromLTRB(
                NavTokens.tabletContentLeftGutter,
                28,
                24,
                24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Detached "+" orb (56dp) above vertical floating pill (80dp) · 112dp gutter',
                    style: TextStyle(fontSize: 13, color: fgMuted),
                  ),
                  const SizedBox(height: 20),
                  Expanded(
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          flex: 3,
                          child: Container(
                            decoration: BoxDecoration(
                              color: card,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: border),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: Container(
                            decoration: BoxDecoration(
                              color: card,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: border),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Floating vertical pill + detached '+' orb
            Positioned(
              left: NavTokens.navEdgeMargin,
              top: 0,
              bottom: 0,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TabletActionOrb(
                      tooltip: 'Add transaction',
                      onPressed: onAdd,
                    ),
                    const SizedBox(height: NavTokens.actionOrbGapToPill),
                    TabletFloatingNavPill(
                      items: items,
                      selectedId: selectedId,
                      semanticGroupLabel: 'Main navigation',
                      onSelect: onSelect,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  final skins = <String, ThemeData>{
    'classic_light': ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF2563EB),
        brightness: Brightness.light,
      ),
    ),
    'classic_dark': ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF2563EB),
        brightness: Brightness.dark,
      ),
    ),
    'okx_light': ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: ProTokens.okxLight.accent,
        brightness: Brightness.light,
      ),
      extensions: const <ThemeExtension<dynamic>>[ProTokens.okxLight],
    ),
    'okx_dark': ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: ProTokens.okxDark.accent,
        brightness: Brightness.dark,
      ),
      extensions: const <ThemeExtension<dynamic>>[ProTokens.okxDark],
    ),
    'pocket_light': ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: ProTokens.pocketLight.accent,
        brightness: Brightness.light,
      ),
      extensions: const <ThemeExtension<dynamic>>[ProTokens.pocketLight],
    ),
    'pocket_dark': ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: ProTokens.pocketDark.accent,
        brightness: Brightness.dark,
      ),
      extensions: const <ThemeExtension<dynamic>>[ProTokens.pocketDark],
    ),
  };

  group('Stage 2 tablet floating nav components', () {
    testWidgets('dispatches tab selection and detached + orb tap',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      String? lastTab;
      int addTaps = 0;

      await tester.pumpWidget(
        _buildMockupFrame(
          theme: skins['okx_dark']!,
          title: 'Tablet Nav Interaction',
          selectedId: 'home',
          onSelect: (id) => lastTab = id,
          onAdd: () => addTaps++,
        ),
      );

      await tester.tap(find.text('Transactions'));
      await tester.pump();
      expect(lastTab, 'transactions');

      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pump();
      expect(addTaps, 1);

      expect(find.bySemanticsLabel('Main navigation'), findsOneWidget);
      expect(find.byType(TabletActionOrb), findsOneWidget);
      expect(find.byType(TabletFloatingNavPill), findsOneWidget);
    });

    for (final entry in skins.entries) {
      testWidgets('renders cleanly for ${entry.key} without overflow',
          (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          _buildMockupFrame(
            theme: entry.value,
            title: 'Tablet Floating Nav · ${entry.key}',
            selectedId: 'transactions',
            onSelect: (_) {},
            onAdd: () {},
          ),
        );
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.text('Transactions'), findsOneWidget);
        expect(find.text('Summary'), findsOneWidget);
        expect(find.text('More'), findsOneWidget);

        // Enforce 48dp minimum touch targets on orb and pill
        final orbSize = tester.getSize(find.byType(TabletActionOrb));
        expect(orbSize.width, greaterThanOrEqualTo(48));
        expect(orbSize.height, greaterThanOrEqualTo(48));

        final pillSize = tester.getSize(find.byType(TabletFloatingNavPill));
        expect(pillSize.width, NavTokens.verticalPillWidth);
      });
    }
  });
}
