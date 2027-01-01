import 'dart:convert';
import 'dart:typed_data';

import 'package:budget/database/demoModeManager.dart';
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
    setUp(() {
      MultiAiClient.clearModelCache();
    });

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

    test('auto-discovers live Groq model on deprecated 404 and skips audio/guard',
        () async {
      final requestedModels = <String>[];
      final mockHttp = MockClient((req) async {
        if (req.method == 'GET' && req.url.path.endsWith('/models')) {
          return http.Response(
            jsonEncode({
              'data': [
                {'id': 'whisper-large-v3-turbo'},
                {'id': 'safety-gpt-oss-20b'},
                {'id': 'openai/gpt-oss-120b'},
              ]
            }),
            200,
          );
        }
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final model = body['model'].toString();
        requestedModels.add(model);
        if (model == 'llama-3.1-8b-instant') {
          return http.Response(
            jsonEncode({
              'error': {
                'message': 'The model `llama-3.1-8b-instant` does not exist.',
                'code': 'model_not_found',
              }
            }),
            404,
          );
        }
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {'content': '{"ok":true}'}
              }
            ]
          }),
          200,
        );
      });

      final client = MultiAiClient(
        client: mockHttp,
        slots: const [
          AiApiSlot(
            id: 'groq_old',
            provider: AiProviderType.groq,
            apiKey: 'gsk_test_12345678',
            model: 'llama-3.1-8b-instant',
          ),
        ],
      );

      final result = await client.testSlot(client.slots.first);
      expect(result.ok, isTrue);
      expect(result.usedAutoFallback, isTrue);
      expect(result.model, 'openai/gpt-oss-120b');
      expect(requestedModels, ['llama-3.1-8b-instant', 'openai/gpt-oss-120b']);
    });

    test('Gemini uses x-goog-api-key header, skips thought parts, and discovers models',
        () async {
      String? capturedKeyHeader;
      final mockHttp = MockClient((req) async {
        capturedKeyHeader = req.headers['x-goog-api-key'];
        expect(req.url.queryParameters.containsKey('key'), isFalse);
        if (req.method == 'GET' && req.url.path.endsWith('/models')) {
          return http.Response(
            jsonEncode({
              'models': [
                {
                  'name': 'models/gemini-3.8-flash-live',
                  'supportedGenerationMethods': ['generateContent'],
                },
                {
                  'name': 'models/text-embedding-004',
                  'supportedGenerationMethods': ['embedContent'],
                },
              ]
            }),
            200,
          );
        }
        if (req.url.path.contains('gemini-2.0-flash')) {
          return http.Response(
            jsonEncode({
              'error': {'message': 'models/gemini-2.0-flash is not found'}
            }),
            404,
          );
        }
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'thinking...', 'thought': true},
                    {'text': '{"ok":true}'},
                  ]
                }
              }
            ]
          }),
          200,
        );
      });

      final client = MultiAiClient(
        client: mockHttp,
        slots: const [
          AiApiSlot(
            id: 'gem_old',
            provider: AiProviderType.gemini,
            apiKey: 'AIzaTestSecret9999',
            model: 'gemini-2.0-flash',
          ),
        ],
      );

      final result = await client.testSlot(client.slots.first);
      expect(capturedKeyHeader, 'AIzaTestSecret9999');
      expect(result.ok, isTrue);
      expect(result.model, 'gemini-3.8-flash-live');
    });

    test('short-circuits auth error without Bad state prefix and retries bad response_format',
        () async {
      var authCalls = 0;
      final authHttp = MockClient((_) async {
        authCalls++;
        return http.Response(
          jsonEncode({
            'error': {'message': 'Invalid API Key'}
          }),
          401,
        );
      });
      final authRes = await MultiAiClient(
        client: authHttp,
        slots: const [
          AiApiSlot(
            id: 'bad',
            provider: AiProviderType.groq,
            apiKey: 'gsk_invalid_1234',
          ),
        ],
      ).testSlot(
        const AiApiSlot(
          id: 'bad',
          provider: AiProviderType.groq,
          apiKey: 'gsk_invalid_1234',
        ),
      );
      expect(authCalls, 1);
      expect(authRes.ok, isFalse);
      expect(authRes.message.contains('Bad state:'), isFalse);
      expect(authRes.message, contains('Groq HTTP 401: Invalid API Key'));

      var paramCalls = 0;
      final paramHttp = MockClient((req) async {
        paramCalls++;
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        if (body.containsKey('response_format')) {
          return http.Response(
            jsonEncode({
              'error': {'message': 'response_format json_object is not supported'}
            }),
            400,
          );
        }
        return http.Response(
          jsonEncode({
            'choices': [
              {
                'message': {'content': '{"ok":true}'}
              }
            ]
          }),
          200,
        );
      });
      final paramRes = await MultiAiClient(
        client: paramHttp,
        slots: const [
          AiApiSlot(
            id: 'custom',
            provider: AiProviderType.custom,
            baseUrl: 'https://example.com/v1',
            apiKey: 'sk-custom-key-1234',
            model: 'my-model',
          ),
        ],
      ).postJsonCompletion(systemPrompt: 'sys', userPrompt: 'usr');
      expect(paramCalls, 2);
      expect(paramRes.json['ok'], isTrue);
    });

    test('postChatJsonCompletion sends history and returns tokensUsed across OpenAI, Gemini, Anthropic',
        () async {
      // OpenAI-compatible
      Map<String, dynamic>? openAiBody;
      final openAiClient = MultiAiClient(
        client: MockClient((req) async {
          openAiBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'usage': {'total_tokens': 321},
              'choices': [
                {
                  'message': {'content': '{"answer":"ok_openai"}'}
                }
              ]
            }),
            200,
          );
        }),
        slots: const [
          AiApiSlot(
            id: 'oa',
            provider: AiProviderType.openai,
            apiKey: 'sk-test-openai-1234',
          ),
        ],
      );
      final oaRes = await openAiClient.postChatJsonCompletion(
        systemPrompt: 'sys',
        history: const [
          AiChatTurn(role: 'user', content: 'Hi'),
          AiChatTurn(role: 'assistant', content: 'Hello'),
        ],
        userPrompt: 'Total spent?',
      );
      expect(oaRes.tokensUsed, 321);
      expect(oaRes.json['answer'], 'ok_openai');
      expect((openAiBody!['messages'] as List).length, 4);

      // Gemini
      Map<String, dynamic>? gemBody;
      final gemClient = MultiAiClient(
        client: MockClient((req) async {
          gemBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'usageMetadata': {'totalTokenCount': 456},
              'candidates': [
                {
                  'content': {
                    'parts': [
                      {'text': '{"answer":"ok_gemini"}'}
                    ]
                  }
                }
              ]
            }),
            200,
          );
        }),
        slots: const [
          AiApiSlot(
            id: 'gm',
            provider: AiProviderType.gemini,
            apiKey: 'AIzaTestGemini1234',
          ),
        ],
      );
      final gmRes = await gemClient.postChatJsonCompletion(
        systemPrompt: 'sys',
        history: const [
          AiChatTurn(role: 'user', content: 'Hi'),
          AiChatTurn(role: 'assistant', content: 'Hello'),
        ],
        userPrompt: 'Total spent?',
      );
      expect(gmRes.tokensUsed, 456);
      expect(gmRes.json['answer'], 'ok_gemini');
      final gemContents = gemBody!['contents'] as List;
      expect(gemContents.length, 3);
      expect((gemContents[1] as Map)['role'], 'model');

      // Anthropic coalesces consecutive same-role turns & drops leading assistant
      Map<String, dynamic>? antBody;
      final antClient = MultiAiClient(
        client: MockClient((req) async {
          antBody = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'usage': {'input_tokens': 110, 'output_tokens': 45},
              'content': [
                {'type': 'text', 'text': '{"answer":"ok_claude"}'}
              ]
            }),
            200,
          );
        }),
        slots: const [
          AiApiSlot(
            id: 'an',
            provider: AiProviderType.anthropic,
            apiKey: 'sk-ant-test-123456',
          ),
        ],
      );
      final anRes = await antClient.postChatJsonCompletion(
        systemPrompt: 'sys',
        history: const [
          AiChatTurn(role: 'assistant', content: 'orphan'),
          AiChatTurn(role: 'user', content: 'u1'),
          AiChatTurn(role: 'user', content: 'u2'),
          AiChatTurn(role: 'assistant', content: 'a1'),
        ],
        userPrompt: 'u3',
      );
      expect(anRes.tokensUsed, 155);
      expect(anRes.json['answer'], 'ok_claude');
      final antMsgs = antBody!['messages'] as List;
      expect(antMsgs.length, 3);
      expect(antMsgs[0]['role'], 'user');
      expect(antMsgs[1]['role'], 'assistant');
      expect(antMsgs[2]['role'], 'user');

      // DemoMode guard
      DemoModeManager.activeNotifier.value = true;
      try {
        await expectLater(
          () => openAiClient.postChatJsonCompletion(
            systemPrompt: 'sys',
            history: const [],
            userPrompt: 'blocked',
          ),
          throwsA(isA<AiProviderException>()),
        );
      } finally {
        DemoModeManager.activeNotifier.value = false;
      }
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

    testWidgets('hides processing overlay block completely when statusText is null',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ImageGenerationEffect(
              phase: ImageGenerationPhase.generating,
              preset: ImageGenerationPreset.pixelsOrganic,
              reducedMotion: true,
              revealedChild: Text('RESULT_CARD'),
            ),
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(Text), findsNothing);
      expect(find.text('RESULT_CARD'), findsNothing);
    });
  });
}
