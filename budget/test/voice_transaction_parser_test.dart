import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:budget/database/tables.dart';
import 'package:budget/v2_core/ai/ai_provider_config.dart';
import 'package:budget/v2_core/ai/multi_ai_client.dart';
import 'package:budget/v2_core/brands/brand_catalog.dart';
import 'package:budget/v2_core/voice/voice_brand_learner.dart';
import 'package:budget/v2_core/voice/voice_model_manager.dart';
import 'package:budget/v2_core/voice/voice_offline_sync_service.dart';
import 'package:budget/v2_core/voice/voice_text_cleaner.dart';
import 'package:budget/v2_core/voice/voice_transaction_parser.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/open.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final now = DateTime(2026, 12, 20, 10, 0);

  late List<TransactionCategory> categories;
  late List<TransactionWallet> wallets;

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
    final catalogFile = File('assets/brands/catalog.json');
    if (catalogFile.existsSync()) {
      BrandCatalogService.instance
          .loadFromJsonString(catalogFile.readAsStringSync());
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    MultiAiClient.clearModelCache();
    VoiceBrandLearner.instance.resetInMemory();

    categories = [
      TransactionCategory(
        categoryPk: 'cat_shopping',
        name: 'Mua sắm',
        dateCreated: now,
        order: 0,
        income: false,
      ),
      TransactionCategory(
        categoryPk: 'cat_food',
        name: 'Ăn uống',
        dateCreated: now,
        order: 1,
        income: false,
      ),
      TransactionCategory(
        categoryPk: 'cat_salary',
        name: 'Lương',
        dateCreated: now,
        order: 2,
        income: true,
      ),
    ];

    wallets = [
      TransactionWallet(
        walletPk: 'w_cash',
        name: 'Tiền mặt',
        dateCreated: now,
        order: 0,
        currency: 'vnd',
        decimals: 0,
        homePageWidgetDisplay: const [],
      ),
      TransactionWallet(
        walletPk: 'w_vcb',
        name: 'Vietcombank',
        dateCreated: now,
        order: 1,
        currency: 'vnd',
        decimals: 0,
        homePageWidgetDisplay: const [],
      ),
    ];
  });

  group('VoiceTextCleaner', () {
    test('strips Vietnamese fillers without breaking brand names', () {
      final cleaned = VoiceTextCleaner.clean(
        'ờ ừm thì vừa tôi mới đi circle K mua bánh bao kiểu như trà sữa ấy hết 100 nghìn',
      );
      expect(cleaned.toLowerCase(), contains('circle k'));
      expect(cleaned.toLowerCase(), contains('bánh bao'));
      expect(cleaned.toLowerCase(), contains('trà sữa'));
      expect(cleaned.toLowerCase(), contains('100 nghìn'));
      expect(cleaned.toLowerCase(), isNot(contains('ừm')));
      expect(cleaned.toLowerCase(), isNot(contains('kiểu như')));
    });

    test('parses Vietnamese spoken & shorthand currency amounts', () {
      expect(VoiceTextCleaner.extractAmountVnd('hết 100 nghìn'), 100000);
      expect(VoiceTextCleaner.extractAmountVnd('hết một trăm nghìn'), 100000);
      expect(VoiceTextCleaner.extractAmountVnd('mua 1 triệu rưỡi'), 1500000);
      expect(VoiceTextCleaner.extractAmountVnd('hết 50k tiền mặt'), 50000);
      expect(VoiceTextCleaner.extractAmountVnd('giá 2 trăm rưỡi'), 250000);
      expect(VoiceTextCleaner.extractAmountVnd('hết 5 chục'), 50000);
      expect(VoiceTextCleaner.extractAmountVnd('tổng 100.000đ'), 100000);
      expect(VoiceTextCleaner.extractAmountVnd('2 củ'), 2000000);
    });
  });

  group('VoiceTransactionParser', () {
    test('local parse matches Circle K, amount, cash wallet, and note',
        () async {
      final parsed = await VoiceTransactionParser.parseLocal(
        rawTranscript:
            'Vừa tôi mới đi circle K mua đồ bánh bao, trà sữa hết 100 nghìn tiền mặt',
        categories: categories,
        wallets: wallets,
        learnedRules: const [],
        fallbackWalletPk: 'w_vcb',
      );

      expect(parsed.kind, VoiceTxKind.expense);
      expect(parsed.amountMinor, 100000);
      expect(parsed.brandId, 'circle-k');
      expect(parsed.walletId, 'w_cash');
      expect(parsed.title.toLowerCase(), contains('circle k'));
      expect(parsed.note.toLowerCase(), contains('bánh bao'));
      expect(parsed.note.toLowerCase(), contains('trà sữa'));
      expect(parsed.usedAi, isFalse);
    });

    test('local parse detects transfer with source and destination wallets',
        () async {
      final parsed = await VoiceTransactionParser.parseLocal(
        rawTranscript: 'Chuyển 500 nghìn từ Vietcombank sang tiền mặt',
        categories: categories,
        wallets: wallets,
        learnedRules: const [],
        fallbackWalletPk: 'w_cash',
      );

      expect(parsed.kind, VoiceTxKind.transfer);
      expect(parsed.amountMinor, 500000);
      expect(parsed.walletId, 'w_vcb');
      expect(parsed.toWalletId, 'w_cash');
    });

    test('local parse detects income', () async {
      final parsed = await VoiceTransactionParser.parseLocal(
        rawTranscript: 'Vừa nhận lương 15 triệu',
        categories: categories,
        wallets: wallets,
        learnedRules: const [],
        fallbackWalletPk: 'w_vcb',
      );

      expect(parsed.kind, VoiceTxKind.income);
      expect(parsed.amountMinor, 15000000);
    });

    test('online AI parse uses maxTokens >= 640 and merges clean JSON',
        () async {
      int? capturedMaxTokens;
      final mockClient = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        capturedMaxTokens =
            (body['max_tokens'] ?? body['max_completion_tokens']) as int?;
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'kind': 'expense',
                    'title': 'Mua đồ Circle K',
                    'amount': 100000,
                    'category_name': 'Mua sắm',
                    'wallet_name': 'Tiền mặt',
                    'to_wallet_name': '',
                    'note': 'Bánh bao, Trà sữa',
                    'brand_query': 'Circle K',
                  }),
                },
              }
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final aiClient = MultiAiClient(
        slots: const [
          AiApiSlot(
            id: 'slot1',
            provider: AiProviderType.groq,
            apiKey: 'gsk_test_1234567890',
            model: 'openai/gpt-oss-120b',
            enabled: true,
          ),
        ],
        client: mockClient,
      );

      final parsed = await VoiceTransactionParser.parseOnline(
        rawTranscript:
            'Vừa tôi mới đi circle K mua đồ bánh bao, trà sữa hết 100 nghìn tiền mặt',
        categories: categories,
        wallets: wallets,
        learnedRules: const [],
        aiClient: aiClient,
        fallbackWalletPk: 'w_vcb',
      );

      expect(capturedMaxTokens, greaterThanOrEqualTo(640));
      expect(parsed.usedAi, isTrue);
      expect(parsed.title, 'Mua đồ Circle K');
      expect(parsed.amountMinor, 100000);
      expect(parsed.categoryId, 'cat_shopping');
      expect(parsed.walletId, 'w_cash');
      expect(parsed.note, 'Bánh bao, Trà sữa');
      expect(parsed.brandId, 'circle-k');
    });

    test('online AI parse falls back cleanly on HTTP error', () async {
      final mockClient = MockClient((_) async => http.Response('error', 500));
      final aiClient = MultiAiClient(
        slots: const [
          AiApiSlot(
            id: 'slot1',
            provider: AiProviderType.groq,
            apiKey: 'gsk_test_1234567890',
            model: 'openai/gpt-oss-120b',
            enabled: true,
          ),
        ],
        client: mockClient,
      );

      final parsed = await VoiceTransactionParser.parseOnline(
        rawTranscript: 'Đi circle K mua bánh bao hết 50k tiền mặt',
        categories: categories,
        wallets: wallets,
        learnedRules: const [],
        aiClient: aiClient,
        fallbackWalletPk: 'w_vcb',
      );

      expect(parsed.usedAi, isFalse);
      expect(parsed.amountMinor, 50000);
      expect(parsed.brandId, 'circle-k');
    });
  });

  group('VoiceOfflineSyncService', () {
    late FinanceDatabase db;

    setUp(() async {
      db = FinanceDatabase(NativeDatabase.memory());
      for (final c in categories) {
        await db.into(db.categories).insert(
              CategoriesCompanion.insert(
                categoryPk: Value(c.categoryPk),
                name: c.name,
                dateCreated: Value(c.dateCreated),
                order: c.order,
                income: Value(c.income),
              ),
            );
      }
      for (final w in wallets) {
        await db.into(db.wallets).insert(
              WalletsCompanion.insert(
                walletPk: Value(w.walletPk),
                name: w.name,
                dateCreated: Value(w.dateCreated),
                order: w.order,
                currency: Value(w.currency),
                decimals: Value(w.decimals),
                homePageWidgetDisplay: Value(w.homePageWidgetDisplay),
              ),
            );
      }
    });

    tearDown(() async {
      await db.close();
    });

    MultiAiClient buildSuccessClient() {
      return MultiAiClient(
        slots: const [
          AiApiSlot(
            id: 'slot1',
            provider: AiProviderType.groq,
            apiKey: 'gsk_test_1234567890',
            model: 'openai/gpt-oss-120b',
            enabled: true,
          ),
        ],
        client: MockClient((_) async {
          return http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {
                    'content': jsonEncode({
                      'kind': 'expense',
                      'title': 'Mua đồ Circle K',
                      'amount': 100000,
                      'category_name': 'Mua sắm',
                      'wallet_name': 'Tiền mặt',
                      'note': 'Bánh bao, Trà sữa',
                      'brand_query': 'Circle K',
                    }),
                  },
                }
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
    }

    test('manual mode (default OFF) upgrades pending row to source=voice',
        () async {
      final prefs = await SharedPreferences.getInstance();
      await VoiceModelManager.instance.setOfflineAutoApprove(false, prefs);

      final draft = await VoiceTransactionParser.parseLocal(
        rawTranscript: 'Đi circle K mua bánh bao trà sữa hết 100 nghìn tiền mặt',
        categories: categories,
        wallets: wallets,
        learnedRules: const [],
        fallbackWalletPk: 'w_cash',
      );
      await VoiceOfflineSyncService.saveOfflineDraft(db: db, parsed: draft);

      final synced = await VoiceOfflineSyncService.syncPendingIfOnline(
        db,
        prefs: prefs,
        aiClient: buildSuccessClient(),
        skipConnectivityCheck: true,
      );

      expect(synced, 1);
      final pending = await db.select(db.pendingTransactions).get();
      expect(pending.length, 1);
      expect(pending.first.status, 'pending');
      expect(pending.first.source, VoiceOfflineSyncService.sourceVoice);
      expect(pending.first.merchantOrTitle, 'Mua đồ Circle K');
      expect(
        BrandTagCodec.extractBrandIdFromNote(pending.first.sanitizedSnippet),
        'circle-k',
      );
      expect(
        BrandTagCodec.stripBrandTagFromNote(pending.first.sanitizedSnippet),
        'Bánh bao, Trà sữa',
      );
      expect(await db.select(db.transactions).get(), isEmpty);
    });

    test('auto-approve mode commits directly to Transactions', () async {
      final prefs = await SharedPreferences.getInstance();
      await VoiceModelManager.instance.setOfflineAutoApprove(true, prefs);

      final draft = await VoiceTransactionParser.parseLocal(
        rawTranscript: 'Đi circle K mua bánh bao trà sữa hết 100 nghìn tiền mặt',
        categories: categories,
        wallets: wallets,
        learnedRules: const [],
        fallbackWalletPk: 'w_cash',
      );
      await VoiceOfflineSyncService.saveOfflineDraft(db: db, parsed: draft);

      final synced = await VoiceOfflineSyncService.syncPendingIfOnline(
        db,
        prefs: prefs,
        aiClient: buildSuccessClient(),
        skipConnectivityCheck: true,
      );

      expect(synced, 1);
      final pending = await db.select(db.pendingTransactions).get();
      expect(pending.first.status, 'approved');
      final txs = await db.select(db.transactions).get();
      expect(txs.length, 1);
      expect(txs.first.name, 'Mua đồ Circle K');
      expect(txs.first.amount, -100000.0);
      expect(txs.first.walletFk, 'w_cash');
      expect(txs.first.categoryFk, 'cat_shopping');
    });
  });

  group('Tab Duyệt BrandTagCodec stripping', () {
    test('strips [brand:circle-k] cleanly for display', () {
      const raw = 'Bánh bao, Trà sữa [brand:circle-k]';
      expect(BrandTagCodec.extractBrandIdFromNote(raw), 'circle-k');
      expect(BrandTagCodec.stripBrandTagFromNote(raw), 'Bánh bao, Trà sữa');
      expect(
        BrandTagCodec.stripBrandTagFromNote(raw),
        isNot(contains('[brand:')),
      );
    });
  });

  group('VoiceBrandLearner phonetic matching & self-learning', () {
    test('recognizes Vietnamese phonetic "ghờ ét 25" as GS25 (0 tokens)',
        () async {
      final parsed = await VoiceTransactionParser.parseLocal(
        rawTranscript: 'tôi ra ghờ ét 25 mua bánh bao với hộp sữa hết 125k',
        categories: categories,
        wallets: wallets,
        learnedRules: const [],
        fallbackWalletPk: 'w_cash',
      );
      expect(parsed.brandId, 'gs25');
      expect(parsed.amountMinor, 125000);
      expect(parsed.title.toLowerCase(), contains('gs25'));
      expect(parsed.note.toLowerCase(), contains('bánh bao'));
    });

    test('recognizes STT output "G HAI MƯƠI LĂM" as GS25 (0 tokens)', () async {
      final parsed = await VoiceTransactionParser.parseLocal(
        rawTranscript: 'HÔM NAY TÔI RA G HAI MƯƠI LĂM MUA CÁI BÁNH BAO',
        categories: categories,
        wallets: wallets,
        learnedRules: const [],
        fallbackWalletPk: 'w_cash',
      );
      expect(parsed.brandId, 'gs25');
      expect(parsed.title.toLowerCase(), contains('gs25'));
    });

    test('recognizes phonetic "xơ cờ kây" as Circle K (0 tokens)', () async {
      final parsed = await VoiceTransactionParser.parseLocal(
        rawTranscript: 'tôi ghé xơ cờ kây mua trà sữa hết 50k',
        categories: categories,
        wallets: wallets,
        learnedRules: const [],
        fallbackWalletPk: 'w_cash',
      );
      expect(parsed.brandId, 'circle-k');
      expect(parsed.amountMinor, 50000);
    });

    test('self-learns spoken alias when user adds brand in title/note',
        () async {
      final learned = await VoiceBrandLearner.instance.learnFromCorrection(
        rawTranscript: 'tôi ra tiệm cô ba mua hộp sữa hết 40k',
        finalBrandId: null,
        finalTitle: 'Mua đồ GS25',
        finalNote: 'Hộp sữa',
        finalCategoryPk: 'cat_food',
      );
      expect(learned, isNotNull);
      expect(learned!.spokenKey, 'co ba');
      expect(learned.brandId, 'gs25');
      expect(learned.categoryPk, 'cat_food');

      // Subsequent voice input resolves locally with 0 tokens!
      final reparsed = await VoiceTransactionParser.parseLocal(
        rawTranscript: 'ra cô ba mua bánh mì hết 20k',
        categories: categories,
        wallets: wallets,
        learnedRules: const [],
        fallbackWalletPk: 'w_cash',
      );
      expect(reparsed.brandId, 'gs25');
      expect(reparsed.categoryId, 'cat_food');
      expect(reparsed.amountMinor, 20000);
    });

    test('compactPromptHint is only included in LLM prompt when local brand missing',
        () async {
      await VoiceBrandLearner.instance.learnFromCorrection(
        rawTranscript: 'tôi ra tiệm quen mua nước hết 25k',
        finalBrandId: 'highlands',
        finalTitle: 'Highlands Coffee',
        finalCategoryPk: 'cat_food',
      );

      final sentBodies = <String>[];
      final mockClient = MockClient((request) async {
        sentBodies.add(request.body);
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'kind': 'expense',
                    'title': 'Test',
                    'amount': 50000,
                    'category_name': 'Ăn uống',
                    'wallet_name': 'Tiền mặt',
                    'note': '',
                    'brand_query': '',
                  }),
                },
              }
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });
      final aiClient = MultiAiClient(
        slots: const [
          AiApiSlot(
            id: 'slot1',
            provider: AiProviderType.groq,
            apiKey: 'gsk_test_1234567890',
            model: 'openai/gpt-oss-120b',
            enabled: true,
          ),
        ],
        client: mockClient,
      );

      // Case 1: local brand matched -> no LearnedBrands line sent (0 extra tokens)
      await VoiceTransactionParser.parseOnline(
        rawTranscript: 'ra ghờ ét 25 mua nước hết 20k',
        categories: categories,
        wallets: wallets,
        learnedRules: const [],
        aiClient: aiClient,
      );
      expect(sentBodies.last, isNot(contains('LearnedBrands')));

      // Case 2: local brand missing -> compact LearnedBrands hint included
      await VoiceTransactionParser.parseOnline(
        rawTranscript: 'mua cà phê đá hết 30k',
        categories: categories,
        wallets: wallets,
        learnedRules: const [],
        aiClient: aiClient,
      );
      expect(sentBodies.last, contains('LearnedBrands: quen=>Highlands Coffee'));
    });
  });
}
