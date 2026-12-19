import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../v2_data/parsers/notification_sanitizer.dart';
import 'multi_ai_client.dart';

/// Draft notification record produced by the local 85% deterministic regex parser,
/// queued for the final ~15% AI quality-assurance review.
class NotificationReviewCandidate {
  final String id;
  final String packageName;
  final String rawTitle;
  final String sanitizedBody;
  final String draftTitle;
  final int draftAmountMinor;
  final String draftDirection; // expense | income
  final String draftNote;
  final double draftConfidence;

  const NotificationReviewCandidate({
    required this.id,
    required this.packageName,
    required this.rawTitle,
    required this.sanitizedBody,
    required this.draftTitle,
    required this.draftAmountMinor,
    required this.draftDirection,
    required this.draftNote,
    required this.draftConfidence,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'pkg': packageName,
        'rawTitle': rawTitle,
        'body': sanitizedBody,
        'draft': {
          'title': draftTitle,
          'amount': draftAmountMinor,
          'direction': draftDirection,
          'note': draftNote,
          'confidence': draftConfidence,
        },
      };
}

class NotificationReviewDecision {
  final String id;
  final bool shouldIgnore;
  final String? cleanTitle;
  final int? verifiedAmountMinor;
  final String? direction; // expense | income
  final String? cleanNote;
  final String? categoryHint;
  final double confidence;

  const NotificationReviewDecision({
    required this.id,
    this.shouldIgnore = false,
    this.cleanTitle,
    this.verifiedAmountMinor,
    this.direction,
    this.cleanNote,
    this.categoryHint,
    this.confidence = 0.85,
  });
}

/// Final-stage (~15%) AI reviewer for bank/e-wallet notification parsing.
///
/// The fast local regex parser handles ~85% of filtering, OTP removal, and
/// initial extraction offline; this reviewer audits the final draft to prevent
/// wrong titles (e.g. bank name instead of merchant/recipient), wrong amounts
/// (e.g. picking balance/fee instead of tx amount), and noisy note/content text.
///
/// Strictly fail-safe: if AI is disabled, unconfigured, offline, or times out,
/// the caller preserves the local regex result unchanged.
class AiNotificationReviewer {
  static const int _minValidVnd = 1000;
  static const int _maxValidVnd = 1000000000;

  final MultiAiClient? aiClient;

  const AiNotificationReviewer({this.aiClient});

  factory AiNotificationReviewer.fromPrefs(
    SharedPreferences? prefs, {
    Duration timeout = const Duration(seconds: 10),
  }) {
    final client = MultiAiClient.fromPrefs(prefs, timeout: timeout);
    return AiNotificationReviewer(aiClient: client.isConfigured ? client : null);
  }

  bool get isAvailable => aiClient?.isConfigured ?? false;

