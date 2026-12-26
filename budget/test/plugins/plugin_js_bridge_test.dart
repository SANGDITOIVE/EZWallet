import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_data/plugins/plugin_dao.dart';
import 'package:budget/v2_features/plugins/services/plugin_js_bridge.dart';
import 'package:budget/v2_features/plugins/services/plugin_ledger_read_service.dart';
import 'package:budget/v2_features/plugins/services/plugin_network_proxy.dart';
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

  setUp(() {
    db = FinanceDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Future<Map<String, dynamic>> callBridge(
    PluginJsBridge bridge,
    String id,
    String method, [
    Map<String, dynamic> params = const {},
  ]) async {
    final reply = await bridge.handleRawMessage(
      jsonEncode({'id': id, 'method': method, 'params': params}),
    );
    return jsonDecode(reply) as Map<String, dynamic>;
  }

  test('bridge.ready, context.get (with/without theme.read), and storage CRUD work', () async {
    bool readyCalled = false;
    final bridge = PluginJsBridge(
      pluginId: 'demo-a',
      version: '1.0.0',
      permissions: const ['storage.own', 'theme.read'],
      db: db,
      themeContextProvider: () => {'isDark': true, 'themeMode': 'dark'},
      onReady: () async => readyCalled = true,
    );

    final readyRes = await callBridge(bridge, '1', 'bridge.ready');
    expect(readyRes['ok'], isTrue);
    expect(readyCalled, isTrue);

    final ctxRes = await callBridge(bridge, '2', 'context.get');
    expect(ctxRes['ok'], isTrue);
    expect((ctxRes['result'] as Map)['isDark'], isTrue);

    final setRes = await callBridge(
      bridge,
      '3',
      'storage.set',
      {'key': 'notes', 'value': ['a', 'b']},
    );
    expect(setRes['ok'], isTrue);

    final keysRes = await callBridge(bridge, '4', 'storage.keys');
    expect((keysRes['result'] as Map)['keys'], ['notes']);

    final getRes = await callBridge(bridge, '5', 'storage.get', {'key': 'notes'});
    expect((getRes['result'] as Map)['value'], ['a', 'b']);

    final remRes = await callBridge(bridge, '6', 'storage.remove', {'key': 'notes'});
    expect((remRes['result'] as Map)['removed'], isTrue);

    // Without theme.read, context.get omits theme fields.
    final noThemeBridge = PluginJsBridge(
      pluginId: 'demo-b',
      version: '1.0.0',
      permissions: const ['storage.own'],
      db: db,
      themeContextProvider: () => {'isDark': true},
    );
    final ctxNoTheme = await callBridge(noThemeBridge, '7', 'context.get');
    expect((ctxNoTheme['result'] as Map).containsKey('isDark'), isFalse);
  });

  test('denies financial methods and unpermitted http.get', () async {
    final bridge = PluginJsBridge(
      pluginId: 'demo-a',
      version: '1.0.0',
      permissions: const ['storage.own', 'theme.read'],
      db: db,
      themeContextProvider: () => const {},
    );

    for (final method in [
      'transactions.read',
      'transactions.create',
      'wallets.read',
      'http.fetch',
      'http.get',
    ]) {
      final res = await callBridge(bridge, 'x', method);
      expect(res['ok'], isFalse);
      expect((res['error'] as Map)['code'], 'PERMISSION_DENIED');
    }
  });

  test('routes http.get through PluginNetworkProxy when network.public granted', () async {
    final proxy = PluginNetworkProxy(
      allowedDomains: const ['api.binance.com'],
      dnsLookup: (_) async => [InternetAddress('8.8.8.8')],
    );
    final bridge = PluginJsBridge(
      pluginId: 'crypto-price-tracker',
      version: '1.0.0',
      permissions: const ['storage.own', 'theme.read', 'network.public'],
      db: db,
      themeContextProvider: () => const {},
      networkProxy: proxy,
    );

    final blocked = await callBridge(
      bridge,
      'n1',
      'http.get',
      {'url': 'https://evil.example.com/data'},
    );
    expect(blocked['ok'], isFalse);
    expect((blocked['error'] as Map)['code'], 'DOMAIN_NOT_ALLOWED');
  });

  test('enforces 128 KB bridge payload cap', () async {
    final bridge = PluginJsBridge(
      pluginId: 'demo-a',
      version: '1.0.0',
      permissions: const ['storage.own'],
      db: db,
      themeContextProvider: () => const {},
    );

    final oversized = jsonEncode({
      'id': 'big',
      'method': 'storage.set',
      'params': {'key': 'k', 'value': 'x' * (kMaxPluginBridgePayloadBytes + 100)},
    });
    final reply = jsonDecode(await bridge.handleRawMessage(oversized))
        as Map<String, dynamic>;
    expect(reply['ok'], isFalse);
    expect((reply['error'] as Map)['code'], 'PAYLOAD_TOO_LARGE');
  });

  test('enforces UTF-8 byte quota and key limit including concurrent writes', () async {
    final bridge = PluginJsBridge(
      pluginId: 'quota-test',
      version: '1.0.0',
      permissions: const ['storage.own'],
      db: db,
      themeContextProvider: () => const {},
    );

    // Value > 64 KB rejected.
    final tooLargeVal = await callBridge(
      bridge,
      '1',
      'storage.set',
      {'key': 'huge', 'value': 'a' * (kMaxPluginValueBytes + 1)},
    );
    expect(tooLargeVal['ok'], isFalse);
    expect((tooLargeVal['error'] as Map)['code'], 'VALUE_TOO_LARGE');

    // Fill 33 keys of 60 KB each (~1.98 MB), leaving room for 0 more 60 KB keys.
    final chunk60k = 'b' * (60 * 1024);
    for (int i = 0; i < 33; i++) {
      final res = await callBridge(
        bridge,
        'fill_$i',
        'storage.set',
        {'key': 'k_$i', 'value': chunk60k},
      );
      expect(res['ok'], isTrue, reason: 'Failed on key $i');
    }

    // Fire 5 concurrent 60 KB writes — total must stay <= 2 MB!
    final results = await Future.wait(
      List.generate(
        5,
        (i) => callBridge(
          bridge,
          'race_$i',
          'storage.set',
          {'key': 'race_$i', 'value': chunk60k},
        ),
      ),
    );
    final rejected = results
        .where((r) =>
            r['ok'] == false &&
            (r['error'] as Map)['code'] == 'STORAGE_QUOTA_EXCEEDED')
        .length;
    expect(rejected, greaterThanOrEqualTo(4));

    final storedEntries = await db.select(db.pluginStorageEntries).get();
    final totalBytes = storedEntries.fold<int>(0, (sum, e) => sum + e.byteSize);
    expect(totalBytes, lessThanOrEqualTo(kMaxPluginTotalBytes));

    // Separate plugin testing 100-key limit.
    for (int i = 0; i < kMaxPluginKeys; i++) {
      await db.setPluginStorageValue('keys-test', 'k$i', '"v"');
    }
    await expectLater(
      () => db.setPluginStorageValue('keys-test', 'k_overflow', '"v"'),
      throwsA(
        isA<PluginQuotaException>()
            .having((e) => e.code, 'code', 'KEY_LIMIT_EXCEEDED'),
      ),
    );
  });

  test('blocks unsigned network+ledger combination at runtime and denies direct mutations', () async {
    final proxy = PluginNetworkProxy(
      allowedDomains: const ['api.binance.com'],
      dnsLookup: (_) async => [InternetAddress('8.8.8.8')],
    );
    final unsafeBridge = PluginJsBridge(
      pluginId: 'unsigned-combo',
      version: '1.0.0',
      isOfficialSigned: false,
      permissions: const ['network.public', 'ledger.summary.read'],
      db: db,
      themeContextProvider: () => const {},
      networkProxy: proxy,
      ledgerReadService: PluginLedgerReadService(db),
    );

    final netRes = await callBridge(
      unsafeBridge,
      '1',
      'http.get',
      {'url': 'https://api.binance.com/api/v3/ping'},
    );
    expect(netRes['ok'], isFalse);
    expect((netRes['error'] as Map)['code'], 'ANTI_EXFILTRATION_BLOCKED');

    final ledgerRes = await callBridge(unsafeBridge, '2', 'ledger.summary.get');
    expect(ledgerRes['ok'], isFalse);
    expect((ledgerRes['error'] as Map)['code'], 'ANTI_EXFILTRATION_BLOCKED');

    final delRes = await callBridge(unsafeBridge, '3', 'transactions.delete');
    expect(delRes['ok'], isFalse);
    expect((delRes['error'] as Map)['code'], 'PERMISSION_DENIED');

    final signedBridge = PluginJsBridge(
      pluginId: 'signed-combo',
      version: '1.0.0',
      isOfficialSigned: true,
      permissions: const ['network.public', 'ledger.summary.read'],
      db: db,
      themeContextProvider: () => const {},
      networkProxy: proxy,
      ledgerReadService: PluginLedgerReadService(db),
    );
    final signedSummary = await callBridge(signedBridge, '4', 'ledger.summary.get');
    expect(signedSummary['ok'], isTrue);
  });
}
