import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:budget/colors.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/ai/groq_config.dart';
import 'package:budget/v2_core/ai/groq_import_assistant.dart';
import 'package:budget/v2_data/import/import_models.dart';
import 'package:budget/v2_data/import/pdf_text_extractor.dart';
import 'package:budget/v2_data/import/smart_import_executor.dart';
import 'package:budget/v2_data/import/smart_import_parser.dart';
import 'package:budget/v2_features/import/smart_import_preview_sheet.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_localization_helper.dart';

void main() {
  setUpAll(() async {
    await loadViTranslationsForTest();
    appStateSettings = {
      'iOSEmulate': false,
      'outlinedIcons': false,
      'increaseTextContrast': false,
      'materialYou': false,
      'accentSystemColor': false,
      'batterySaver': false,
      'font': 'Inter',
      'selectedWalletPk': '0',
      'incognitoKeyboard': false,
      'appAnimations': 0,
      'disableShadows': false,
    };
  });

  List<TransactionCategory> sampleCategories() {
    final now = DateTime(2026, 12, 1);
    return [
      TransactionCategory(
        categoryPk: '1',
        name: 'Ăn uống',
        iconName: 'cutlery.png',
        dateCreated: now,
        order: 0,
        income: false,
      ),
      TransactionCategory(
        categoryPk: '2',
        name: 'Tạp hóa & Đi chợ',
        iconName: 'groceries.png',
        dateCreated: now,
        order: 1,
        income: false,
      ),
      TransactionCategory(
        categoryPk: '3',
        name: 'Mua sắm',
        iconName: 'shopping.png',
        dateCreated: now,
        order: 2,
        income: false,
      ),
      TransactionCategory(
        categoryPk: '4',
        name: 'Di chuyển',
        iconName: 'tram.png',
        dateCreated: now,
        order: 3,
        income: false,
      ),
      TransactionCategory(
        categoryPk: '6',
        name: 'Hóa đơn & Phí',
        iconName: 'bills.png',
        dateCreated: now,
        order: 4,
        income: false,
      ),
      TransactionCategory(
        categoryPk: '11',
        name: 'Thu nhập',
        iconName: 'coin.png',
        dateCreated: now,
        order: 5,
        income: true,
      ),
    ];
  }

  group('GroqConfig & Smart Amount/Date Parsing', () {
    test('GroqConfig resolves, masks, clears, and redacts gsk keys safely',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      const fakeKey = 'gsk_fake_test_key_1234567890abcd';
      await GroqConfig.saveCustomApiKey(prefs, fakeKey);
      expect(GroqConfig.resolveApiKey(prefs), fakeKey);
      expect(GroqConfig.hasApiKey(prefs), isTrue);
      expect(GroqConfig.maskApiKey(fakeKey), 'gsk_••••abcd');

      final redacted =
          GroqConfig.redactSecrets('Auth failed with Bearer $fakeKey', fakeKey);
      expect(redacted.contains(fakeKey), isFalse);
      expect(redacted, contains('gsk_***REDACTED***'));

      await GroqConfig.setAiEnabled(prefs, false);
      expect(GroqConfig.isAiEnabled(prefs), isFalse);

      await GroqConfig.saveCustomApiKey(prefs, '');
      expect(GroqConfig.resolveApiKey(prefs), isEmpty);
      expect(GroqConfig.hasApiKey(prefs), isFalse);
    });

    test('parseAmountSmart & parseDateSmart handle Vietnamese and international formats',
        () {
      expect(SmartImportParser.parseAmountSmart('-50.000 ₫'), -50000);
      expect(SmartImportParser.parseAmountSmart('1.250.000 VNĐ'), 1250000);
      expect(SmartImportParser.parseAmountSmart('(150.000)'), -150000);
      expect(SmartImportParser.parseAmountSmart('-50k'), -50000);
      expect(SmartImportParser.parseAmountSmart('1.5tr'), 1500000);
      expect(SmartImportParser.parseAmountSmart('1tr5'), 1500000);
      expect(SmartImportParser.parseAmountSmart(r'$12.50'), 12.5);
      expect(SmartImportParser.parseAmountSmart('1,250.75 USD'), 1250.75);
      expect(SmartImportParser.parseAmountSmart('300.000 DR'), -300000);
      expect(SmartImportParser.parseAmountSmart('300.000 CR'), 300000);

      final d1 = SmartImportParser.parseDateSmart('17/12/2026 14:30');
      expect(d1, DateTime(2026, 12, 17, 14, 30, 0));
      final d2 = SmartImportParser.parseDateSmart('2026-12-05');
      expect(d2, DateTime(2026, 12, 5));
      final d3 = SmartImportParser.parseDateSmart('17-12-2026');
      expect(d3, DateTime(2026, 12, 17));
      // Excel serial for 2024-12-17 (45643)
      final d4 = SmartImportParser.parseDateSmart('45643');
      expect(d4?.year, 2024);
    });
  });

  group('Multi-Entity CSV Parsing & Category Classification', () {
    test(
        'Parses semicolon CSV with wallets, goals, borrowed/lent loans, and auto-categorizes from notes',
        () {
      const csv = '''
Date;Amount;Category;Title;Note;Account;Type;Objective;Target;Current;EndDate
17/12/2026;15000000;;;Số dư mở đầu;Vietcombank;wallet;;;;
17/12/2026;-55000;;Highlands Coffee;Mua cà phê sáng cùng team;Vietcombank;;;;;
17/12/2026;-120000;;;Đổ xăng Petrolimex cầu vượt;Tiền mặt;;;;;
17/12/2026;-450000;Shopping;Áo khoác Uniqlo;Sale cuối năm;Vietcombank;;;;;
17/12/2026;-820000;;Hóa đơn tháng 12;Thanh toán tiền điện EVN;Vietcombank;;;;;
16/12/2026;25000000;;;Trả lương tháng 12;Vietcombank;;;;;
15/12/2026;5000000;;Mua MacBook Pro;Tiết kiệm mục tiêu nâng cấp máy;Vietcombank;goal;Mua MacBook Pro;45000000;;30/06/2027
14/12/2026;3000000;;Anh Nam;Đang nợ tiền sửa xe;Tiền mặt;debt;;;;
13/12/2026;-1500000;;Minh bạn học;Cho vay đóng học phí;Vietcombank;TransactionSpecialType.credit;;;;
''';

      final associatedTitles = [
        TransactionAssociatedTitle(
          associatedTitlePk: 'at1',
          categoryFk: '1',
          title: 'Highlands Coffee',
          dateCreated: DateTime(2026, 12, 1),
          order: 0,
          isExactMatch: false,
        ),
      ];

      final bundle = SmartImportParser.parseCsvString(
        csvString: csv,
        sourceLabel: 'sample.csv',
        existingCategories: sampleCategories(),
        existingWallets: const [],
        associatedTitles: associatedTitles,
      );

      expect(bundle.wallets.map((w) => w.name).toList(),
          containsAll(['Vietcombank', 'Tiền mặt']));
      final vcb =
          bundle.wallets.firstWhere((w) => w.name == 'Vietcombank');
      expect(vcb.initialBalance, 15000000);

      expect(bundle.goals.length, 1);
      expect(bundle.goals.first.name, 'Mua MacBook Pro');
      expect(bundle.goals.first.targetAmount, 45000000);
      expect(bundle.goals.first.currentAmount, 5000000);
      expect(bundle.goals.first.endDate, DateTime(2027, 6, 30));

      expect(bundle.loans.length, 2);
      final debtLoan = bundle.loans.firstWhere((l) => !l.isLent);
      expect(debtLoan.name, 'Anh Nam');
      expect(debtLoan.principalAmount, 3000000);
      expect(debtLoan.asLongTermObjective, isTrue);

      final creditLoan = bundle.loans.firstWhere((l) => l.isLent);
      expect(creditLoan.name, 'Minh bạn học');
      expect(creditLoan.principalAmount, 1500000);
      expect(creditLoan.asLongTermObjective, isFalse);

      expect(bundle.transactions.length, 5);
      final coffeeTx =
          bundle.transactions.firstWhere((t) => t.title.contains('Highlands'));
      expect(coffeeTx.categoryName, 'Ăn uống');
      expect(coffeeTx.categoryOrigin, CategoryMatchOrigin.userLearned);

      final gasTx =
          bundle.transactions.firstWhere((t) => t.note.contains('Petrolimex'));
      expect(gasTx.categoryName, 'Di chuyển');
      expect(gasTx.categoryOrigin, CategoryMatchOrigin.localKeyword);

      final uniqloTx =
          bundle.transactions.firstWhere((t) => t.title.contains('Uniqlo'));
      expect(uniqloTx.categoryName, 'Mua sắm');
      expect(uniqloTx.categoryOrigin, CategoryMatchOrigin.fileAlias);

      final evnTx =
          bundle.transactions.firstWhere((t) => t.note.contains('EVN'));
      expect(evnTx.categoryName, 'Hóa đơn & Phí');

      final salaryTx =
          bundle.transactions.firstWhere((t) => t.signedAmount > 0);
      expect(salaryTx.categoryName, 'Thu nhập');
    });
  });

  group('Pure-Dart PDF Extractor & Hybrid Groq AI', () {
    Uint8List buildTestPdfBytes({
      required String contentStream,
      String? toUnicodeCmap,
      bool compressContent = true,
    }) {
      final objects = <String>[];
      objects.add('1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');
      objects.add('2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n');

      final fontBlock = toUnicodeCmap != null
          ? '<< /Font << /F1 5 0 R >> >>'
          : '<< /Font << >> >>';
      objects.add(
          '3 0 obj\n<< /Type /Page /Parent 2 0 R /Resources $fontBlock /Contents 4 0 R >>\nendobj\n');

      final rawContentBytes = latin1.encode(contentStream);
      final streamPayload = compressContent
          ? const ZLibEncoder().encode(rawContentBytes)
          : rawContentBytes;
      final filterStr = compressContent ? '/Filter /FlateDecode ' : '';
      objects.add(
          '4 0 obj\n<< $filterStr/Length ${streamPayload.length} >>\nstream\n${latin1.decode(streamPayload)}\nendstream\nendobj\n');

      if (toUnicodeCmap != null) {
        objects.add(
            '5 0 obj\n<< /Type /Font /Subtype /Type0 /ToUnicode 6 0 R >>\nendobj\n');
        final cmapBytes = latin1.encode(toUnicodeCmap);
        final compressedCmap = const ZLibEncoder().encode(cmapBytes);
        objects.add(
            '6 0 obj\n<< /Filter /FlateDecode /Length ${compressedCmap.length} >>\nstream\n${latin1.decode(compressedCmap)}\nendstream\nendobj\n');
      }

      final buf = StringBuffer('%PDF-1.4\n');
      for (final o in objects) {
        buf.write(o);
      }
      buf.write('%%EOF');
      return Uint8List.fromList(latin1.encode(buf.toString()));
    }

    String encodeToUnicodeUtf16Hex(String text) {
      final sb = StringBuffer();
      for (final unit in text.codeUnits) {
        sb.write(unit.toRadixString(16).padLeft(4, '0'));
      }
      return sb.toString();
    }

    test(
        'Extracts FlateDecode + Vietnamese ToUnicode CMap tabular bank statement and ignores trailing balance',
        () {
      // Map CIDs 0x0001..0x0003 via /ToUnicode CMap to full Vietnamese phrases
      final phoHex = encodeToUnicodeUtf16Hex('Ăn trưa Phở Thìn');
      final salHex = encodeToUnicodeUtf16Hex('Lương tháng 12');
      final cmap = '''
/CIDInit /ProcSet findresource begin
12 dict begin
beginbfchar
<0001> <$phoHex>
<0002> <$salHex>
endbfchar
end
''';

      const content = '''
BT
/F1 11 Tf
1 0 0 1 40 760 Tm (Sao ke tai khoan Vietcombank) Tj
1 0 0 1 40 730 Tm (15/12/2026) Tj
1 0 0 1 140 730 Tm <0001> Tj
1 0 0 1 340 730 Tm (-65.000) Tj
1 0 0 1 440 730 Tm (12.000.000) Tj
1 0 0 1 40 705 Tm (16/12/2026) Tj
1 0 0 1 140 705 Tm <0002> Tj
1 0 0 1 340 705 Tm (25.000.000) Tj
1 0 0 1 440 705 Tm (37.065.000) Tj
ET
''';

      final pdfBytes = buildTestPdfBytes(
        contentStream: content,
        toUnicodeCmap: cmap,
        compressContent: true,
      );

      final extracted = PdfTextExtractor.extract(pdfBytes);
      expect(extracted.fullText, contains('Ăn trưa Phở Thìn'));
      expect(extracted.fullText, contains('Lương tháng 12'));

      final bundle = SmartImportParser.parsePdfBytes(
        pdfBytes: pdfBytes,
        fileName: 'sao_ke_vcb.pdf',
        existingCategories: sampleCategories(),
        existingWallets: const [],
      );

      expect(bundle.wallets.first.name, 'Vietcombank');
      expect(bundle.transactions.length, 2);
      expect(bundle.transactions[0].signedAmount, -65000);
      expect(bundle.transactions[0].categoryName, 'Ăn uống');
      expect(bundle.transactions[1].signedAmount, 25000000);
      expect(bundle.transactions[1].categoryName, 'Thu nhập');
    });

    test(
        'Groq AI enriches only ambiguous rows, promotes goals/loans, recovers unstructured PDF, and falls back gracefully on 429',
        () async {
      final capturedRequests = <Map<String, dynamic>>[];

      final mockClient = MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        capturedRequests.add(body);
        final userMsg =
            jsonDecode((body['messages'] as List)[1]['content'] as String)
                as Map<String, dynamic>;

        if (userMsg.containsKey('documentText')) {
          return http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {
                    'content': jsonEncode({
                      'wallets': [
                        {'name': 'Techcombank', 'currency': 'vnd', 'initialBalance': 8000000}
                      ],
                      'goals': [
                        {
                          'name': 'Quỹ du lịch Đà Lạt',
                          'targetAmount': 12000000,
                          'currentAmount': 3000000,
                          'isSavings': true,
                          'wallet': 'Techcombank'
                        }
                      ],
                      'loans': [
                        {
                          'name': 'Chị Lan',
                          'isLent': false,
                          'principalAmount': 2500000,
                          'date': '2026-12-10',
                          'wallet': 'Techcombank',
                          'note': 'Mượn tạm cuối tháng trả'
                        }
                      ],
                      'transactions': [
                        {
                          'date': '2026-12-12',
                          'amount': -185000,
                          'title': 'Cắt tóc & Gội đầu',
                          'note': 'Tiệm tóc quận 3',
                          'category': 'Sức khỏe & Làm đẹp',
                          'wallet': 'Techcombank'
                        }
                      ]
                    }),
                  }
                }
              ]
            }),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }

        final sentItems = userMsg['items'] as List;
        final responseItems = sentItems.map((raw) {
          final item = raw as Map<String, dynamic>;
          final note = '${item['title']} ${item['note']}'.toLowerCase();
          if (note.contains('mua xe')) {
            return {
              'id': item['id'],
              'kind': 'goal',
              'category': 'Mục tiêu',
              'counterparty': 'Mua xe máy mới',
              'confidence': 0.92,
            };
          }
          if (note.contains('hùng mượn')) {
            return {
              'id': item['id'],
              'kind': 'loan_lent',
              'category': 'Cho vay',
              'counterparty': 'Anh Hùng',
              'confidence': 0.94,
            };
          }
          return {
            'id': item['id'],
            'kind': 'transaction',
            'category': 'Ăn uống',
            'cleanTitle': 'Cơm trưa văn phòng',
            'confidence': 0.89,
          };
        }).toList();

        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({'items': responseItems}),
                }
              }
            ]
          }),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      });

      const csv = '''
Date,Amount,Category,Title,Note,Account
17/12/2026,-45000,,Highlands Coffee,Highlands Coffee gần công ty,Vietcombank
17/12/2026,-65000,,CK NGUYEN VAN A,Thanh toan don hang trua 12h,Vietcombank
16/12/2026,-2000000,,Chuyển khoản quỹ,Góp quỹ mua xe máy,Vietcombank
15/12/2026,-1000000,,Chuyển Hùng,Cho Hùng mượn gấp tuần sau trả,Vietcombank
''';

      final assistant = GroqImportAssistant(
        apiKey: 'gsk_fake_key_9999999',
        client: mockClient,
      );

      final enriched = await SmartImportParser.analyzeBytes(
        bytes: Uint8List.fromList(utf8.encode(csv)),
        fileName: 'ambiguous.csv',
        sourceKind: ImportSourceKind.csv,
        existingCategories: sampleCategories(),
        existingWallets: const [],
        groqAssistant: assistant,
        enableAi: true,
      );

      // Verify Highlands Coffee was classified locally and NOT sent to Groq
      expect(capturedRequests.length, 1);
      final userJson = jsonDecode(
              (capturedRequests.first['messages'] as List)[1]['content']
                  as String)
          as Map<String, dynamic>;
      final sentTitles =
          (userJson['items'] as List).map((e) => e['title']).toList();
      expect(sentTitles, isNot(contains('Highlands Coffee')));
      expect(sentTitles, contains('CK NGUYEN VAN A'));

      expect(enriched.aiAttempted, isTrue);
      expect(enriched.goals.any((g) => g.name == 'Mua xe máy mới'), isTrue);
      expect(
          enriched.loans
              .any((l) => l.name == 'Anh Hùng' && l.isLent == true),
          isTrue);
      final ckTx = enriched.transactions
          .firstWhere((t) => t.note.contains('Thanh toan don hang'));
      expect(ckTx.categoryName, 'Ăn uống');
      expect(ckTx.categoryOrigin, CategoryMatchOrigin.groqAi);

      // Narrative PDF fallback to Groq extractor
      final narrativePdf = buildTestPdfBytes(
        contentStream: '''
BT
/F1 12 Tf
1 0 0 1 40 740 Tm (Tong ket tai chinh ca nhan Techcombank thang 12) Tj
1 0 0 1 40 715 Tm (So du Techcombank hien tai la 8 trieu dong. Muc tieu Da Lat 12 trieu.) Tj
ET
''',
        compressContent: false,
      );

      final pdfBundle = await SmartImportParser.analyzeBytes(
        bytes: narrativePdf,
        fileName: 'notes.pdf',
        sourceKind: ImportSourceKind.pdf,
        existingCategories: sampleCategories(),
        existingWallets: const [],
        groqAssistant: assistant,
        enableAi: true,
      );
      expect(pdfBundle.wallets.any((w) => w.name == 'Techcombank'), isTrue);
      expect(pdfBundle.goals.any((g) => g.name == 'Quỹ du lịch Đà Lạt'), isTrue);
      expect(pdfBundle.loans.any((l) => l.name == 'Chị Lan' && !l.isLent), isTrue);
      expect(pdfBundle.transactions.length, 1);

      // Failing Groq client (429) must NOT break Stage 1 & must redact key
      const leakKey = 'gsk_fake_leak_check_0001';
      final failingClient = MockClient(
        (_) async => http.Response('Rate limit for key $leakKey', 429),
      );
      final fallbackBundle = await SmartImportParser.analyzeBytes(
        bytes: Uint8List.fromList(utf8.encode(csv)),
        fileName: 'ambiguous.csv',
        sourceKind: ImportSourceKind.csv,
        existingCategories: sampleCategories(),
        existingWallets: const [],
        groqAssistant: GroqImportAssistant(apiKey: leakKey, client: failingClient),
        enableAi: true,
      );
      expect(fallbackBundle.transactions.length, greaterThanOrEqualTo(3));
      expect(fallbackBundle.aiWarning, isNotNull);
      expect(fallbackBundle.aiWarning!.contains(leakKey), isFalse);
    });
  });

  group('End-to-End SmartImportExecutor DB Persistence', () {
    late FinanceDatabase db;

    setUp(() async {
      db = FinanceDatabase(NativeDatabase.memory());
      for (final cat in sampleCategories()) {
        await db.createOrUpdateCategory(
          cat,
          insert: true,
          updateSharedEntry: false,
        );
      }
    });

    tearDown(() async {
      await db.close();
    });

    test(
        'Persists wallets with opening balance, goals, borrowed/lent loans, categories, transactions, and associated titles',
        () async {
      final now = DateTime(2026, 12, 17, 10, 0);
      final bundle = SmartImportBundle(
        sourceKind: ImportSourceKind.csv,
        sourceLabel: 'full_test.csv',
        wallets: [
          ImportedWalletDraft(
            name: 'TPBank',
            currency: 'vnd',
            initialBalance: 10000000,
          ),
          ImportedWalletDraft(
            name: 'Ví Bị Bỏ Chọn',
            currency: 'vnd',
            initialBalance: 500000,
            selected: false,
          ),
        ],
        goals: [
          ImportedGoalDraft(
            name: 'Quỹ khẩn cấp',
            targetAmount: 50000000,
            currentAmount: 5000000,
            isSavingsGoal: true,
            dateCreated: now,
            walletName: 'TPBank',
          ),
        ],
        loans: [
          ImportedLoanDraft(
            name: 'Nợ chị Hoa',
            isLent: false,
            principalAmount: 4000000,
            settledAmount: 1000000,
            dateCreated: now,
            walletName: 'TPBank',
            asLongTermObjective: true,
          ),
          ImportedLoanDraft(
            name: 'Cho Tuấn mượn',
            isLent: true,
            principalAmount: 1200000,
            dateCreated: now,
            walletName: 'TPBank',
            asLongTermObjective: false,
          ),
        ],
        transactions: [
          ImportedTransactionDraft(
            rowIndex: 2,
            date: now,
            signedAmount: -45000,
            title: 'Phúc Long Trà Sữa',
            note: 'Trà đào cam sả',
            categoryName: 'Ăn uống',
            subCategoryName: 'Trà sữa',
            matchedCategoryPk: '1',
            categoryOrigin: CategoryMatchOrigin.localKeyword,
            confidence: 0.9,
            walletName: 'TPBank',
          ),
          ImportedTransactionDraft(
            rowIndex: 3,
            date: now,
            signedAmount: -30000,
            title: 'Gửi xe tòa nhà',
            categoryName: 'Di chuyển',
            matchedCategoryPk: '4',
            categoryOrigin: CategoryMatchOrigin.localKeyword,
            confidence: 0.9,
            walletName: 'Ví Bị Bỏ Chọn',
          ),
        ],
      );

      final summary = await SmartImportExecutor.execute(
        db: db,
        bundle: bundle,
        fallbackWalletPk: 'TPBank_missing_fallback',
      );

      expect(summary.errors, isEmpty);
      expect(summary.walletsCreated, 1);
      expect(summary.goalsCreated, 1);
      expect(summary.loansCreated, 2);

      final wallets = await db.getAllWallets();
      expect(wallets.length, 1);
      final tpb = wallets.first;
      expect(tpb.name, 'TPBank');

      final goals =
          await db.getAllObjectives(objectiveType: ObjectiveType.goal);
      expect(goals.length, 1);
      expect(goals.first.amount, 50000000);
      expect(goals.first.income, isTrue);

      final loans =
          await db.getAllObjectives(objectiveType: ObjectiveType.loan);
      expect(loans.length, 1);
      expect(loans.first.name, 'Nợ chị Hoa');
      expect(loans.first.income, isFalse);

      final txns = await db.select(db.transactions).get();
      // 1 opening balance + 1 goal progress + 2 loan (principal + settled) + 1 one-time credit + 2 batch txns = 7
      expect(txns.length, 7);
      expect(txns.any((t) => t.objectiveFk == goals.first.objectivePk && t.amount == 5000000), isTrue);
      expect(txns.any((t) => t.objectiveLoanFk == loans.first.objectivePk && t.amount == 4000000), isTrue);
      expect(txns.any((t) => t.objectiveLoanFk == loans.first.objectivePk && t.amount == -1000000), isTrue);
      expect(txns.any((t) => t.type == TransactionSpecialType.credit && t.amount == -1200000), isTrue);

      final teaTx = txns.firstWhere((t) => t.name == 'Phúc Long Trà Sữa');
      expect(teaTx.subCategoryFk, isNotNull);

      final titles = await db.getAllAssociatedTitles();
      expect(titles.any((t) => t.title == 'Phúc Long Trà Sữa'), isTrue);
    });
  });

  group('Responsive UI Overflow Regression (320x700 & 360x780)', () {
    testWidgets(
        'SmartImportPreviewSheet and GroqAiSettingsSheet render with zero overflow at 320x700 and 360x780',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        GroqConfig.prefAiImportEnabled: true,
        GroqConfig.prefApiKey: 'gsk_fake_ui_key_9988',
      });
      final prefs = await SharedPreferences.getInstance();

      final bundle = SmartImportBundle(
        sourceKind: ImportSourceKind.pdf,
        sourceLabel: 'Sao_ke_Vietcombank_thang_12_2026_full_export.pdf',
        aiAttempted: true,
        aiEnhancedCount: 3,
        wallets: [
          ImportedWalletDraft(
            name: 'Ngân hàng Vietcombank Tài khoản Chính',
            currency: 'vnd',
            initialBalance: 125500000,
          ),
        ],
        goals: [
          ImportedGoalDraft(
            name: 'Quỹ tiết kiệm mua nhà và sửa chữa nội thất',
            targetAmount: 850000000,
            currentAmount: 145000000,
            isSavingsGoal: true,
            dateCreated: DateTime(2026, 12, 17),
            walletName: 'Ngân hàng Vietcombank Tài khoản Chính',
            enhancedByAi: true,
          ),
        ],
        loans: [
          ImportedLoanDraft(
            name: 'Khoản cho anh Nguyễn Văn Minh mượn dài hạn',
            isLent: true,
            principalAmount: 25000000,
            dateCreated: DateTime(2026, 12, 10),
            walletName: 'Ngân hàng Vietcombank Tài khoản Chính',
            enhancedByAi: true,
          ),
          ImportedLoanDraft(
            name: 'Khoản đang nợ thẻ tín dụng VPBank',
            isLent: false,
            principalAmount: 9500000,
            dateCreated: DateTime(2026, 12, 12),
            walletName: 'Ngân hàng Vietcombank Tài khoản Chính',
          ),
        ],
        transactions: [
          ImportedTransactionDraft(
            rowIndex: 1,
            date: DateTime(2026, 12, 16),
            signedAmount: -1485000,
            title: 'Highlands Coffee & Đặt tiệc tất niên phòng kỹ thuật',
            note: 'MBVCB.123456.THANH TOAN TIEC CUOI NAM',
            categoryName: 'Ăn uống',
            subCategoryName: 'Nhà hàng',
            categoryOrigin: CategoryMatchOrigin.groqAi,
            confidence: 0.91,
            walletName: 'Ngân hàng Vietcombank Tài khoản Chính',
          ),
        ],
      );

      final baseTheme = ThemeData.light(useMaterial3: true).copyWith(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF96BEF4)),
      );
      final theme = baseTheme.copyWith(
        extensions: [
          getAppColors(
            brightness: Brightness.light,
            themeData: baseTheme,
            accentColor: const Color(0xFF96BEF4),
          ),
        ],
      );

      for (final size in const [Size(320, 700), Size(360, 780)]) {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey(size),
            theme: theme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    SmartImportPreviewSheet(
                      bundle: bundle,
                      prefs: prefs,
                      allowDatabaseCategoryPicker: false,
                      onExecute: (_) async =>
                          const SmartImportExecutionSummary(
                        walletsCreated: 1,
                        goalsCreated: 1,
                        loansCreated: 2,
                        transactionsInserted: 1,
                      ),
                    ),
                    const SizedBox(height: 16),
                    GroqAiSettingsSheet(prefs: prefs),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Xem Trước'), findsOneWidget);
        expect(find.text('Đang cho nợ • AI'), findsOneWidget);
        expect(find.text('Đang nợ'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
