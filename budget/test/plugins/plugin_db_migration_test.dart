import 'dart:ffi';
import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:drift_dev/api/migrations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/open.dart';

import '../generated_migrations/schema.dart';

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

  for (final fromVersion in [46, 47, 48, 49]) {
    test('migrates v$fromVersion to v50 cleanly preserving wallets & transactions', () async {
      final verifier = SchemaVerifier(GeneratedHelper());
      final schema = await verifier.schemaAt(fromVersion);

      schema.rawDatabase.execute(
        "INSERT INTO wallets (wallet_pk, name, date_created, \"order\", currency, decimals) "
        "VALUES ('w_main', 'Ví chính', 1700000000, 0, 'vnd', 0)",
      );
      schema.rawDatabase.execute(
        "INSERT INTO transactions (transaction_pk, name, amount, note, category_fk, wallet_fk, date_created, income, paid, skip_paid) "
        "VALUES ('tx_1', 'Cà phê', -45000.0, '', '0', 'w_main', 1700000000, 0, 1, 0)",
      );
      if (fromVersion == 49) {
        schema.rawDatabase.execute(
          "INSERT INTO installed_plugins (plugin_id, name, active_version, install_state, active_verified, enabled, manifest_json, package_sha256, installed_at, updated_at) "
          "VALUES ('legacy-p', 'Legacy', '1.0.0', 'active', 1, 1, '{}', 'abc', 1700000000, 1700000000)",
        );
      }

      final db = FinanceDatabase(schema.newConnection());
      await db.customSelect('SELECT 1').get();

      final tables = await db
          .customSelect("SELECT name FROM sqlite_master WHERE type='table'")
          .get();
      final names = tables.map((r) => r.read<String>('name')).toSet();
      expect(
        names,
        containsAll([
          'installed_plugins',
          'plugin_storage_entries',
          'plugin_proposal_receipts',
        ]),
      );

      if (fromVersion == 49) {
        final legacy = await db.getInstalledPlugin('legacy-p');
        expect(legacy, isNotNull);
        expect(legacy!.isOfficialSigned, isFalse);
      }

      // Existing user financial data is untouched.
      expect((await db.select(db.wallets).get()).single.walletPk, 'w_main');
      expect((await db.select(db.transactions).get()).single.amount, -45000.0);

      // New plugin tables are immediately usable (backup/restore compatible).
      await db.setPluginStorageValue('offline-sandbox-demo', 'notes', '["ok"]');
      expect(
        await db.getPluginStorageValue('offline-sandbox-demo', 'notes'),
        '["ok"]',
      );
      await db.insertPluginProposalReceipt(
        PluginProposalReceiptsCompanion.insert(
          pluginId: 'offline-sandbox-demo',
          idempotencyKey: 'k1',
          targetType: 'transaction',
          targetId: 'tx_1',
        ),
      );
      final receipt =
          await db.getPluginProposalReceipt('offline-sandbox-demo', 'k1');
      expect(receipt?.targetId, 'tx_1');

      await db.close();
    });
  }
}