  /// Audits a batch of parsed notification drafts and returns verified corrections.
  Future<Map<String, NotificationReviewDecision>> reviewBatch(
    List<NotificationReviewCandidate> candidates, {
    List<String> categoryNames = const [],
  }) async {
    final client = aiClient;
    if (client == null || !client.isConfigured || candidates.isEmpty) {
      return const {};
    }

    const systemPrompt =
        'Bạn là bộ phận kiểm duyệt chất lượng (15% khâu cuối) cho trình đọc thông báo ngân hàng/ví điện tử Việt Nam trong app EZWallet. '
        'Regex cục bộ đã trích xuất bản nháp. Hãy kiểm tra thật kỹ để TRÁNH điền sai:\n'
        '1. title: phải là tên cửa hàng/người nhận/người gửi hoặc mục đích ngắn gọn sạch sẽ (KHÔNG để "TK 123...", "ND:", hay tên app ngân hàng chung chung nếu trong body có tên đối tác/nội dung).\n'
        '2. amount: số tiền giao dịch thực sự (VNĐ số nguyên dương). Kiểm tra lại xem regex có lấy nhầm SỐ DƯ, PHÍ, hay MÃ GD không. Chỉ sửa nếu số đó xuất hiện rõ trong nội dung gốc.\n'
        '3. direction: "expense" (chi/chuyển đi/trừ tiền) hoặc "income" (nhận/cộng/hoàn tiền).\n'
        '4. note: nội dung giao dịch ngắn gọn, sạch, dễ đọc (KHÔNG chứa OTP hay số tài khoản đầy đủ).\n'
        '5. shouldIgnore: đặt true CHỈ KHI chắc chắn đây là quảng cáo, OTP, thông báo hệ thống, hoặc biến động không phải giao dịch.\n'
        'Trả về DUY NHẤT JSON hợp lệ: {"items":[{"id":string,"shouldIgnore":bool,"title":string,"amount":number,"direction":"expense|income","note":string,"category":string|null,"confidence":number}]}';

    final merged = <String, NotificationReviewDecision>{};
    const batchSize = 15;

    for (var start = 0; start < candidates.length; start += batchSize) {
      final chunk = candidates.sublist(
        start,
        start + batchSize > candidates.length
            ? candidates.length
            : start + batchSize,
      );
      final byId = {for (final c in chunk) c.id: c};

      final userPrompt = jsonEncode({
        if (categoryNames.isNotEmpty)
          'categories': categoryNames.take(30).toList(),
        'items': chunk.map((c) => c.toJson()).toList(),
      });

      try {
        final res = await client.postJsonCompletion(
          systemPrompt: systemPrompt,
          userPrompt: userPrompt,
          temperature: 0.05,
          maxTokens: 1200,
        );
        final rawItems = res.json['items'];
        if (rawItems is! List) continue;

        for (final item in rawItems) {
          if (item is! Map) continue;
          final id = (item['id'] ?? '').toString().trim();
          final original = byId[id];
          if (original == null) continue;

          final shouldIgnore = item['shouldIgnore'] == true;
          final rawConf = item['confidence'];
          final confidence = (rawConf is num
                  ? rawConf.toDouble()
                  : (double.tryParse('$rawConf') ?? 0.85))
              .clamp(0.0, 1.0);

          final rawTitle = (item['title'] ?? '').toString().trim();
          final cleanTitle = _sanitizeField(rawTitle, maxLen: 64);

          final rawNote = (item['note'] ?? '').toString().trim();
          final cleanNote = _sanitizeField(rawNote, maxLen: 180);

          final rawDir = (item['direction'] ?? '').toString().trim().toLowerCase();
          final direction = (rawDir == 'income' || rawDir == 'expense')
              ? rawDir
              : null;

          final rawCat = (item['category'] ?? '').toString().trim();
          final categoryHint =
              (rawCat.isEmpty || rawCat.toLowerCase() == 'null') ? null : rawCat;

          // Guardrail: accept AI amount override ONLY when valid bounds AND
          // its exact digits appear somewhere in the original notification text.
          int? verifiedAmount;
          final amtVal = item['amount'];
          if (amtVal is num) {
            final candidateAmt = amtVal.abs().round();
            if (_isValidAmountInSource(
              candidateAmt,
              '${original.rawTitle} ${original.sanitizedBody}',
            )) {
              verifiedAmount = candidateAmt;
            }
          } else if (amtVal is String) {
            final digits = amtVal.replaceAll(RegExp(r'[^0-9]'), '');
            final candidateAmt = int.tryParse(digits);
            if (candidateAmt != null &&
                _isValidAmountInSource(
                  candidateAmt,
                  '${original.rawTitle} ${original.sanitizedBody}',
                )) {
              verifiedAmount = candidateAmt;
            }
          }

          merged[id] = NotificationReviewDecision(
            id: id,
            shouldIgnore: shouldIgnore && confidence >= 0.85,
            cleanTitle: cleanTitle,
            verifiedAmountMinor: verifiedAmount,
            direction: direction,
            cleanNote: cleanNote,
            categoryHint: categoryHint,
            confidence: confidence,
          );
        }
      } catch (_) {
        // Strictly fail-safe: preserve deterministic regex drafts on error.
      }
    }

    return merged;
  }

  static bool _isValidAmountInSource(int amount, String sourceText) {
    if (amount < _minValidVnd || amount > _maxValidVnd) return false;
    final sourceDigits = sourceText.replaceAll(RegExp(r'[.,\s]'), '');
    return sourceDigits.contains('$amount');
  }

  static String? _sanitizeField(String raw, {required int maxLen}) {
    if (raw.isEmpty || raw.toLowerCase() == 'null') return null;
    final safe = NotificationSanitizer.sanitizeSnippet(raw);
    if (safe == null || safe.trim().isEmpty) return null;
    final clean = safe.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (clean.length <= maxLen) return clean;
    return '${clean.substring(0, maxLen - 1).trim()}…';
  }
}
