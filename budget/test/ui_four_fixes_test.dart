import 'package:budget/v2_core/theme/app_theme_tokens.dart';
import 'package:budget/v2_core/widgets/app_frosted_header.dart';
import 'package:budget/widgets/framework/pageFramework.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'PageFrameworkSliverAppBar keeps AppFrostedHeaderSurface outside FlexibleSpaceBar',
    (tester) async {
      final tokens = AppThemeTokens.solid(
        brightness: Brightness.dark,
        accentColor: Colors.amber,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark().copyWith(extensions: [tokens]),
          home: Scaffold(
            body: CustomScrollView(
              slivers: [
                const PageFrameworkSliverAppBar(
                  title: 'Transactions',
                  backButton: false,
                  isScrolled: true,
                  showHeaderBottomBorder: false,
                ),
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (_, i) => SizedBox(height: 60, child: Text('Item $i')),
                    childCount: 40,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll down so SliverAppBar fully collapses.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
      await tester.pumpAndSettle();

      final frostedFinder = find.byType(AppFrostedHeaderSurface);
      expect(frostedFinder, findsOneWidget);

      // Verify AppFrostedHeaderSurface is NOT a descendant of FlexibleSpaceBar
      // (otherwise Flutter fades it to opacity 0 when collapsed).
      expect(
        find.descendant(
          of: find.byType(FlexibleSpaceBar),
          matching: frostedFinder,
        ),
        findsNothing,
      );

      final surface = tester.widget<AppFrostedHeaderSurface>(frostedFinder);
      expect(surface.showBottomBorder, isFalse);

      // Verify the frosted header is actually rendered with non-zero height
      // covering the collapsed SliverAppBar area.
      final size = tester.getSize(frostedFinder);
      expect(size.height, greaterThanOrEqualTo(56));
    },
  );
}
