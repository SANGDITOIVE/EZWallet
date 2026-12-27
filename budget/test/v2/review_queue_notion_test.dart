import 'package:budget/database/tables.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/v2_core/theme/v2_theme.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_controller.dart';
import 'package:budget/v2_features/inbox_swipe/inbox_swipe_page.dart';
import 'package:budget/v2_features/inbox_swipe/tinder_card_swiper.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _InMemoryAssetLoader extends AssetLoader {
  const _InMemoryAssetLoader();

  @override
  Future<Map<String, dynamic>?> load(String path, Locale locale) async {
    return const {
      'v2.inbox.approve': 'Duyệt',
      'v2.inbox.dismiss': 'Bỏ qua',
      'v2.inbox.quick_edit': 'Sửa nhanh',
      'v2.inbox.stamp_approve': 'DUYỆT',
      'v2.inbox.stamp_dismiss': 'BỎ QUA',
      'v2.inbox.stamp_edit': 'SỬA',
      'v2.inbox.source_bank': 'Ngân hàng',
      'v2.inbox.amount_required': 'Cần nhập số tiền',
      'v2.cat.coffee': 'Cà phê',
      'v2.cat.other': 'Khác',
      'v2.common.main_wallet': 'Ví chính',
    };
  }
}

class _FakeInboxController extends StateNotifier<InboxSwipeState>
    implements InboxSwipeController {
  _FakeInboxController(super.initial);

  @override
  void setViewMode(InboxViewMode mode) {
    state = state.copyWith(viewMode: mode);
  }

  @override
  Future<void> refresh({bool skipVoiceSync = false}) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

InboxCardItem _sampleItem({
  required String id,
  required String merchant,
  required int amountMinor,
  String direction = 'expense',
  String snippet = 'GD -65,000 VND tai Highlands Coffee',
}) {
  final now = DateTime(2026, 12, 18, 10, 30);
  return InboxCardItem(
    primary: PendingTransactionEntry(
      id: id,
      source: 'notification',
      merchantOrTitle: merchant,
      amountMinor: amountMinor,
      direction: direction,
      suggestedWalletId: 'Vietcombank',
      suggestedCategoryId: 'coffee',
      confidence: 0.95,
      dedupeHash: 'hash_$id',
      status: 'pending',
      occurredAt: now,
      createdAt: now,
      sanitizedSnippet: snippet,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
  });

  Widget wrapWithLocalization(Widget child, {List<Override> overrides = const []}) {
    return ProviderScope(
      overrides: overrides,
      child: EasyLocalization(
        supportedLocales: const [Locale('vi'), Locale('en')],
        path: 'assets/translations/generated',
        assetLoader: const _InMemoryAssetLoader(),
        fallbackLocale: const Locale('vi'),
        startLocale: const Locale('vi'),
        child: Builder(
          builder: (context) => MaterialApp(
            locale: context.locale,
            supportedLocales: context.supportedLocales,
            localizationsDelegates: context.localizationDelegates,
            theme: V2Theme.light(),
            home: Scaffold(
              backgroundColor: ProTokens.light.bgBase,
              body: child,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('Empty review page has Notion layout, no v2 raw keys, and no receipt scanner',
      (tester) async {
    await tester.pumpWidget(
      wrapWithLocalization(
        const InboxSwipePage(),
        overrides: [
          inboxSwipeControllerProvider.overrideWith(
            (ref) => _FakeInboxController(
              const InboxSwipeState(items: [], isLoading: false),
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Duyệt giao dịch'), findsOneWidget);
    expect(find.text('0 chờ duyệt'), findsOneWidget);
    expect(find.text('Không có giao dịch chờ duyệt'), findsOneWidget);
    expect(find.text('Tất cả đã gọn gàng'), findsOneWidget);
    expect(find.text('Kiểm tra & Lưu'), findsOneWidget);

    // Ensure no raw v2.* strings, no receipt scanner, and no 1-swipe copy remain
    expect(find.textContaining('v2.'), findsNothing);
    expect(find.textContaining('Quét hóa đơn'), findsNothing);
    expect(find.textContaining('1-swipe'), findsNothing);
    expect(find.textContaining('Vuốt 1 chạm'), findsNothing);
    expect(find.byIcon(Icons.document_scanner_outlined), findsNothing);
  });

  testWidgets('Redesigned TinderCardSwiper renders 2 rectangular icon-only buttons (red X, green check)',
      (tester) async {
    InboxCardItem? approved;
    InboxCardItem? dismissed;

    final items = [
      _sampleItem(id: '1', merchant: 'Highlands Coffee', amountMinor: 65000),
      _sampleItem(
        id: '2',
        merchant: 'GrabCar',
        amountMinor: 120000,
        snippet: 'Thanh toan chuyen di GrabCar',
      ),
    ];

    await tester.pumpWidget(
      wrapWithLocalization(
        Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: TinderCardSwiper(
              items: items,
              onSwipeRight: (i) => approved = i,
              onSwipeLeft: (i) => dismissed = i,
              onSwipeUpOrTap: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Highlands Coffee'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('CHI TIÊU'), findsNWidgets(2));
    expect(find.text('Vietcombank'), findsAtLeastNWidgets(1));

    // Buttons must be icon-only (no text labels on the 2 rectangular action buttons)
    expect(find.text('Duyệt'), findsNothing);
    expect(find.text('Bỏ qua'), findsNothing);

    // Tap green check button
    final approveBtn = find.byIcon(Icons.check_rounded);
    expect(approveBtn, findsOneWidget);
    await tester.tap(approveBtn);
    await tester.pump();
    expect(approved?.primary.id, '1');

    // Tap red X button
    final dismissBtn = find.byIcon(Icons.close_rounded);
    expect(dismissBtn, findsOneWidget);
    await tester.tap(dismissBtn);
    await tester.pump();
    expect(dismissed?.primary.id, '1');
  });
}
