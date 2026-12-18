import 'package:budget/v2_core/responsive/v2_breakpoints.dart';
import 'package:budget/v2_core/theme/v2_theme.dart';
import 'package:budget/v2_features/home/v2_shell_screen.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_localization_helper.dart';

class _FakeInboxSwipeController extends StateNotifier<InboxSwipeState>
    implements InboxSwipeController {
  _FakeInboxSwipeController() : super(const InboxSwipeState(isLoading: false));

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  setUpAll(() async {
    await loadViTranslationsForTest();
  });

  group('Phase 1 — UI/UX Theme, Vietnamese Typography & Responsive Layout', () {
    List<V2OverviewTransaction> buildSampleTransactions(int count) {
      return List.generate(
        count,
        (i) => V2OverviewTransaction(
          id: 'tx_$i',
          title: 'Nguyễn Văn Dũng — Phở bò & Cà phê sữa đá Đỗ Phủ #$i',
          amountMinor: 45000 + (i * 1000),
          isIncome: i % 10 == 0,
          category: 'Ăn uống • ễ ộ ử ỹ',
        ),
      );
    }

    Widget wrapShell({
      required Size size,
      required ThemeMode mode,
      double textScale = 1.0,
      List<V2OverviewTransaction> txs = const [],
    }) {
      return ProviderScope(
        overrides: [
          inboxSwipeControllerProvider
              .overrideWith((ref) => _FakeInboxSwipeController()),
        ],
        child: MediaQuery(
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(textScale),
          ),
          child: MaterialApp(
            theme: V2Theme.light(),
            darkTheme: V2Theme.amoledDark(),
            themeMode: mode,
            home: V2ShellScreen(sampleTransactions: txs),
          ),
        ),
      );
    }

    testWidgets(
        'Vietnamese diacritics (ễ, ộ, ử, ỹ) render without overflow at 1.0x and 1.2x',
        (tester) async {
      final txs = buildSampleTransactions(5);
      for (final scale in [1.0, 1.2]) {
        for (final mode in [ThemeMode.light, ThemeMode.dark]) {
          await tester.binding.setSurfaceSize(const Size(390, 844));
          await tester.pumpWidget(
            wrapShell(
              size: const Size(390, 844),
              mode: mode,
              textScale: scale,
              txs: txs,
            ),
          );
          await tester.pumpAndSettle();

          expect(find.textContaining('Tổng quan'), findsWidgets);
          expect(find.textContaining('Duyệt'), findsOneWidget);
          expect(find.textContaining('Đỗ Phủ'), findsWidgets);
          expect(tester.takeException(), isNull);
        }
      }
      await tester.binding.setSurfaceSize(null);
    });

    testWidgets(
        'Phone uses Bottom Bar; Tablet & Desktop use NavigationRail + Master-Detail',
        (tester) async {
      final txs = buildSampleTransactions(10);

      // Phone portrait
      await tester.binding.setSurfaceSize(const Size(390, 844));
      await tester.pumpWidget(
        wrapShell(size: const Size(390, 844), mode: ThemeMode.light, txs: txs),
      );
      await tester.pumpAndSettle();
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Tablet landscape
      await tester.binding.setSurfaceSize(const Size(1024, 768));
      await tester.pumpWidget(
        wrapShell(size: const Size(1024, 768), mode: ThemeMode.dark, txs: txs),
      );
      await tester.pumpAndSettle();
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(V2MasterDetailLayout), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Desktop window
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      await tester.pumpWidget(
        wrapShell(size: const Size(1440, 900), mode: ThemeMode.light, txs: txs),
      );
      await tester.pumpAndSettle();
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.binding.setSurfaceSize(null);
    });

    testWidgets(
        'Scrolls 500 transactions smoothly without overflow or frame errors',
        (tester) async {
      final txs = buildSampleTransactions(500);
      await tester.binding.setSurfaceSize(const Size(412, 915));
      await tester.pumpWidget(
        wrapShell(size: const Size(412, 915), mode: ThemeMode.dark, txs: txs),
      );
      await tester.pumpAndSettle();

      await tester.fling(
          find.byType(ListView).first, const Offset(0, -1800), 3000);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.binding.setSurfaceSize(null);
    });
  });
}
