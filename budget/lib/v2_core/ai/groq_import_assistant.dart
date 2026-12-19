import 'dart:async';
import 'dart:convert';

import 'package:easy_localization/easy_localization.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'ai_provider_config.dart';
import 'groq_config.dart';
import 'multi_ai_client.dart';

class AmbiguousImportSignal {
  final int keyId;
  final String title;
  final String note;
  final String rawCategory;
  final double signedAmount;
  final String walletHint;

  const AmbiguousImportSignal({
    required this.keyId,
    required this.title,
    required this.note,
    required this.rawCategory,
    required this.signedAmount,
    required this.walletHint,
  });

  Map<String, dynamic> toJson() => {
        'id': keyId,
        'title': title,
        'note': note,
        'rawCategory': rawCategory,
        'amount': signedAmount,
        if (walletHint.isNotEmpty) 'wallet': walletHint,
      };
}

class AiItemSuggestion {
  final int keyId;
  final String kind; // transaction | goal | loan_borrowed | loan_lent
  final String category;
  final String? cleanTitle;
  final String? counterparty;
  final String? wallet;
  final double confidence;

  const AiItemSuggestion({
    required this.keyId,
    required this.kind,
    required this.category,
    this.cleanTitle,
    this.counterparty,
    this.wallet,
    required this.confidence,
  });
}

class AiEnhanceResult {
  final Map<int, AiItemSuggestion> suggestionsById;
  final bool usedAi;
  final int enhancedCount;
  final String? warning;

  const AiEnhanceResult({
    this.suggestionsById = const {},
    this.usedAi = false,
    this.enhancedCount = 0,
    this.warning,
  });
}

class AiPdfExtractedPayload {
  final List<Map<String, dynamic>> wallets;
  final List<Map<String, dynamic>> goals;
  final List<Map<String, dynamic>> loans;
  final List<Map<String, dynamic>> transactions;
  final bool usedAi;
  final String? warning;

  const AiPdfExtractedPayload({
    this.wallets = const [],
    this.goals = const [],
    this.loans = const [],
    this.transactions = const [],
    this.usedAi = false,
    this.warning,
  });
}

/// Supplementary Groq AI assistant for classifying ambiguous CSV/PDF notes
/// and parsing unstructured PDF financial documents.
/// Deterministic local parsing always runs first and handles failures cleanly.
class GroqImportAssistant {
  static final Uri endpoint =
      Uri.parse('https://api.groq.com/openai/v1/chat/completions');

  final String apiKey;
  final MultiAiClient? multiClient;
  final http.Client? client;
  final Duration timeout;
  final List<String> models;

  const GroqImportAssistant({
    required this.apiKey,
    this.multiClient,
    this.client,
    this.timeout = const Duration(seconds: 15),
    this.models = const [
      'openai/gpt-oss-120b',
      'openai/gpt-oss-20b',
      'qwen/qwen3.8-27b',
    ],
  });

  factory GroqImportAssistant.fromPrefs(
    SharedPreferences? prefs, {
    http.Client? client,
    Duration timeout = const Duration(seconds: 15),
  }) {
    final multi = MultiAiClient.fromPrefs(
      prefs,
      client: client,
      timeout: timeout,
    );
    return GroqImportAssistant(
      apiKey: GroqConfig.resolveApiKey(prefs),
      multiClient: multi.isConfigured ? multi : null,
      client: client,
      timeout: timeout,
    );
  }

  bool get isConfigured =>
      (multiClient?.isConfigured ?? false) || apiKey.trim().isNotEmpty;

  Future<Map<String, dynamic>> _postJsonCompletion({
    required String systemPrompt,
    required String userPrompt,
  }) async {
    if (multiClient != null && multiClient!.isConfigured) {
      final res = await multiClient!.postJsonCompletion(
        systemPrompt: systemPrompt,
        userPrompt: userPrompt,
      );
      return res.json;
    }
    if (!isConfigured) {
      throw StateError('AI API key is empty');
    }
    final ownsClient = client == null;
    final activeClient = client ?? http.Client();
    Object? lastError;

    try {
      for (final model in models) {
        try {
          final response = await activeClient
              .post(
                endpoint,
                headers: <String, String>{
                  'Authorization': 'Bearer ${apiKey.trim()}',
                  'Content-Type': 'application/json',
                },
                body: jsonEncode(<String, dynamic>{
                  'model': model,
                  'temperature': 0.1,
                  'response_format': const <String, String>{
                    'type': 'json_object',
                  },
                  'messages': <Map<String, String>>[
                    {'role': 'system', 'content': systemPrompt},
                    {'role': 'user', 'content': userPrompt},
                  ],
                }),
              )
              .timeout(timeout);

          if (response.statusCode == 200) {
            dynamic decoded;
            try {
              decoded = jsonDecode(utf8.decode(response.bodyBytes));
            } on FormatException {
              decoded = jsonDecode(response.body);
            }
            if (decoded is Map<String, dynamic>) {
              final choices = decoded['choices'];
              if (choices is List && choices.isNotEmpty) {
                final first = choices.first;
                if (first is Map) {
                  final message = first['message'];
                  if (message is Map && message['content'] != null) {
                    return _decodeJsonObject(message['content'].toString());
                  }
                }
              }
            }
            lastError = const FormatException('Unexpected Groq response shape');
            continue;
          }

          if (response.statusCode == 401 || response.statusCode == 403) {
            throw _GroqInvalidKeyError(
              'v2.import.groq_invalid_key'
                  .tr(args: ['${response.statusCode}']),
            );
          }

          // Retry next model on 429 rate-limit, 404 model deprecation, or 5xx
          lastError = AiProviderException.fromHttp(
            providerName: 'Groq',
            statusCode: response.statusCode,
            rawBody: response.body,
            secretKeys: [apiKey],
          );
        } on _GroqInvalidKeyError {
          rethrow;
        } on TimeoutException catch (e) {
          lastError = e;
        } catch (e) {
          lastError = e is AiProviderException
              ? e
              : AiProviderException(GroqConfig.redactSecrets(e.toString(), apiKey));
        }
      }
      throw lastError ?? StateError('Groq request failed');
    } finally {
      if (ownsClient) {
        activeClient.close();
      }
    }
  }

