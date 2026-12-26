import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_features/plugins/models/plugin_transaction_proposal.dart';
import 'package:budget/v2_features/plugins/services/plugin_proposal_service.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/open.dart';

void main() {
  setUpAll(() {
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

  late FinanceDatabase db;
  late PluginProposalService service;

  setUp(() async {
    db = FinanceDatabase(NativeDatabase.memory());
    service = PluginProposalService(db);

    await db.into(db.wallets).insert(
          WalletsCompanion.insert(
            walletPk: const Value('w_main'),
            name: 'Ví chính',
            order: 0,
            currency: const Value('vnd'),
            decimals: const Value(0),
          ),
        );
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            categoryPk: const Value('c_food'),
            name: 'Ăn uống',
            order: 0,
            income: const Value(false),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  test('submitSingleProposal saves on confirm, deduplicates, and respects cancel', () async {
    final proposal = PluginTransactionProposal.fromMap({
      'idempotencyKey': 'key-1',
      'title': 'Cơm trưa',
      'amount': 45000,
      'direction': 'expense',
      'categoryHint': 'ăn uống',
      'note': 'gần công ty',
    });

    final cancelled = await service.submitSingleProposal(
      pluginId: 'demo-p2',
      pluginName: 'Demo P2',
      proposal: proposal,
      confirmCallback: (_) async => null,
    );
    expect(cancelled['status'], 'cancelled');
    expect((await db.select(db.transactions).get()).length, 0);

    final saved = await service.submitSingleProposal(
      pluginId: 'demo-p2',
      pluginName: 'Demo P2',
      proposal: proposal,
      confirmCallback: (p) async => p.copyWith(amount: 50000),
    );
    expect(saved['status'], 'saved');
    final txs = await db.select(db.transactions).get();
    expect(txs.length, 1);
    expect(txs.single.amount, -50000.0);
    expect(txs.single.categoryFk, 'c_food');

    final receipt = await db.getPluginProposalReceipt('demo-p2', 'key-1');
    expect(receipt, isNotNull);
    expect(receipt!.targetType, 'transaction');

    bool confirmCalled = false;
    final dup = await service.submitSingleProposal(
      pluginId: 'demo-p2',
      pluginName: 'Demo P2',
      proposal: proposal,
      confirmCallback: (p) async {
        confirmCalled = true;
        return p;
      },
    );
    expect(dup['status'], 'duplicate');
    expect(dup['transactionPk'], saved['transactionPk']);
    expect(confirmCalled, isFalse);
  });

  test('submitBatchProposals queues into PendingTransactions and enforces cap/dedup', () async {
    final batch = [
      PluginTransactionProposal.fromMap({
        'idempotencyKey': 'b-1',
        'title': 'Cafe',
        'amount': 30000,
        'direction': 'expense',
      }),
      PluginTransactionProposal.fromMap({
        'idempotencyKey': 'b-1', // duplicate within batch
        'title': 'Cafe dup',
        'amount': 30000,
        'direction': 'expense',
      }),
      PluginTransactionProposal.fromMap({
        'idempotencyKey': 'b-2',
        'title': 'Hoàn tiền',
        'amount': 20000,
        'direction': 'income',
      }),
    ];

    final res = await service.submitBatchProposals(
      pluginId: 'demo-p2',
      pluginName: 'Demo P2',
      proposals: batch,
      confirmCallback: (items, dupCount) async {
        expect(items.length, 2);
        expect(dupCount, 1);
        return true;
      },
    );
    expect(res['status'], 'queued');
    expect(res['insertedCount'], 2);
    expect(res['duplicateCount'], 1);

    final pending = await db.select(db.pendingTransactions).get();
    expect(pending.length, 2);
    expect(pending.every((p) => p.source == 'plugin'), isTrue);
    final expectedHash =
        sha256.convert(utf8.encode('plugin|demo-p2|b-1')).toString();
    expect(pending.any((p) => p.dedupeHash == expectedHash), isTrue);

    // Resubmitting returns duplicate without calling confirmCallback.
    final dup = await service.submitBatchProposals(
      pluginId: 'demo-p2',
      pluginName: 'Demo P2',
      proposals: batch,
      confirmCallback: (_, __) async => fail('Should not prompt on duplicates'),
    );
    expect(dup['status'], 'duplicate');
    expect(dup['insertedCount'], 0);

    // > 20 items throws INVALID_BATCH_SIZE.
    final tooMany = List.generate(
      21,
      (i) => PluginTransactionProposal.fromMap({
        'idempotencyKey': 'over-$i',
        'title': 'Item $i',
        'amount': 1000,
        'direction': 'expense',
      }),
    );
    await expectLater(
      () => service.submitBatchProposals(
        pluginId: 'demo-p2',
        pluginName: 'Demo P2',
        proposals: tooMany,
        confirmCallback: (_, __) async => true,
      ),
      throwsA(
        isA<PluginProposalValidationException>()
            .having((e) => e.code, 'code', 'INVALID_BATCH_SIZE'),
      ),
    );
  });
}
