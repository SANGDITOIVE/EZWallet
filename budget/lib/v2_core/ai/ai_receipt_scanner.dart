import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../v2_data/parsers/notification_sanitizer.dart';
import '../../v2_features/receipt_ocr/receipt_ocr_provider.dart';
import '../../v2_features/receipt_ocr/vn_receipt_post_processor.dart';
import '../../v2_features/receipt_ocr/vn_stock_order_post_processor.dart';
import 'ai_provider_config.dart';
import 'multi_ai_client.dart';

/// Recognized bill/receipt/stock-order category for OCR scanning.
enum ReceiptDocumentKind {
  transferBill,
  shoppingReceipt,
  stockTradeOrder,
  unknown,
}

extension ReceiptDocumentKindX on ReceiptDocumentKind {
  String get wireValue {
    switch (this) {
      case ReceiptDocumentKind.transferBill:
        return 'transfer_bill';
      case ReceiptDocumentKind.shoppingReceipt:
        return 'shopping_receipt';
      case ReceiptDocumentKind.stockTradeOrder:
        return 'stock_trade_order';
      case ReceiptDocumentKind.unknown:
        return 'unknown';
    }
  }

  String get displayLabelVi {
    switch (this) {
      case ReceiptDocumentKind.transferBill:
        return 'Bill chuyển khoản';
      case ReceiptDocumentKind.shoppingReceipt:
        return 'Hóa đơn mua sắm';
      case ReceiptDocumentKind.stockTradeOrder:
        return 'Lệnh CK đã khớp';
      case ReceiptDocumentKind.unknown:
        return 'Hóa đơn';
    }
  }

  String get displayLabelEn {
    switch (this) {
      case ReceiptDocumentKind.transferBill:
        return 'Transfer Bill';
      case ReceiptDocumentKind.shoppingReceipt:
        return 'Shopping Receipt';
      case ReceiptDocumentKind.stockTradeOrder:
        return 'Matched Stock Order';
      case ReceiptDocumentKind.unknown:
        return 'Receipt';
    }
  }

  static ReceiptDocumentKind fromWire(String? raw) {
    final lower = (raw ?? '').trim().toLowerCase();
    if (lower.contains('stock') ||
        lower.contains('order') ||
        lower.contains('khop') ||
        lower.contains('chung_khoan')) {
      return ReceiptDocumentKind.stockTradeOrder;
    }
    if (lower.contains('transfer') ||
        lower.contains('chuyen') ||
        lower.contains('bank') ||
        lower.contains('wallet')) {
      return ReceiptDocumentKind.transferBill;
    }
    if (lower.contains('shop') ||
        lower.contains('receipt') ||
        lower.contains('invoice') ||
        lower.contains('hoa_don') ||
        lower.contains('mua')) {
      return ReceiptDocumentKind.shoppingReceipt;
    }
    return ReceiptDocumentKind.unknown;
  }
}

/// Optional user hint chosen inside the in-app scanner UI.
enum ReceiptScanHint {
  auto,
  transferBill,
  shoppingReceipt,
  stockTradeOrder,
}

/// Result produced by the AI-first (80% AI + 20% local safeguard) OCR pipeline.
class AiReceiptScanResult {
  final ParsedReceiptResult parsed;
  final ReceiptDocumentKind documentKind;
  final String direction; // expense | income
  final String? suggestedCategoryHint;
  final String? cleanNote;
  final bool usedAi;
  final String? providerLabel;
  final String? modelUsed;
  final String? rawOcrText;
  final ParsedStockOrder? stockOrder;

  const AiReceiptScanResult({
    required this.parsed,
    required this.documentKind,
    required this.direction,
    this.suggestedCategoryHint,
    this.cleanNote,
    this.usedAi = false,
    this.providerLabel,
    this.modelUsed,
    this.rawOcrText,
    this.stockOrder,
  });

  String get displayNote {
    final note = cleanNote?.trim() ?? '';
    if (note.isNotEmpty) return note;
    return parsed.sanitizedSnippet;
  }
}