  Map<String, dynamic> _decodeJsonObject(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('```')) {
      cleaned = cleaned
          .replaceFirst(RegExp(r'^```[a-zA-Z]*\s*'), '')
          .replaceFirst(RegExp(r'\s*```$'), '')
          .trim();
    }
    final decoded = jsonDecode(cleaned);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    throw const FormatException('Groq JSON root is not an object');
  }

  /// Stage 2 enrichment for ambiguous rows/notes only (batched <= 35 signals per call).
  Future<AiEnhanceResult> enhanceAmbiguousItems({
    required List<AmbiguousImportSignal> signals,
    required List<String> expenseCategories,
    required List<String> incomeCategories,
    required List<String> walletNames,
    required List<String> goalNames,
    required List<String> loanNames,
  }) async {
    if (!isConfigured || signals.isEmpty) {
      return const AiEnhanceResult();
    }

    const systemPrompt =
        'Bạn là trợ lý kế toán cá nhân cho ứng dụng EZwallet. '
        'Chỉ trả về JSON hợp lệ theo schema {"items":[...]}. '
        'Ưu tiên chọn đúng tên danh mục có sẵn trong danh sách. '
        'Chỉ chuyển kind sang "goal", "loan_borrowed" (đang nợ/mượn của ai) hoặc '
        '"loan_lent" (đang cho ai vay/mượn) khi ghi chú hoặc tiêu đề thể hiện rất rõ ý định đó. '
        'Không tự bịa số tiền hay ngày.';

    final merged = <int, AiItemSuggestion>{};
    String? warning;
    var anyCallSucceeded = false;

    const batchSize = 35;
    for (var start = 0; start < signals.length; start += batchSize) {
      final chunk = signals.sublist(
        start,
        start + batchSize > signals.length ? signals.length : start + batchSize,
      );
      final userPrompt = jsonEncode(<String, dynamic>{
        'expenseCategories': expenseCategories.take(40).toList(),
        'incomeCategories': incomeCategories.take(25).toList(),
        'existingWallets': walletNames.take(20).toList(),
        'existingGoals': goalNames.take(20).toList(),
        'existingLoans': loanNames.take(20).toList(),
        'instructions':
            'Trả JSON {"items":[{"id":int,"kind":"transaction|goal|loan_borrowed|loan_lent","category":string,"cleanTitle":string|null,"counterparty":string|null,"wallet":string|null,"confidence":number}]}',
        'items': chunk.map((e) => e.toJson()).toList(),
      });

      try {
        final json = await _postJsonCompletion(
          systemPrompt: systemPrompt,
          userPrompt: userPrompt,
        );
        anyCallSucceeded = true;
        final rawItems = json['items'];
        if (rawItems is List) {
          for (final item in rawItems) {
            if (item is! Map) continue;
            final idVal = item['id'];
            final keyId = idVal is num ? idVal.toInt() : int.tryParse('$idVal');
            if (keyId == null) continue;
            final kind = (item['kind'] ?? 'transaction').toString().trim();
            final category = (item['category'] ?? '').toString().trim();
            final cleanTitle = item['cleanTitle']?.toString().trim();
            final counterparty = item['counterparty']?.toString().trim();
            final wallet = item['wallet']?.toString().trim();
            final confRaw = item['confidence'];
            final confidence = confRaw is num
                ? confRaw.toDouble().clamp(0.0, 1.0)
                : (double.tryParse('$confRaw') ?? 0.8).clamp(0.0, 1.0);
            merged[keyId] = AiItemSuggestion(
              keyId: keyId,
              kind: kind.isEmpty ? 'transaction' : kind,
              category: category,
              cleanTitle:
                  (cleanTitle == null || cleanTitle.isEmpty) ? null : cleanTitle,
              counterparty: (counterparty == null || counterparty.isEmpty)
                  ? null
                  : counterparty,
              wallet: (wallet == null || wallet.isEmpty) ? null : wallet,
              confidence: confidence,
            );
          }
        }
      } catch (e) {
        warning = AiProviderConfig.redactSecrets(e.toString(), [apiKey]);
      }
    }

    return AiEnhanceResult(
      suggestionsById: merged,
      usedAi: anyCallSucceeded,
      enhancedCount: merged.length,
      warning: warning,
    );
  }

  /// Stage 2 extraction for unstructured/free-form PDF text when deterministic
  /// table/line extraction could not reliably recover structured records.
  Future<AiPdfExtractedPayload> extractRecordsFromPdfText({
    required String pdfText,
    required List<String> expenseCategories,
    required List<String> incomeCategories,
    required List<String> existingWallets,
  }) async {
    if (!isConfigured || pdfText.trim().length < 25) {
      return const AiPdfExtractedPayload();
    }

    const systemPrompt =
        'Bạn là bộ trích xuất dữ liệu tài chính chính xác cho ứng dụng EZwallet. '
        'Chỉ trích xuất các mục THỰC SỰ có trong văn bản PDF (ví, mục tiêu tài chính, khoản đang nợ, khoản đang cho nợ, và các giao dịch chi tiết). '
        'Số tiền ở đơn vị số thuần (VNĐ nếu không ghi ngoại tệ, âm cho chi tiêu, dương cho thu nhập). '
        'Ngày định dạng YYYY-MM-DD. Không tự bịa dữ liệu. Chỉ trả JSON hợp lệ.';

    final chunks = _splitTextChunks(pdfText, maxChunkChars: 5500, maxChunks: 6);
    final wallets = <Map<String, dynamic>>[];
    final goals = <Map<String, dynamic>>[];
    final loans = <Map<String, dynamic>>[];
    final transactions = <Map<String, dynamic>>[];
    var anyOk = false;
    String? warning;

    for (final chunk in chunks) {
      final userPrompt = jsonEncode(<String, dynamic>{
        'expenseCategories': expenseCategories.take(35).toList(),
        'incomeCategories': incomeCategories.take(20).toList(),
        'existingWallets': existingWallets.take(15).toList(),
        'schema': {
          'wallets': [
            {'name': 'string', 'currency': 'vnd', 'initialBalance': 0}
          ],
          'goals': [
            {
              'name': 'string',
              'targetAmount': 1000000,
              'currentAmount': 0,
              'isSavings': true,
              'endDate': 'YYYY-MM-DD or null',
              'wallet': 'string or null'
            }
          ],
          'loans': [
            {
              'name': 'string',
              'isLent': false,
              'principalAmount': 1000000,
              'settledAmount': 0,
              'date': 'YYYY-MM-DD or null',
              'dueDate': 'YYYY-MM-DD or null',
              'wallet': 'string or null',
              'note': 'string'
            }
          ],
          'transactions': [
            {
              'date': 'YYYY-MM-DD',
              'amount': -50000,
              'title': 'string',
              'note': 'string',
              'category': 'string',
              'wallet': 'string or null'
            }
          ],
        },
        'documentText': chunk,
      });

      try {
        final json = await _postJsonCompletion(
          systemPrompt: systemPrompt,
          userPrompt: userPrompt,
        );
        anyOk = true;
        _appendMaps(wallets, json['wallets']);
        _appendMaps(goals, json['goals']);
        _appendMaps(loans, json['loans']);
        _appendMaps(transactions, json['transactions']);
      } catch (e) {
        warning = AiProviderConfig.redactSecrets(e.toString(), [apiKey]);
      }
    }

    return AiPdfExtractedPayload(
      wallets: wallets,
      goals: goals,
      loans: loans,
      transactions: transactions,
      usedAi: anyOk,
      warning: warning,
    );
  }

  static void _appendMaps(List<Map<String, dynamic>> target, dynamic raw) {
    if (raw is! List) return;
    for (final item in raw) {
      if (item is Map<String, dynamic>) {
        target.add(item);
      } else if (item is Map) {
        target.add(Map<String, dynamic>.from(item));
      }
    }
  }

  static List<String> _splitTextChunks(
    String text, {
    required int maxChunkChars,
    required int maxChunks,
  }) {
    final normalized = text.replaceAll('\r\n', '\n').trim();
    if (normalized.length <= maxChunkChars) {
      return [normalized];
    }
    final lines = normalized.split('\n');
    final chunks = <String>[];
    final buf = StringBuffer();
    for (final line in lines) {
      if (buf.length + line.length + 1 > maxChunkChars && buf.isNotEmpty) {
        chunks.add(buf.toString().trim());
        buf.clear();
        if (chunks.length >= maxChunks) break;
      }
      buf.writeln(line);
    }
    if (buf.isNotEmpty && chunks.length < maxChunks) {
      chunks.add(buf.toString().trim());
    }
    return chunks;
  }
}

class _GroqInvalidKeyError extends StateError {
  _GroqInvalidKeyError(super.message);
}
