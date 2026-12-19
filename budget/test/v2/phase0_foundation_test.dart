import '../generated_migrations/schema.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/v2_core/auth/auth_service.dart';
import 'package:budget/v2_core/auth/oauth_config.dart';
import 'package:budget/v2_core/config/feature_flags.dart';
import 'package:budget/v2_data/db/vnd_amount_mapper.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift_dev/api/migrations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Phase 0 — Foundation, Feature Flags, OAuth & Drift v46->v47', () {
    test('Legacy Cashew Drive Sync and Firebase Sync are disabled by default', () {
      expect(kEnableLegacyCashewSync, isFalse);
      expect(kEnableLegacyFirebaseSync, isFalse);
      expect(kEnableV2DeltaSync, isTrue);
      expect(kZeroTokenLocalOnly, isTrue);
    });

    test('VndAmountMapper rounds VNĐ integer and maps Cashew double polarity', () {
      expect(VndAmountMapper.toMinorInt(150000.4), 150000);
      expect(VndAmountMapper.toMinorInt(-55000.6), 55001);
      expect(VndAmountMapper.toCashewSignedDouble(55000, isIncome: false), -55000.0);
      expect(VndAmountMapper.toCashewSignedDouble(200000, isIncome: true), 200000.0);
      expect(VndAmountMapper.formatVnd(1250000), '1.250.000 ₫');
      expect(
        VndAmountMapper.formatVnd(55000, showSign: true, isIncome: false),
        '-55.000 ₫',
      );
      expect(() => VndAmountMapper.toMinorInt(double.nan), throwsArgumentError);
    });

    test('PKCE S256 & AuthController handles expiry and 1-tap reauth', () async {
      final pkce = PkcePair.generate();
      expect(pkce.codeVerifier.length, greaterThan(32));
      expect(pkce.codeChallenge.length, greaterThan(32));
      final authUri = PkcePair.buildAuthorizationUri(
        clientId: 'desktop-client-id',
        redirectUri: 'http://127.0.0.1:43821/oauth2callback',
        scopes: const ['https://www.googleapis.com/auth/drive.file'],
        codeChallenge: pkce.codeChallenge,
        state: 'abc',
      );
      expect(authUri.queryParameters['code_challenge_method'], 'S256');
      expect(authUri.queryParameters['redirect_uri'], 'http://127.0.0.1:43821/oauth2callback');

      var signInCount = 0;
      final store = InMemoryAuthTokenStore();
      final service = PlatformAuthService(
        platformLabel: 'web',
        config: const OAuthConfig(
          webClientId: 'test-web-client.apps.googleusercontent.com',
          androidClientId: '',
          desktopClientId: '',
        ),
        tokenStore: store,
        signInDelegate: (cfg, interactive) async {
          signInCount++;
          return AuthSession(
            email: 'user@example.com',
            displayName: 'User',
            accessToken: 'tok_$signInCount',
            expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
          );
        },
      );

      final controller = AuthController(service);
      expect(await controller.signIn(), isTrue);
      expect(controller.state.status, AuthStatus.authenticated);

      // Simulate 7-day Testing token expiration / 401
      controller.markTokenExpired();
      expect(controller.state.needsOneTapReauth, isTrue);

      // 1-tap Re-auth recovers cleanly
      expect(await controller.reauthenticateOneTap(), isTrue);
      expect(controller.state.status, AuthStatus.authenticated);
      expect(controller.state.session?.accessToken, 'tok_2');
    });

    test('Android OAuth works via Play Services config, initialize auto-refreshes silently, and expired headers auto-refresh', () async {
      const emptyConfig = OAuthConfig(
        webClientId: '',
        androidClientId: '',
        desktopClientId: '',
      );
      expect(
        emptyConfig.isConfiguredForCurrentPlatform(
          overridePlatform: TargetPlatform.android,
          overrideIsWeb: false,
        ),
        isTrue,
      );

      final store = InMemoryAuthTokenStore();
      await store.write(
        AuthSession(
          email: 'ez@example.com',
          displayName: 'EZ',
          accessToken: '',
          expiresAt: DateTime.now().toUtc().subtract(const Duration(minutes: 5)),
        ),
      );

      var refreshCalls = 0;
      final service = PlatformAuthService(
        platformLabel: 'android',
        config: emptyConfig,
        tokenStore: store,
        signInDelegate: (cfg, interactive) async {
          refreshCalls++;
          return AuthSession(
            email: 'ez@example.com',
            displayName: 'EZ',
            accessToken: 'silent_tok_$refreshCalls',
            expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
          );
        },
      );

      final controller = AuthController(service);
      await controller.initialize();
      expect(controller.state.status, AuthStatus.authenticated);
      expect(controller.state.session?.accessToken, 'silent_tok_1');

      // Simulate cached session expiring and getAuthHeaders silently refreshing
      await store.write(
        AuthSession(
          email: 'ez@example.com',
          displayName: 'EZ',
          accessToken: 'expired_tok',
          expiresAt: DateTime.now().toUtc().subtract(const Duration(minutes: 10)),
        ),
      );
      final freshService = PlatformAuthService(
        platformLabel: 'android',
        config: emptyConfig,
        tokenStore: store,
        signInDelegate: (cfg, interactive) async {
          refreshCalls++;
          return AuthSession(
            email: 'ez@example.com',
            displayName: 'EZ',
            accessToken: 'refreshed_header_tok',
            expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
          );
        },
      );
      final headers = await freshService.getAuthHeaders();
      expect(headers['Authorization'], 'Bearer refreshed_header_tok');

      // When silent sign-in fails on cold start (new service instance), fall back cleanly to needsReauth
      final coldStore = InMemoryAuthTokenStore();
      await coldStore.write(
        AuthSession(
          email: 'ez@example.com',
          displayName: 'EZ',
          accessToken: '',
          expiresAt: DateTime.now().toUtc().subtract(const Duration(minutes: 5)),
        ),
      );
      final failingService = PlatformAuthService(
        platformLabel: 'android',
        config: emptyConfig,
        tokenStore: coldStore,
        signInDelegate: (cfg, interactive) async {
          throw const AuthReauthRequiredException('expired');
        },
      );
      final coldController = AuthController(failingService);
      await coldController.initialize();
      expect(coldController.state.status, AuthStatus.needsReauth);
    });

    test('Drift migration from v46 to v47 preserves data and creates 4 v2 tables',
        () async {
      final verifier = SchemaVerifier(GeneratedHelper());
      final schema = await verifier.schemaAt(46);

      // Seed v46 Cashew wallet, category, and transaction before upgrading
      schema.rawDatabase.execute(
        "INSERT INTO wallets (wallet_pk, name, date_created, \"order\", currency, decimals) "
        "VALUES ('w_vnd', 'Ví BIDV', 1700000000, 0, 'vnd', 0)",
      );
      schema.rawDatabase.execute(
        "INSERT INTO categories (category_pk, name, date_created, \"order\", income) "
        "VALUES ('c_coffee', 'Cà phê', 1700000000, 0, 0)",
      );
      schema.rawDatabase.execute(
        "INSERT INTO transactions (transaction_pk, name, amount, note, category_fk, wallet_fk, date_created, income, paid, skip_paid) "
        "VALUES ('tx_1', 'Highlands', -55000.0, 'Cafe sáng', 'c_coffee', 'w_vnd', 1700000000, 0, 1, 0)",
      );

      final db = FinanceDatabase(schema.newConnection());
      // Trigger Drift migration (v46 -> v47) without relying on Cashew's
      // non-deterministic `withDefault(Constant(DateTime.now()))` epoch check.
      await db.customSelect('SELECT 1').get();

      // Verify all 4 new v2 tables exist in SQLite after migration
      final tables = await db
          .customSelect("SELECT name FROM sqlite_master WHERE type='table'")
          .get();
      final tableNames = tables.map((r) => r.read<String>('name')).toSet();
      expect(
        tableNames,
        containsAll([
          'pending_transactions',
          'merchant_category_rules',
          'ignore_rules',
          'sync_changelog',
        ]),
      );

      // Existing Cashew rows must be preserved
      final wallets = await db.select(db.wallets).get();
      final txs = await db.select(db.transactions).get();
      expect(wallets.map((w) => w.walletPk), contains('w_vnd'));
      expect(txs.single.amount, -55000.0);

      // All 4 new v2 tables must be queryable & writable
      await db.into(db.pendingTransactions).insert(
            PendingTransactionsCompanion.insert(
              id: 'p_1',
              source: 'notification',
              merchantOrTitle: 'Highlands Coffee',
              amountMinor: 55000,
              direction: 'expense',
              dedupeHash: 'hash_1',
              occurredAt: DateTime.utc(2026, 12, 17, 9, 0),
              createdAt: DateTime.utc(2026, 12, 17, 9, 0),
              sanitizedSnippet: 'GD -55,000 VND tai HIGHLANDS',
            ),
          );
      await db.into(db.merchantCategoryRules).insert(
            MerchantCategoryRulesCompanion.insert(
              id: 'r_1',
              normalizedMerchant: 'highlands coffee',
              categoryId: 'c_coffee',
              walletId: const Value('w_vnd'),
              updatedAt: DateTime.utc(2026, 12, 17, 9, 0),
            ),
          );
      await db.into(db.ignoreRules).insert(
            IgnoreRulesCompanion.insert(
              id: 'i_1',
              keywordRegex: 'khuyen mai',
            ),
          );
      await db.into(db.syncChangelog).insert(
            SyncChangelogCompanion.insert(
              opId: 'op_1',
              deviceId: 'android_1',
              entityType: 'pending_transaction',
              entityId: 'p_1',
              opType: 'upsert',
              payloadJson: '{"id":"p_1"}',
              hlcTimestamp: '0001760000000000-00000-android_1',
            ),
          );

      expect((await db.select(db.pendingTransactions).get()).single.amountMinor, 55000);
      expect((await db.select(db.merchantCategoryRules).get()).single.hitCount, 1);
      expect((await db.select(db.ignoreRules).get()).single.enabled, isTrue);
      expect((await db.select(db.syncChangelog).get()).single.opId, 'op_1');

      await db.close();
    });
  });
}