/// Hybrid OCR scanner where AI performs ~80% of bill understanding
/// (both bank transfer bills AND shopping receipts via Vision + OCR text),
/// while local ML Kit + regex provide the ~20% fast pre-extraction, bounds
/// sanity check, privacy sanitization, and offline fallback.
class AiReceiptScanner {
  static const int _minValidVnd = 1000;
  static const int _maxValidVnd = 1000000000;

  final MultiAiClient? aiClient;
  final DateTime Function() _now;

  AiReceiptScanner({
    this.aiClient,
    DateTime Function()? now,
  }) : _now = now ?? (() => DateTime.now());

  factory AiReceiptScanner.fromPrefs(
    SharedPreferences? prefs, {
    Duration timeout = const Duration(seconds: 22),
  }) {
    final client = MultiAiClient.fromPrefs(prefs, timeout: timeout);
    return AiReceiptScanner(aiClient: client.isConfigured ? client : null);
  }

  /// Runs the 80% AI / 20% local scan pipeline.
  ///
  /// [onStage] emits concise Vietnamese progress messages for the live
  /// ImageGeneration shader overlay.
  Future<AiReceiptScanResult> scan({
    required String imagePath,
    required ReceiptOcrRawResult localOcrRaw,
    ReceiptScanHint hint = ReceiptScanHint.auto,
    List<String> categoryNames = const [],
    List<String> walletNames = const [],
    Set<String>? knownStockSymbols,
    Uint8List? preloadedImageBytes,
    void Function(String statusLabel)? onStage,
  }) async {
    final localNow = _now().toLocal();

    // Local 20% baseline (also serves as fallback & sanity cross-check).
    onStage?.call('Đang đọc văn bản trên ảnh...');
    final localParsed = VnReceiptPostProcessor.parse(
      localOcrRaw,
      now: localNow,
    );
    final looksLikeOrder = hint == ReceiptScanHint.stockTradeOrder ||
        (hint == ReceiptScanHint.auto &&
            VnStockOrderPostProcessor.looksLikeStockOrder(localOcrRaw.fullText));
    final localStockOrder = looksLikeOrder
        ? VnStockOrderPostProcessor.parse(
            localOcrRaw,
            now: localNow,
            knownSymbols: knownStockSymbols,
          )
        : null;

    final client = aiClient;
    if (client == null || !client.isConfigured) {
      if (localStockOrder != null) {
        return AiReceiptScanResult(
          parsed: ParsedReceiptResult(
            merchantOrTitle:
                '${localStockOrder.side == 'sell' ? 'Bán' : 'Mua'} ${localStockOrder.quantity ?? '?'} ${localStockOrder.symbol ?? 'CP'}',
            amountMinor: localStockOrder.grossAmountVnd,
            occurredAt: localStockOrder.occurredAt,
            confidence: localStockOrder.confidence,
            needsManualReview: localStockOrder.needsManualReview,
            sanitizedSnippet: localStockOrder.evidenceSnippet,
            matchedKeyword: 'Lệnh CK đã khớp',
            warningMessage: localStockOrder.needsManualReview
                ? 'Vui lòng kiểm tra lại mã, số lượng và giá khớp.'
                : null,
            documentKind: ReceiptDocumentKind.stockTradeOrder,
            direction: localStockOrder.side == 'sell' ? 'income' : 'expense',
          ),
          documentKind: ReceiptDocumentKind.stockTradeOrder,
          direction: localStockOrder.side == 'sell' ? 'income' : 'expense',
          usedAi: false,
          rawOcrText: localOcrRaw.fullText,
          stockOrder: localStockOrder,
        );
      }
      return AiReceiptScanResult(
        parsed: localParsed,
        documentKind: localParsed.documentKind,
        direction: localParsed.direction,
        usedAi: false,
        rawOcrText: localOcrRaw.fullText,
      );
    }

    Uint8List? imageBytes = preloadedImageBytes;
    if (imageBytes == null && !kIsWeb && imagePath.trim().isNotEmpty) {
      try {
        final file = File(imagePath);
        if (await file.exists()) {
          final len = await file.length();
          // Keep payload safe & responsive (<= 6 MB raw JPEG).
          if (len > 0 && len <= 6 * 1024 * 1024) {
            imageBytes = await file.readAsBytes();
          }
        }
      } catch (_) {}
    }

    final mimeType = _inferMimeType(imagePath);
    final hintLabel = hint == ReceiptScanHint.transferBill
        ? 'transfer_bill (người dùng chọn bill chuyển khoản)'
        : (hint == ReceiptScanHint.shoppingReceipt
            ? 'shopping_receipt (người dùng chọn hóa đơn mua sắm)'
            : (hint == ReceiptScanHint.stockTradeOrder
                ? 'stock_trade_order (người dùng chọn lệnh chứng khoán đã khớp)'
                : 'auto (tự nhận diện bill CK, hóa đơn mua sắm, hoặc lệnh chứng khoán đã khớp)'));

    const systemPrompt =
        'Bạn là bộ máy AI nhận diện chứng từ tài chính cho ứng dụng Việt Nam EZWallet. '
        'Nhiệm vụ: đọc chính xác BA loại chứng từ:\n'
        '1. "transfer_bill" (bill chuyển khoản ngân hàng/ví điện tử: Vietcombank, BIDV, MB, Techcombank, ACB, TPBank, VPBank, Agribank, Sacombank, MoMo, ZaloPay, VNPay, ShopeePay...):\n'
        '   - direction: "expense" nếu chuyển đi; "income" nếu nhận tiền / hoàn tiền.\n'
        '   - amount: số tiền giao dịch chính (VNĐ số nguyên dương). Bỏ qua số dư, phí 0đ, mã GD, số TK.\n'
        '   - title: ngắn gọn, rõ nghĩa; note: tóm tắt ngân hàng + nội dung CK (không đưa OTP/số TK đầy đủ).\n'
        '2. "shopping_receipt" (bill mua sắm, siêu thị, quán ăn, cà phê, sàn TMĐT):\n'
        '   - direction: "expense".\n'
        '   - amount: Tổng thanh toán / Khách phải trả cuối cùng (VNĐ số nguyên dương). Bỏ qua tiền khách đưa/thối lại.\n'
        '   - title: tên cửa hàng; note: tóm tắt ngắn các mặt hàng.\n'
        '3. "stock_trade_order" (ảnh xác nhận/sổ lệnh chứng khoán đã khớp từ VPS, TCBS, SSI, DNSE, VNDIRECT, MBS, Vietcap, HSC, FPTS...):\n'
        '   - direction: "expense" nếu MUA, "income" nếu BÁN.\n'
        '   - stockOrder: {"side":"buy|sell","symbol":"FPT","quantity":100,"priceVnd":47050,"feeVnd":null,"taxVnd":null,"broker":"vps|tcbs|ssi|dnse|vndirect|mbs|vietcap|hsc|fpts|null","occurredAt":"YYYY-MM-DDTHH:mm:ss"|null}\n'
        '   - LƯU Ý GIÁ CỔ PHIẾU VN: nhiều app hiển thị theo nghìn đồng (vd 47.05 => priceVnd = 47050). Luôn quy đổi priceVnd sang ĐỒNG (VND) nguyên!\n'
        '   - amount: tổng giá trị khớp lệnh (quantity * priceVnd, VND nguyên).\n'
        'Trả về DUY NHẤT JSON hợp lệ theo schema:\n'
        '{"documentType":"transfer_bill|shopping_receipt|stock_trade_order|unknown","direction":"expense|income","amount":number|null,"title":string,"note":string,"occurredAt":"YYYY-MM-DDTHH:mm:ss"|null,"category":string,"confidence":number,"stockOrder":object|null}';

    final userPrompt = '''
Loại gợi ý: $hintLabel
Ngày giờ hiện tại (tham chiếu nếu thiếu năm): ${localNow.toIso8601String()}
Danh mục hiện có: ${categoryNames.take(35).join(', ')}
Ví hiện có: ${walletNames.take(15).join(', ')}
Văn bản OCR cục bộ (hỗ trợ đối chiếu):
${localOcrRaw.fullText.trim().isEmpty ? '(Không đọc được chữ cục bộ — hãy đọc trực tiếp từ ảnh)' : localOcrRaw.fullText.trim().substring(0, localOcrRaw.fullText.trim().length > 2600 ? 2600 : localOcrRaw.fullText.trim().length)}
''';

    onStage?.call('AI đang phân tích bill & số tiền...');
    MultiAiJsonResult? aiRes;
    String? aiWarning;

    // 1. Primary path: Vision AI (image + OCR text)
    if (imageBytes != null && imageBytes.isNotEmpty) {
      try {
        aiRes = await client.postVisionJsonCompletion(
          systemPrompt: systemPrompt,
          userPrompt: userPrompt,
          imageBytes: imageBytes,
          mimeType: mimeType,
          temperature: 0.1,
          maxTokens: 900,
        );
      } catch (e) {
        aiWarning = AiProviderConfig.redactSecrets(
          e.toString(),
          client.slots.map((s) => s.apiKey),
        );
      }
    }

    // 2. Text-only AI fallback if Vision failed or image bytes unavailable,
    //    but we still have OCR text to analyze with AI.
    if (aiRes == null && localOcrRaw.fullText.trim().length >= 8) {
      try {
        onStage?.call('AI đang đối chiếu nội dung văn bản...');
        aiRes = await client.postJsonCompletion(
          systemPrompt: systemPrompt,
          userPrompt: userPrompt,
          temperature: 0.1,
          maxTokens: 700,
        );
        aiWarning = null;
      } catch (e) {
        aiWarning ??= AiProviderConfig.redactSecrets(
          e.toString(),
          client.slots.map((s) => s.apiKey),
        );
      }
    }

    if (aiRes == null) {
      if (localStockOrder != null) {
        return AiReceiptScanResult(
          parsed: ParsedReceiptResult(
            merchantOrTitle:
                '${localStockOrder.side == 'sell' ? 'Bán' : 'Mua'} ${localStockOrder.quantity ?? '?'} ${localStockOrder.symbol ?? 'CP'}',
            amountMinor: localStockOrder.grossAmountVnd,
            occurredAt: localStockOrder.occurredAt,
            confidence: localStockOrder.confidence,
            needsManualReview: localStockOrder.needsManualReview,
            sanitizedSnippet: localStockOrder.evidenceSnippet,
            matchedKeyword: 'Lệnh CK đã khớp',
            warningMessage: aiWarning != null
                ? 'AI tạm bận, đã dùng kết quả cục bộ.'
                : null,
            documentKind: ReceiptDocumentKind.stockTradeOrder,
            direction: localStockOrder.side == 'sell' ? 'income' : 'expense',
          ),
          documentKind: ReceiptDocumentKind.stockTradeOrder,
          direction: localStockOrder.side == 'sell' ? 'income' : 'expense',
          usedAi: false,
          rawOcrText: localOcrRaw.fullText,
          stockOrder: localStockOrder,
        );
      }
      return AiReceiptScanResult(
        parsed: ParsedReceiptResult(
          merchantOrTitle: localParsed.merchantOrTitle,
          amountMinor: localParsed.amountMinor,
          occurredAt: localParsed.occurredAt,
          confidence: localParsed.confidence,
          needsManualReview: localParsed.needsManualReview,
          sanitizedSnippet: localParsed.sanitizedSnippet,
          matchedKeyword: localParsed.matchedKeyword,
          warningMessage: localParsed.warningMessage ??
              (aiWarning != null
                  ? 'AI tạm bận, đã dùng kết quả cục bộ.'
                  : null),
          documentKind: localParsed.documentKind,
          direction: localParsed.direction,
        ),
        documentKind: localParsed.documentKind,
        direction: localParsed.direction,
        usedAi: false,
        rawOcrText: localOcrRaw.fullText,
      );
    }

    // Local 20% post-validation & privacy sanitization.
    onStage?.call('Đang kiểm tra độ chính xác & bảo mật...');
    final json = aiRes.json;
    var docKind =
        ReceiptDocumentKindX.fromWire(json['documentType']?.toString());
    if (docKind == ReceiptDocumentKind.unknown) {
      if (hint == ReceiptScanHint.stockTradeOrder) {
        docKind = ReceiptDocumentKind.stockTradeOrder;
      } else if (hint == ReceiptScanHint.transferBill) {
        docKind = ReceiptDocumentKind.transferBill;
      } else if (hint == ReceiptScanHint.shoppingReceipt) {
        docKind = ReceiptDocumentKind.shoppingReceipt;
      } else if (localStockOrder != null) {
        docKind = ReceiptDocumentKind.stockTradeOrder;
      } else {
        docKind = localParsed.documentKind;
      }
    }

    ParsedStockOrder? parsedStockOrder;
    if (docKind == ReceiptDocumentKind.stockTradeOrder || json['stockOrder'] is Map) {
      final rawOrd = json['stockOrder'] is Map ? json['stockOrder'] as Map : const {};
      final rawSide = (rawOrd['side'] ?? '').toString().trim().toLowerCase();
      final side = (rawSide == 'sell' || rawSide == 'ban' || rawSide == 'bán')
          ? 'sell'
          : (rawSide == 'buy' || rawSide == 'mua'
              ? 'buy'
              : (localStockOrder?.side ?? 'buy'));
      final rawSym = (rawOrd['symbol'] ?? '').toString().trim().toUpperCase();
      final sym = rawSym.isNotEmpty && rawSym != 'NULL'
          ? rawSym
          : localStockOrder?.symbol;
      final qty = (rawOrd['quantity'] is num
              ? (rawOrd['quantity'] as num).round()
              : int.tryParse('${rawOrd['quantity'] ?? ''}')) ??
          localStockOrder?.quantity;
      int? priceVnd;
      final rawPrice = rawOrd['priceVnd'];
      if (rawPrice is num && rawPrice > 0) {
        priceVnd = rawPrice < 500
            ? (rawPrice * 1000).round()
            : rawPrice.round();
      } else if (rawPrice != null) {
        priceVnd = VnStockOrderPostProcessor.normalizeStockPriceToVnd('$rawPrice');
      }
      priceVnd ??= localStockOrder?.priceVnd;
      final feeVnd = (rawOrd['feeVnd'] is num
              ? (rawOrd['feeVnd'] as num).round()
              : null) ??
          localStockOrder?.feeVnd;
      final taxVnd = (rawOrd['taxVnd'] is num
              ? (rawOrd['taxVnd'] as num).round()
              : null) ??
          localStockOrder?.taxVnd;
      final rawBroker = (rawOrd['broker'] ?? '').toString().trim().toLowerCase();
      final broker = (rawBroker.isNotEmpty && rawBroker != 'null')
          ? rawBroker
          : localStockOrder?.brokerBrandId;
      final orderTime = _parseDateTime(
        rawOrd['occurredAt'] ?? json['occurredAt'],
        localStockOrder?.occurredAt ?? localParsed.occurredAt,
      );
      final grossVnd = (qty != null && qty > 0 && priceVnd != null && priceVnd > 0)
          ? qty * priceVnd
          : localStockOrder?.grossAmountVnd;
      final complete = (sym ?? '').isNotEmpty && (qty ?? 0) > 0 && (priceVnd ?? 0) > 0;
      parsedStockOrder = ParsedStockOrder(
        side: side,
        symbol: sym,
        quantity: qty,
        priceVnd: priceVnd,
        grossAmountVnd: grossVnd,
        feeVnd: feeVnd,
        taxVnd: taxVnd,
        brokerBrandId: broker,
        occurredAt: orderTime,
        confidence: complete ? 0.92 : 0.55,
        needsManualReview: !complete,
        evidenceSnippet: '${side == 'sell' ? 'Bán' : 'Mua'} ${qty ?? '?'} ${sym ?? '?'} @ ${priceVnd ?? '?'}đ',
      );
      docKind = ReceiptDocumentKind.stockTradeOrder;
    }

    var direction = (json['direction'] ?? '').toString().trim().toLowerCase();
    if (direction != 'income' && direction != 'expense') {
      direction = docKind == ReceiptDocumentKind.shoppingReceipt
          ? 'expense'
          : localParsed.direction;
    }

    final aiAmount = _parseValidAmount(json['amount']);
    final amountMinor = aiAmount ?? localParsed.amountMinor;

    var rawTitle = (json['title'] ?? '').toString().trim();
    if (rawTitle.isEmpty || rawTitle.toLowerCase() == 'null') {
      rawTitle = localParsed.merchantOrTitle;
    }
    rawTitle = _sanitizeText(rawTitle, maxLen: 64);

    var rawNote = (json['note'] ?? '').toString().trim();
    if (rawNote.toLowerCase() == 'null') rawNote = '';
    final cleanNote = rawNote.isNotEmpty
        ? _sanitizeText(rawNote, maxLen: 180)
        : localParsed.sanitizedSnippet;

    final occurredAt = _parseDateTime(json['occurredAt'], localParsed.occurredAt);
    final rawCat = (json['category'] ?? '').toString().trim();
    final categoryHint =
        (rawCat.isEmpty || rawCat.toLowerCase() == 'null') ? null : rawCat;

    final rawConf = json['confidence'];
    final parsedConf = rawConf is num
        ? rawConf.toDouble()
        : (double.tryParse('$rawConf') ?? 0.88);
    final confidence = amountMinor != null && amountMinor > 0
        ? parsedConf.clamp(0.45, 0.99)
        : parsedConf.clamp(0.15, 0.55);

    final needsReview = amountMinor == null || amountMinor <= 0 || confidence < 0.6;

    final mergedParsed = ParsedReceiptResult(
      merchantOrTitle: rawTitle,
      amountMinor: amountMinor,
      occurredAt: occurredAt,
      confidence: confidence,
      needsManualReview: needsReview,
      sanitizedSnippet: cleanNote,
      matchedKeyword: docKind == ReceiptDocumentKind.stockTradeOrder
          ? 'Lệnh CK đã khớp (${aiRes.providerLabel})'
          : (docKind == ReceiptDocumentKind.transferBill
              ? 'Bill chuyển khoản (${aiRes.providerLabel})'
              : (docKind == ReceiptDocumentKind.shoppingReceipt
                  ? 'Hóa đơn mua sắm (${aiRes.providerLabel})'
                  : 'AI (${aiRes.providerLabel})')),
      warningMessage:
          needsReview ? 'Vui lòng kiểm tra lại số tiền trước khi lưu.' : null,
      documentKind: docKind,
      direction: parsedStockOrder != null
          ? (parsedStockOrder.side == 'sell' ? 'income' : 'expense')
          : direction,
    );

    return AiReceiptScanResult(
      parsed: mergedParsed,
      documentKind: docKind,
      direction: parsedStockOrder != null
          ? (parsedStockOrder.side == 'sell' ? 'income' : 'expense')
          : direction,
      suggestedCategoryHint: categoryHint,
      cleanNote: cleanNote,
      usedAi: true,
      providerLabel: aiRes.providerLabel,
      modelUsed: aiRes.model,
      rawOcrText: localOcrRaw.fullText,
      stockOrder: parsedStockOrder,
    );
  }

