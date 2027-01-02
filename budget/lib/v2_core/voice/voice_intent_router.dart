import 'package:flutter/foundation.dart';

/// Offline-first 0-token intent classification for voice commands.
/// Phase 1 routes execute locally with zero LLM tokens; Phase 2 & 3 enum slots
/// are reserved for Cash Flow Calendar, Tax Tagging, Elastic Jars, and
/// Assets & Warranty.
enum VoiceIntentKind {
  // Phase 1 active routes
  subscriptionAudit,
  splitBill,
  finamapMutePlace,
  finamapUnmutePlace,
  exportAiContext,
  // Reserved Phase 2 routes
  cashFlowForecast,
  taxTag,
  elasticJar,
  // Reserved Phase 3 routes
  warrantyCheck,
  costPerUse,
  assetValue,
  // Fallback to existing transaction parser
  transaction,
}

@immutable
class VoiceIntentResult {
  final VoiceIntentKind kind;
  final String? targetPlace;
  final String cleanedTranscript;

  const VoiceIntentResult({
    required this.kind,
    this.targetPlace,
    required this.cleanedTranscript,
  });

  bool get isSpecialCommand => kind != VoiceIntentKind.transaction;
}

/// Deterministic 0-token VI/EN intent router invoked right after
/// `VoiceSttController` + `VoiceTextCleaner`.
class VoiceIntentRouter {
  VoiceIntentRouter._();

  static final RegExp _subscriptionAuditRx = RegExp(
    r'(rà soát|ra soat|kiểm tra|kiem tra|xem|liệt kê|liet ke|audit|check|list|show).{0,24}(đăng ký|dang ky|gói định kỳ|goi dinh ky|subscription|subscriptions|sub\b)|'
    r'(subscription|subscriptions|gói định kỳ|goi dinh ky).{0,20}(audit|nào|nao|đang trừ|dang tru|hủy|huy)',
    caseSensitive: false,
  );

  static final RegExp _splitBillRx = RegExp(
    r'(chia bill|chia tiền|chia tien|chia hóa đơn|chia hoa don|split bill|split the bill|group split|vietqr|tạo mã qr|tao ma qr)',
    caseSensitive: false,
  );

  static final RegExp _exportAiRx = RegExp(
    r'(xuất|xuat|export|copy|sao chép|sao chep|chia sẻ|chia se|share).{0,28}(ngữ cảnh ai|ngu canh ai|dữ liệu ai|du lieu ai|báo cáo ai|bao cao ai|ai context|context pack|markdown)',
    caseSensitive: false,
  );

  static final RegExp _cashFlowRx = RegExp(
    r'(dòng tiền|dong tien|dự báo|du bao|cash\s*flow|forecast).{0,24}(30|60|90|tháng|thang|ngày|ngay|days|lich|lịch|calendar)?|'
    r'(lịch dòng tiền|lich dong tien|cash flow calendar)',
    caseSensitive: false,
  );

  static final RegExp _elasticJarRx = RegExp(
    r'(quỹ linh hoạt|quy linh hoat|hũ linh hoạt|hu linh hoat|chia thu nhập|chia thu nhap|phân bổ thu nhập|phan bo thu nhap|phân bổ lương|phan bo luong|flexible vault|elastic jar|split income)',
    caseSensitive: false,
  );

  static final RegExp _taxTagRx = RegExp(
    r'(gắn thẻ thuế|gan the thue|khấu trừ thuế|khau tru thue|hoàn tiền công ty|hoan tien cong ty|báo cáo thuế|bao cao thue|tổng khấu trừ|tong khau tru|chi phí kinh doanh|tax deduction|tax tag|reimbursable|tax summary)',
    caseSensitive: false,
  );

