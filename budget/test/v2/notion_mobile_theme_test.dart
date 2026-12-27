import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/colors.dart';
import 'package:budget/struct/navBarIconsData.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/v2_core/theme/v2_theme.dart';
import 'package:budget/v2_core/widgets/liquid_glass.dart';
import 'package:budget/widgets/bottomNavBar.dart';
import 'package:budget/widgets/button.dart';
import 'package:budget/widgets/viewAllTransactionsButton.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    appStateSettings = {
      'outlinedIcons': false,
      'customNavBarShortcut0': 'home',
      'customNavBarShortcut1': 'transactions',
      'customNavBarShortcut2': 'loans',
      'customNavBarShortcut3': 'allSpending',
      'iOSEmulate': false,
      'increaseTextContrast': false,
      'materialYou': false,
      'accentSystemColor': false,
      'accentColor': '0xFF0075DE',
      'batterySaver': false,
      'disableShadows': false,
      'appAnimations': 0,
      'font': 'Inter',
    };
    navBarIconsData = getNavBarIconsData();
  });

  test('Notion light theme enforces transparent Scaffold for root AppBackground, Paper Warmth canvas, Pure White cards, 1px hairline border, and Notion Blue CTA', () {
    final theme = getLightTheme();
    expect(theme.scaffoldBackgroundColor, Colors.transparent);
    expect(theme.colorScheme.background, ProTokens.light.bgBase);
    expect(theme.colorScheme.surface, ProTokens.light.surface.withOpacity(0.92));
    expect(theme.colorScheme.primary, Color(0xFF0075DE));
    expect(
      theme.colorScheme.secondaryContainer,
      Color.alphaBlend(
        Color(0xFF0075DE).withOpacity(0.14),
        ProTokens.light.surface.withOpacity(0.92),
      ),
    );
    expect(theme.cardTheme.color, ProTokens.light.surface.withOpacity(0.92));
    expect(theme.cardTheme.elevation, 0);

    final shape = theme.cardTheme.shape as RoundedRectangleBorder;
    expect(shape.borderRadius, BorderRadius.circular(NotionMetrics.radiusCard));
    expect(shape.side.color, const Color(0x0F000000));
    expect(shape.side.width, 1.0);

    final appColors = theme.extension<AppColors>()!;
    expect(appColors.colors['lightDarkAccent'], const Color(0xFFEFEDEA));
    expect(
      appColors.colors['lightDarkAccentHeavyLight'],
      ProTokens.light.surface.withOpacity(0.92),
    );
    expect(appColors.colors['dividerColor'], ProTokens.light.borderSubtle);
  });

  test('V2Theme.light aligns with Notion mobile tokens', () {
    final theme = V2Theme.light();
    final v2 = theme.extension<V2Colors>()!;
    expect(v2.surfaceBase, ProTokens.light.bgBase);
    expect(v2.surfaceElevated, ProTokens.light.surface);
    expect(v2.accent, Color(0xFF0075DE));
    expect(v2.borderSubtle, ProTokens.light.borderSubtle);
    expect(v2.textPrimary, ProTokens.light.textPrimary);
    expect(v2.textSecondary, ProTokens.light.textSecondary);
  });

  testWidgets('V2GlassContainer renders flat Notion card with 12px radius, 1px border, zero shadow in light mode', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: getLightTheme(),
        home: const Scaffold(
          body: V2GlassContainer(
            child: Text('Notion Card'),
          ),
        ),
      ),
    );

    final container = tester.widget<Container>(
      find.descendant(
        of: find.byType(V2GlassContainer),
        matching: find.byType(Container),
      ).first,
    );
    final decoration = container.decoration as BoxDecoration;
    expect(decoration.color, ProTokens.light.surface.withOpacity(0.92));
    expect(decoration.borderRadius, BorderRadius.circular(12));
    expect(decoration.boxShadow, isEmpty);
  });

  testWidgets('Primary Button and Ghost LowKeyButton meet 44px min tap target', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: getLightTheme(),
        home: Scaffold(
          body: Column(
            children: [
              Button(label: 'Primary Action', onTap: () {}),
              LowKeyButton(text: 'Ghost Action', onTap: () {}),
            ],
          ),
        ),
      ),
    );

    final primarySize = tester.getSize(find.byType(Button));
    final ghostSize = tester.getSize(find.byType(LowKeyButton));
    expect(primarySize.height, greaterThanOrEqualTo(44.0));
    expect(ghostSize.height, greaterThanOrEqualTo(44.0));
  });

  testWidgets('BottomNavBar preserves Liquid Glass bar and styles center + button with Notion Blue #0075de', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: getLightTheme(),
        home: Scaffold(
          body: const SizedBox.expand(),
          bottomNavigationBar: BottomNavBar(
            currentNavigationStackedIndex: 0,
            onChanged: (_) {},
            onQuickAddPressed: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final plusIcon = find.byIcon(Icons.add_rounded);
    expect(plusIcon, findsOneWidget);
    expect(tester.widget<Icon>(plusIcon).color, Color(0xFF0075DE));

    final glassCircle = tester.widget<LiquidGlassCircle>(
      find.ancestor(of: plusIcon, matching: find.byType(LiquidGlassCircle)),
    );
    expect(glassCircle.tintColor, Color(0xFF0075DE));
  });

  testWidgets('Button inside bottom-aligned Stack Row stays compact instead of filling screen height', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: getLightTheme(),
        home: Scaffold(
          body: Stack(
            children: [
              const Center(child: Text('Edit Form Body')),
              Align(
                alignment: AlignmentDirectional.bottomCenter,
                child: Container(
                  color: Colors.white,
                  child: SafeArea(
                    top: false,
                    child: Center(
                      heightFactor: 1,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 680),
                        child: Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                              16, 12, 16, 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Button(
                                  borderRadius: 16,
                                  hasBottomExtraSafeArea: false,
                                  label: 'Save changes',
                                  onTap: () {},
                                ),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsetsDirectional.only(start: 10),
                                child: Button(
                                  borderRadius: 16,
                                  hasBottomExtraSafeArea: false,
                                  label: 'Pay',
                                  onTap: () {},
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final saveBtnFinder = find.widgetWithText(Button, 'Save changes');
    final payBtnFinder = find.widgetWithText(Button, 'Pay');
    expect(saveBtnFinder, findsOneWidget);
    expect(payBtnFinder, findsOneWidget);

    final saveRect = tester.getRect(saveBtnFinder);
    final payRect = tester.getRect(payBtnFinder);
    expect(saveRect.height, greaterThanOrEqualTo(44.0));
    expect(saveRect.height, lessThan(100.0));
    expect(payRect.height, greaterThanOrEqualTo(44.0));
    expect(payRect.height, lessThan(100.0));
    expect(saveRect.top, greaterThan(700.0));
  });
}