  static int? _parseValidAmount(dynamic raw) {
    if (raw == null) return null;
    int? parsed;
    if (raw is num) {
      parsed = raw.abs().round();
    } else {
      final str = raw.toString().trim();
      if (str.isEmpty || str.toLowerCase() == 'null') return null;
      final repair = VnReceiptPostProcessor.repairNumericToken(str);
      if (repair != null) {
        parsed = repair;
      } else {
        final digits = str.replaceAll(RegExp(r'[^0-9]'), '');
        parsed = int.tryParse(digits);
      }
    }
    if (parsed == null || parsed < _minValidVnd || parsed > _maxValidVnd) {
      return null;
    }
    return parsed;
  }

  static DateTime _parseDateTime(dynamic raw, DateTime fallback) {
    if (raw == null) return fallback;
    final str = raw.toString().trim();
    if (str.isEmpty || str.toLowerCase() == 'null') return fallback;
    final iso = DateTime.tryParse(str);
    if (iso != null && iso.year >= 2020 && iso.year <= 2035) {
      return iso.isUtc ? iso.toLocal() : iso;
    }
    return fallback;
  }

  static String _sanitizeText(String raw, {required int maxLen}) {
    final sanitized = NotificationSanitizer.sanitizeSnippet(raw) ?? raw;
    final trimmed = sanitized.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (trimmed.length <= maxLen) return trimmed;
    return '${trimmed.substring(0, maxLen - 1).trim()}…';
  }

  static String _inferMimeType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }
}
