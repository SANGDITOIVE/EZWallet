import 'dart:convert';
import 'dart:typed_data';

import 'package:budget/v2_core/ai/ai_notification_reviewer.dart';
import 'package:budget/v2_core/ai/ai_provider_config.dart';
import 'package:budget/v2_core/ai/ai_receipt_scanner.dart';
import 'package:budget/v2_core/ai/groq_config.dart';
import 'package:budget/v2_core/ai/multi_ai_client.dart';
import 'package:budget/v2_core/widgets/image_generation_effect.dart';
import 'package:budget/v2_features/receipt_ocr/receipt_ocr_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AiProviderConfig (max 3 multi-provider slots)', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('enforces maximum of 3 slots across different AI providers', () async {
      final prefs = await SharedPreferences.getInstance();
      final ok1 = await AiProviderConfig.upsertSlot(
        prefs,
        const AiApiSlot(
          id: 's1',
          provider: AiProviderType.groq,
          apiKey: 'gsk_test_key_11111111',
        ),
      );
      final ok2 = await AiProviderConfig.upsertSlot(
        prefs,
        const AiApiSlot(
          id: 's2',
          provider: AiProviderType.gemini,
          apiKey: 'AIzaTestKey222222222',
        ),
      );
      final ok3 = await AiProviderConfig.upsertSlot(
        prefs,
        const AiApiSlot(
          id: 's3',
          provider: AiProviderType.openai,
          apiKey: 'sk-test-key-33333333',
        ),
      );
      final ok4 = await AiProviderConfig.upsertSlot(
        prefs,
        const AiApiSlot(
          id: 's4',
          provider: AiProviderType.anthropic,
          apiKey: 'sk-ant-test-key-44444444',
        ),
      );

      expect(ok1, isTrue);
      expect(ok2, isTrue);
      expect(ok3, isTrue);
      expect(ok4, isFalse);

      final loaded = AiProviderConfig.loadSlots(prefs);
      expect(loaded.length, 3);
      expect(
        loaded.map((e) => e.provider).toList(),
        [AiProviderType.groq, AiProviderType.gemini, AiProviderType.openai],
      );
    });

    test('migrates legacy single Groq key automatically', () async {
      SharedPreferences.setMockInitialValues({
        GroqConfig.prefApiKey: 'gsk_legacy_1234567890',
        GroqConfig.prefKeyCleared: false,
      });
      final prefs = await SharedPreferences.getInstance();
      final slots = AiProviderConfig.loadSlots(prefs);
      expect(slots.length, 1);
      expect(slots.first.provider, AiProviderType.groq);
      expect(slots.first.apiKey, 'gsk_legacy_1234567890');
    });

    test('guesses provider from API key prefix and redacts secrets', () {
      expect(AiProviderConfig.guessProviderFromKey('gsk_abc'),
          AiProviderType.groq);
      expect(AiProviderConfig.guessProviderFromKey('AIzaSyABC'),
          AiProviderType.gemini);
      expect(AiProviderConfig.guessProviderFromKey('sk-ant-xyz'),
          AiProviderType.anthropic);
      expect(AiProviderConfig.guessProviderFromKey('sk-or-v1-xyz'),
          AiProviderType.openrouter);
      expect(AiProviderConfig.guessProviderFromKey('sk-proj-xyz'),
          AiProviderType.openai);

      final redacted = AiProviderConfig.redactSecrets(
        'err gsk_1234567890ab AIzaSySecretKey123 sk-ant-secret999999',
      );
      expect(redacted.contains('1234567890ab'), isFalse);
      expect(redacted.contains('AIzaSySecretKey123'), isFalse);
      expect(redacted.contains('secret999999'), isFalse);
    });
  });

  group('MultiAiClient JSON decoding & failover', () {
    test('decodeJsonObject extracts JSON from markdown fence & prose', () {
      final parsed = MultiAiClient.decodeJsonObject(
        'Here is the output:\n```json\n{"ok":true,"amount":55000}\n```\nDone.',
      );
      expect(parsed['ok'], isTrue);
      expect(parsed['amount'], 55000);
    });

    test('fails over from slot 1 to slot 2 on HTTP 429', () async {
      var calls = 0;
      final mockHttp = MockClient((req) async {
        calls++;
        if (req.url.host.contains('groq.com')) {
          return http.Response('{"error":"rate limit"}', 429);
        }
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': '{"winner":"gemini"}'}
                  ]
                }
              }
            ]
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final client = MultiAiClient(
        client: mockHttp,
        slots: const [
          AiApiSlot(
            id: 's1',
            provider: AiProviderType.groq,
            apiKey: 'gsk_1111111111',
          ),
          AiApiSlot(
            id: 's2',
            provider: AiProviderType.gemini,
            apiKey: 'AIza2222222222',
          ),
        ],
      );

      final res = await client.postJsonCompletion(
        systemPrompt: 'sys',
        userPrompt: 'usr',
      );
      expect(calls, greaterThanOrEqualTo(2));
      expect(res.usedFallback, isTrue);
      expect(res.provider, AiProviderType.gemini);
      expect(res.json['winner'], 'gemini');
    });
  });

  group('AiReceiptScanner (80% AI, transfer & shopping bills)', () {
    test('recognizes bank transfer bill income via AI vision', () async {
      final mockHttp = MockClient((req) async {
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {
                      'text': jsonEncode({
                        'documentType': 'transfer_bill',
                        'direction': 'income',
                        'amount': 250000,
                        'title': 'Nguyễn Văn A',
                        'note': 'VCB • Trả tiền ăn trưa',
                        'occurredAt': '2026-12-19T11:30:00',
                        'category': 'Thu nhập khác',
                        'confidence': 0.94,
                      }),
                    }
                  ]
                }
              }
            ]
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final scanner = AiReceiptScanner(
        aiClient: MultiAiClient(
          client: mockHttp,
          slots: const [
            AiApiSlot(
              id: 'gem',
              provider: AiProviderType.gemini,
              apiKey: 'AIza_test_key',
            ),
          ],
        ),
      );

      final result = await scanner.scan(
        imagePath: 'transfer.jpg',
        preloadedImageBytes: Uint8List.fromList([1, 2, 3, 4]),
        localOcrRaw: const ReceiptOcrRawResult(
          fullText: 'Giao dich thanh cong +250,000 VND',
          lines: [
            ReceiptOcrLine(
              text: 'Giao dich thanh cong +250,000 VND',
              normalizedY: 0.3,
            )
          ],
        ),
      );

      expect(result.usedAi, isTrue);
      expect(result.documentKind, ReceiptDocumentKind.transferBill);
      expect(result.direction, 'income');
      expect(result.parsed.amountMinor, 250000);
      expect(result.parsed.merchantOrTitle, 'Nguyễn Văn A');
      expect(result.suggestedCategoryHint, 'Thu nhập khác');
    });

    test('recognizes shopping receipt expense and falls back safely on error',
        () async {
      final mockHttp = MockClient((_) async => http.Response('fail', 500));
      final scanner = AiReceiptScanner(
        aiClient: MultiAiClient(
          client: mockHttp,
          slots: const [
            AiApiSlot(
              id: 'groq',
              provider: AiProviderType.groq,
              apiKey: 'gsk_test_key',
            ),
          ],
        ),
      );

      final result = await scanner.scan(
        imagePath: 'receipt.jpg',
        localOcrRaw: const ReceiptOcrRawResult(
          fullText: 'HIGHLANDS COFFEE\nTong thanh toan: 65,000 d',
          lines: [
            ReceiptOcrLine(text: 'HIGHLANDS COFFEE', normalizedY: 0.1),
            ReceiptOcrLine(text: 'Tong thanh toan: 65,000 d', normalizedY: 0.8),
          ],
        ),
      );

      expect(result.usedAi, isFalse);
      expect(result.documentKind, ReceiptDocumentKind.shoppingReceipt);
      expect(result.direction, 'expense');
      expect(result.parsed.amountMinor, 65000);
    });
  });

  group('AiNotificationReviewer (15% final-stage audit)', () {
    test('accepts valid corrections and rejects hallucinated amounts',
        () async {
      final mockHttp = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {
                  'content': jsonEncode({
                    'items': [
                      {
                        'id': 'n1',
                        'shouldIgnore': false,
                        'title': 'Highlands Coffee',
                        'amount': 55000,
                        'direction': 'expense',
                        'note': 'Thanh toán QR tại Highlands Coffee',
                        'category': 'Cà phê',
                        'confidence': 0.96,
                      },
                      {
                        'id': 'n2',
                        'shouldIgnore': false,
                        'title': 'Shopee',
                        'amount': 999999, // hallucinated — not in source text!
                        'direction': 'expense',
                        'note': 'Mua hàng Shopee',
                        'confidence': 0.90,
                      },
                    ]
                  }),
                }
              }
            ]
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final reviewer = AiNotificationReviewer(
        aiClient: MultiAiClient(
          client: mockHttp,
          slots: const [
            AiApiSlot(
              id: 'groq',
              provider: AiProviderType.groq,
              apiKey: 'gsk_test_key',
            ),
          ],
        ),
      );

      final decisions = await reviewer.reviewBatch(const [
        NotificationReviewCandidate(
          id: 'n1',
          packageName: 'com.VCB',
          rawTitle: 'VCB Digibank',
          sanitizedBody: 'SD TK ****4455 -55,000 VND tai HIGHLANDS COFFEE',
          draftTitle: 'VCB Digibank',
          draftAmountMinor: 55000,
          draftDirection: 'expense',
          draftNote: 'raw',
          draftConfidence: 0.75,
        ),
        NotificationReviewCandidate(
          id: 'n2',
          packageName: 'com.mservice.momotransfer',
          rawTitle: 'MoMo',
          sanitizedBody: 'Thanh toan -120.000d tai Shopee',
          draftTitle: 'MoMo',
          draftAmountMinor: 120000,
          draftDirection: 'expense',
          draftNote: 'raw',
          draftConfidence: 0.80,
        ),
      ]);

      expect(decisions['n1']?.cleanTitle, 'Highlands Coffee');
      expect(decisions['n1']?.verifiedAmountMinor, 55000);
      expect(decisions['n2']?.verifiedAmountMinor, isNull);
    });
  });

  group('ImageGenerationEffect reversed lifecycle', () {
    testWidgets('shows generating status then reveals transaction card',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ImageGenerationEffect(
              phase: ImageGenerationPhase.generating,
              preset: ImageGenerationPreset.pixelsOrganic,
              statusText: 'AI đang phân tích bill...',
              reducedMotion: true,
              revealedChild: Text('RESULT_CARD'),
            ),
          ),
        ),
      );
      expect(find.text('AI đang phân tích bill...'), findsOneWidget);
      expect(find.text('RESULT_CARD'), findsNothing);

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ImageGenerationEffect(
              phase: ImageGenerationPhase.done,
              preset: ImageGenerationPreset.pixelsOrganic,
              statusText: 'AI đang phân tích bill...',
              reducedMotion: true,
              revealedChild: Text('RESULT_CARD'),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('RESULT_CARD'), findsOneWidget);
      expect(find.text('AI đang phân tích bill...'), findsNothing);
    });
  });
}
