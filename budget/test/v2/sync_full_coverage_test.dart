import 'package:budget/v2_data/sync/hlc_clock.dart';
import 'package:budget/v2_data/sync/ledger_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Full Delta Sync coverage (pure LedgerSnapshot)', () {
    test('round-trips all entity types including plugins, storage, receipts, asset_packs, and stocks', () {
      final clock = HlcClock(deviceId: 'devA');
      final ops = <DeltaOp>[
        DeltaOp(
          opId: 'op-wallet',
          deviceId: 'devA',
          entityType: 'wallet',
          entityId: 'w1',
          opType: 'upsert',
          payload: const {'wallet_pk': 'w1', 'name': 'Main Wallet'},
          hlcTimestamp: clock.tick().serialize(),
        ),
        DeltaOp(
          opId: 'op-stock-cfg',
          deviceId: 'devA',
          entityType: 'wallet_stock_config',
          entityId: 'w1',
          opType: 'upsert',
          payload: const {
            'wallet_pk': 'w1',
            'account_type': 'securities',
            'buy_fee_rate_pct': 0.15,
            'deleted': false,
          },
          hlcTimestamp: clock.tick().serialize(),
        ),
        DeltaOp(
          opId: 'op-stock-trade',
          deviceId: 'devA',
          entityType: 'stock_trade',
          entityId: 'tr1',
          opType: 'upsert',
          payload: const {
            'id': 'tr1',
            'wallet_fk': 'w1',
            'symbol': 'FPT',
            'side': 'buy',
            'quantity': 100,
            'price_vnd': 125000,
            'gross_amount_vnd': 12500000,
            'fee_vnd': 18750,
            'tax_vnd': 0,
            'deleted': false,
          },
          hlcTimestamp: clock.tick().serialize(),
        ),
        DeltaOp(
          opId: 'op-plugin',
          deviceId: 'devA',
          entityType: 'installed_plugin',
          entityId: 'icon-pack-pro-3d',
          opType: 'upsert',
          payload: const {
            'plugin_id': 'icon-pack-pro-3d',
            'name': 'Icon Pack Pro 3D',
            'active_version': '1.0.0',
            'enabled': true,
            'is_official_signed': true,
            'manifest_json': '{"id":"icon-pack-pro-3d","kind":"icon_pack"}',
            'package_sha256': 'abc123',
          },
          hlcTimestamp: clock.tick().serialize(),
        ),
        DeltaOp(
          opId: 'op-plugin-storage',
          deviceId: 'devA',
          entityType: 'plugin_storage',
          entityId: 'icon-pack-pro-3d::lastTheme',
          opType: 'upsert',
          payload: const {
            'plugin_id': 'icon-pack-pro-3d',
            'storage_key': 'lastTheme',
            'value_json': '"dark"',
            'byte_size': 6,
          },
          hlcTimestamp: clock.tick().serialize(),
        ),
        DeltaOp(
          opId: 'op-ai-copilot-storage',
          deviceId: 'devA',
          entityType: 'plugin_storage',
          entityId: 'ai-copilot::pref:profile',
          opType: 'upsert',
          payload: const {
            'plugin_id': 'ai-copilot',
            'storage_key': 'pref:profile',
            'value_json': '{"monthlyIncomeTarget":25000000}',
            'byte_size': 32,
          },
          hlcTimestamp: clock.tick().serialize(),
        ),
        DeltaOp(
          opId: 'op-plugin-receipt',
          deviceId: 'devA',
          entityType: 'plugin_proposal_receipt',
          entityId: 'demo::idem-1',
          opType: 'upsert',
          payload: const {
            'plugin_id': 'demo',
            'idempotency_key': 'idem-1',
            'target_type': 'pending_inbox',
            'target_id': 'pend-1',
          },
          hlcTimestamp: clock.tick().serialize(),
        ),
        DeltaOp(
          opId: 'op-asset-packs',
          deviceId: 'devA',
          entityType: 'app_prefs',
          entityId: 'asset_packs',
          opType: 'upsert',
          payload: const {
            'active_icon_pack_id': 'icon-pack-classic-color',
            'active_font_pack_id': 'font-pack-dm-sans',
            'active_decor_pack_ids': ['icon-pack-festive-fun', 'icon-pack-pro-3d'],
          },
          hlcTimestamp: clock.tick().serialize(),
        ),
      ];

      final snapshot = LedgerSnapshot.empty().applyOps(ops);
      final encoded = snapshot.toJsonString();
      final decoded = LedgerSnapshot.fromJsonString(encoded);

      expect(decoded.entities.length, equals(ops.length));
      expect(decoded.entities['installed_plugin:icon-pack-pro-3d']?.data['enabled'], isTrue);
      expect(decoded.entities['plugin_storage:icon-pack-pro-3d::lastTheme']?.data['value_json'], equals('"dark"'));
      expect(decoded.entities['plugin_proposal_receipt:demo::idem-1']?.data['target_id'], equals('pend-1'));
      expect(decoded.entities['app_prefs:asset_packs']?.data['active_icon_pack_id'], equals('icon-pack-classic-color'));
      expect(decoded.entities['app_prefs:asset_packs']?.data['active_font_pack_id'], equals('font-pack-dm-sans'));
      expect(
        decoded.entities['app_prefs:asset_packs']?.data['active_decor_pack_ids'],
        equals(['icon-pack-festive-fun', 'icon-pack-pro-3d']),
      );
      expect(decoded.entities['wallet_stock_config:w1']?.data['account_type'], equals('securities'));
      expect(decoded.entities['stock_trade:tr1']?.data['symbol'], equals('FPT'));
    });

    test('LWW conflict resolution and delete tombstones work for plugins and asset packs', () {
      final clockA = HlcClock(deviceId: 'devA');
      final t1 = clockA.tick().serialize();
      final t2 = clockA.tick().serialize();
      final t3 = clockA.tick().serialize();

      final base = LedgerSnapshot.empty().applyOps([
        DeltaOp(
          opId: 'op1',
          deviceId: 'devA',
          entityType: 'installed_plugin',
          entityId: 'font-pack-dm-sans',
          opType: 'upsert',
          payload: const {'plugin_id': 'font-pack-dm-sans', 'enabled': true},
          hlcTimestamp: t1,
        ),
        DeltaOp(
          opId: 'op2',
          deviceId: 'devB',
          entityType: 'installed_plugin',
          entityId: 'font-pack-dm-sans',
          opType: 'upsert',
          payload: const {'plugin_id': 'font-pack-dm-sans', 'enabled': false},
          hlcTimestamp: t2,
        ),
      ]);

      expect(base.entities['installed_plugin:font-pack-dm-sans']?.data['enabled'], isFalse);

      // Stale op must NOT win
      final afterStale = base.applyOps([
        DeltaOp(
          opId: 'op0',
          deviceId: 'devC',
          entityType: 'installed_plugin',
          entityId: 'font-pack-dm-sans',
          opType: 'upsert',
          payload: const {'plugin_id': 'font-pack-dm-sans', 'enabled': true},
          hlcTimestamp: t1,
        ),
      ]);
      expect(afterStale.entities['installed_plugin:font-pack-dm-sans']?.data['enabled'], isFalse);

      // Newer tombstone deletes cleanly
      final afterDelete = afterStale.applyOps([
        DeltaOp(
          opId: 'op3',
          deviceId: 'devB',
          entityType: 'installed_plugin',
          entityId: 'font-pack-dm-sans',
          opType: 'delete',
          payload: const {},
          hlcTimestamp: t3,
        ),
      ]);
      expect(afterDelete.entities['installed_plugin:font-pack-dm-sans']?.deleted, isTrue);
    });
  });
}
