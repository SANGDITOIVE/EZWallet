import 'dart:async';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_core/ai/ai_notification_reviewer.dart';
import 'package:budget/v2_data/parsers/native_queue_bridge.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _DelayedFakeReviewer extends AiNotificationReviewer {
  final Completer<Map<String, NotificationReviewDecision>> completer =
      Completer<Map<String, NotificationReviewDecision>>();
  List<NotificationReviewCandidate> lastCandidates = const [];

  @override
  bool get isAvailable => true;

  @override
  Future<Map<String, NotificationReviewDecision>> reviewBatch(
    List<NotificationReviewCandidate> candidates, {
    List<String> categoryNames = const [],
  }) {
    lastCandidates = candidates;
    return completer.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FinanceDatabase db;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = FinanceDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test(
      'ingestItems inserts immediately before delayed AI finishes, skips non-pending rows, and handles dedupeHash collision without aborting batch',
      () async {
    final reviewer = _DelayedFakeReviewer();
    final bridge = NativeQueueBridge(db, prefs: prefs, aiReviewer: reviewer);
    final t0 = DateTime.utc(2026, 12, 21, 10, 0);

    final inserted = await bridge.ingestItems([
      NativeQueuedItem(
        queueId: 'q_pending',
        packageName: 'com.VCB',
        title: 'VCB Digibank',
        sanitizedBody: 'SD TK ****4455 -55,000 VND tai HIGHLANDS COFFEE',
        postedAt: t0,
      ),
      NativeQueuedItem(
        queueId: 'q_approved',
        packageName: 'com.VCB',
        title: 'VCB Digibank',
        sanitizedBody: 'SD TK ****4455 -65,000 VND tai PHUC LONG',
        postedAt: t0.add(const Duration(seconds: 5)),
      ),
      NativeQueuedItem(
        queueId: 'q_deleted',
        packageName: 'com.VCB',
        title: 'VCB Digibank',
        sanitizedBody: 'SD TK ****4455 -75,000 VND tai STARBUCKS',
        postedAt: t0.add(const Duration(seconds: 10)),
      ),
      NativeQueuedItem(
        queueId: 'q_collide',
        packageName: 'com.VCB',
        title: 'VCB Digibank',
        sanitizedBody: 'SD TK ****4455 -85,000 VND tai WINMART',
        postedAt: t0,
      ),
      NativeQueuedItem(
        queueId: 'q_after_collide',
        packageName: 'com.VCB',
        title: 'VCB Digibank',
        sanitizedBody: 'SD TK ****4455 -95,000 VND tai GRAB',
        postedAt: t0.add(const Duration(seconds: 20)),
      ),
    ]);

    // Must return immediately while AI completer has NOT completed yet.
    expect(inserted, 5);
    expect(reviewer.completer.isCompleted, isFalse);

    final rowsBeforeAi = await db.select(db.pendingTransactions).get();
    expect(rowsBeforeAi.length, 5);

    // Simulate user approving q_approved and deleting q_deleted while AI is in flight.
    final approvedRow =
        rowsBeforeAi.firstWhere((r) => r.amountMinor == 65000);
    final deletedRow =
        rowsBeforeAi.firstWhere((r) => r.amountMinor == 75000);
    await (db.update(db.pendingTransactions)
          ..where((t) => t.id.equals(approvedRow.id)))
        .write(const PendingTransactionsCompanion(status: Value('approved')));
    await (db.delete(db.pendingTransactions)
          ..where((t) => t.id.equals(deletedRow.id)))
        .go();

    // Now complete AI review:
    // - q_pending gets enriched normally.
    // - q_approved & q_deleted must be untouched.
    // - q_collide normalizes to the EXACT same (pkg, expense, 55000, t0, title) as q_pending
    //   triggering a dedupeHash collision -> dismissed safely.
    // - q_after_collide MUST still get enriched (batch not aborted!).
    reviewer.completer.complete({
      'q_pending': const NotificationReviewDecision(
        id: 'q_pending',
        cleanTitle: 'Highlands Coffee',
        cleanNote: 'Cà phê sáng',
        confidence: 0.95,
      ),
      'q_approved': const NotificationReviewDecision(
        id: 'q_approved',
        cleanTitle: 'SHOULD NOT OVERWRITE',
        confidence: 0.99,
      ),
      'q_deleted': const NotificationReviewDecision(
        id: 'q_deleted',
        cleanTitle: 'SHOULD NOT RECREATE',
        confidence: 0.99,
      ),
      'q_collide': const NotificationReviewDecision(
        id: 'q_collide',
        cleanTitle: 'Highlands Coffee',
        verifiedAmountMinor: 55000,
        direction: 'expense',
        confidence: 0.9,
      ),
      'q_after_collide': const NotificationReviewDecision(
        id: 'q_after_collide',
        cleanTitle: 'Grab Car',
        cleanNote: 'Đi làm',
        confidence: 0.95,
      ),
    });

    // Yield microtasks/event loop for unawaited background enrichment.
    await Future<void>.delayed(const Duration(milliseconds: 50));

    final rowsAfterAi = await db.select(db.pendingTransactions).get();
    expect(rowsAfterAi.length, 4); // deletedRow stayed deleted

    final pRow = rowsAfterAi.firstWhere((r) => r.amountMinor == 55000);
    expect(pRow.status, 'pending');
    expect(pRow.merchantOrTitle, 'Highlands Coffee');
    expect(pRow.sanitizedSnippet, 'Cà phê sáng');

    final aRow = rowsAfterAi.firstWhere((r) => r.id == approvedRow.id);
    expect(aRow.status, 'approved');
    expect(aRow.merchantOrTitle, isNot('SHOULD NOT OVERWRITE'));

    final cRow = rowsAfterAi.firstWhere((r) => r.amountMinor == 85000);
    expect(cRow.status, 'dismissed');

    final eRow = rowsAfterAi.firstWhere((r) => r.amountMinor == 95000);
    expect(eRow.status, 'pending');
    expect(eRow.merchantOrTitle, 'Grab Car');
    expect(eRow.sanitizedSnippet, 'Đi làm');
  });
}