  static final RegExp _mutePlaceRx = RegExp(
    r'\b(?:tắt|tat|ngừng|ngung|tạm dừng|tam dung|mute|disable|stop)\s+(?:nhắc|nhac|thông báo|thong bao|cảnh báo|canh bao|nudge|nudges|alert|alerts)(?:\s+(?:chi tiêu|chi tieu|spending|at|tại|tai|ở|o|cho|for))*\s+(.+)$',
    caseSensitive: false,
  );

  static final RegExp _unmutePlaceRx = RegExp(
    r'\b(?:bật|bat|mở lại|mo lai|unmute|enable|resume)\s+(?:nhắc|nhac|thông báo|thong bao|cảnh báo|canh bao|nudge|nudges|alert|alerts)(?:\s+(?:chi tiêu|chi tieu|spending|at|tại|tai|ở|o|cho|for))*\s+(.+)$',
    caseSensitive: false,
  );

  /// Routes a cleaned voice transcript deterministically with 0 AI tokens.
  static VoiceIntentResult route(String rawTranscript) {
    final cleaned = rawTranscript.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleaned.isEmpty) {
      return const VoiceIntentResult(
        kind: VoiceIntentKind.transaction,
        cleanedTranscript: '',
      );
    }

    // 1. FinaMap geofence unmute / mute (check unmute first!)
    final unmuteMatch = _unmutePlaceRx.firstMatch(cleaned);
    if (unmuteMatch != null) {
      final place = _trimTrailingPunctuation(unmuteMatch.group(1) ?? '');
      if (place.isNotEmpty) {
        return VoiceIntentResult(
          kind: VoiceIntentKind.finamapUnmutePlace,
          targetPlace: place,
          cleanedTranscript: cleaned,
        );
      }
    }
    final muteMatch = _mutePlaceRx.firstMatch(cleaned);
    if (muteMatch != null) {
      final place = _trimTrailingPunctuation(muteMatch.group(1) ?? '');
      if (place.isNotEmpty) {
        return VoiceIntentResult(
          kind: VoiceIntentKind.finamapMutePlace,
          targetPlace: place,
          cleanedTranscript: cleaned,
        );
      }
    }

    // 2. Subscription Audit
    if (_subscriptionAuditRx.hasMatch(cleaned)) {
      return VoiceIntentResult(
        kind: VoiceIntentKind.subscriptionAudit,
        cleanedTranscript: cleaned,
      );
    }

    // 3. Split Bill / VietQR
    if (_splitBillRx.hasMatch(cleaned)) {
      return VoiceIntentResult(
        kind: VoiceIntentKind.splitBill,
        cleanedTranscript: cleaned,
      );
    }

    // 4. AI Context Export
    if (_exportAiRx.hasMatch(cleaned)) {
      return VoiceIntentResult(
        kind: VoiceIntentKind.exportAiContext,
        cleanedTranscript: cleaned,
      );
    }

    // 5. Phase 2: Cash Flow Calendar (30-90d)
    if (_cashFlowRx.hasMatch(cleaned)) {
      return VoiceIntentResult(
        kind: VoiceIntentKind.cashFlowForecast,
        cleanedTranscript: cleaned,
      );
    }

    // 6. Phase 2: Flexible Income Vaults
    if (_elasticJarRx.hasMatch(cleaned)) {
      return VoiceIntentResult(
        kind: VoiceIntentKind.elasticJar,
        cleanedTranscript: cleaned,
      );
    }

    // 7. Phase 2: Tax & Deduction Tagging
    if (_taxTagRx.hasMatch(cleaned)) {
      return VoiceIntentResult(
        kind: VoiceIntentKind.taxTag,
        cleanedTranscript: cleaned,
      );
    }

    // Default: hand off to VoiceTransactionParser
    return VoiceIntentResult(
      kind: VoiceIntentKind.transaction,
      cleanedTranscript: cleaned,
    );
  }

  static String _trimTrailingPunctuation(String s) {
    return s.replaceAll(RegExp(r'[.,!?;:]+$'), '').trim();
  }
}
