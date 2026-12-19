import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';

import '../../v2_core/ai/ai_receipt_scanner.dart' show ReceiptDocumentKind;
import '../../v2_data/parsers/notification_sanitizer.dart';
import 'receipt_ocr_provider.dart';

class ParsedReceiptResult {
  final String merchantOrTitle;
  final int? amountMinor;
  final DateTime occurredAt;
  final double confidence;
  final bool needsManualReview;
  final String sanitizedSnippet;
  final String? matchedKeyword;
  final String? warningMessage;
  final ReceiptDocumentKind documentKind;
  final String direction; // expense | income

  const ParsedReceiptResult({
    required this.merchantOrTitle,
    required this.amountMinor,
    required this.occurredAt,
    required this.confidence,
    required this.needsManualReview,
    required this.sanitizedSnippet,
    this.matchedKeyword,
    this.warningMessage,
    this.documentKind = ReceiptDocumentKind.shoppingReceipt,
    this.direction = 'expense',
  });
}

class _AmountMatch {
  final int amountMinor;
  final bool hasCurrencySuffix;
  final bool hasGroupingSeparator;
  final double normalizedY;
  final String rawLine;

  const _AmountMatch({
    required this.amountMinor,
    required this.hasCurrencySuffix,
    required this.hasGroupingSeparator,
    required this.normalizedY,
    required this.rawLine,
  });
}

/// 0-Token Vietnamese Thermal Receipt & Transfer Screenshot Post-Processor (Phase 5).
class VnReceiptPostProcessor {
  const VnReceiptPostProcessor._();

  static const int _minValidVnd = 1000;
  static const int _maxValidVnd = 1000000000;

  static final RegExp _excludedLineRegex = RegExp(
    r'(mst|m[aã]\s*s[oố]\s*thu[eế]|ma\s*so\s*thue|hotline|\b[đd]t\b|\btel\b|s[đd]t|\bfax\b|'
    r's[oố]\s*h[đd]|so\s*hd|m[aã]\s*gd|ma\s*gd|m[aã]\s*[đd][oơ]n|ma\s*don|h[oó]a\s*[đd][oơ]n\s*s[oố]|s[oố]\s*b[aà]n|'
    r'ti[eề]n\s*kh[aá]ch\s*[đd][uư]a|tien\s*khach\s*dua|kh[aá]ch\s*[đd][uư]a|khach\s*dua|ti[eề]n\s*m[aặ]t\s*[đd][uư]a|'
    r'ti[eề]n\s*th[uừ]a|tien\s*thua|ti[eề]n\s*th[oố]i|tien\s*thoi|\bchange\b|cash\s*tendered|'
    r'ti[eế]t\s*ki[eệ]m|tiet\s*kiem|gi[aả]m\s*gi[aá]|giam\s*gia|khuy[eế]n\s*m[aã]i|\bdiscount\b|\bvoucher\b|'
    r'[đd]i[eể]m\s*t[ií]ch\s*l[uũ]y|\bvat\b|thu[eế]\s*su[aấ]t|ph[ií]\s*giao\s*d[iị]ch|s[oố]\s*d[uư]|so\s*du)',
    caseSensitive: false,
  );

  static final List<(String, RegExp)> _tier1Keywords = [
    ('Tổng thanh toán', RegExp(r't[oổ]ng\s*(?:ti[eề]n\s*)?thanh\s*to[aá]n|tong\s*(?:tien\s*)?thanh\s*toan', caseSensitive: false)),
    ('Khách phải trả', RegExp(r'kh[aá]ch\s*ph[aả]i\s*tr[aả]|khach\s*phai\s*tra|ph[aả]i\s*thanh\s*to[aá]n|phai\s*thanh\s*toan', caseSensitive: false)),
    ('Tổng cộng', RegExp(r't[oổ]ng\s*c[oộ]ng|tong\s*cong|grand\s*total|total\s*due', caseSensitive: false)),
    ('Tổng tiền', RegExp(r't[oổ]ng\s*ti[eề]n|tong\s*tien', caseSensitive: false)),
  ];

  static final List<(String, RegExp)> _tier2Keywords = [
    ('Thành tiền', RegExp(r'th[aà]nh\s*ti[eề]n|thanh\s*tien', caseSensitive: false)),
    ('Cộng tiền hàng', RegExp(r'c[oộ]ng\s*ti[eề]n\s*h[aà]ng|cong\s*tien\s*hang', caseSensitive: false)),
    ('Số tiền', RegExp(r's[oố]\s*ti[eề]n|so\s*tien', caseSensitive: false)),
    ('Total', RegExp(r'\btotal\b|\bamount\b', caseSensitive: false)),
  ];

  static final RegExp _tableHeaderRegex = RegExp(
    r'(\bsl\b|s[oố]\s*l[uư][oợ]ng|[đd][oơ]n\s*gi[aá]|t[eê]n\s*h[aà]ng|m[aặ]t\s*h[aà]ng)',
    caseSensitive: false,
  );

  static final RegExp _transferSuccessRegex = RegExp(
    r'(giao\s*d[iị]ch\s*th[aà]nh\s*c[oô]ng|chuy[eể]n\s*ti[eề]n\s*th[aà]nh\s*c[oô]ng|thanh\s*to[aá]n\s*th[aà]nh\s*c[oô]ng|chuy[eể]n\s*kho[aả]n\s*th[aà]nh\s*c[oô]ng|'
    r'nh[aậ]n\s*ti[eề]n\s*th[aà]nh\s*c[oô]ng|bi[eê]n\s*lai\s*chuy[eể]n\s*(?:ti[eề]n|kho[aả]n)|t[aà]i\s*kho[aả]n\s*ngu[oồ]n|m[aã]\s*tham\s*chi[eế]u|napas\s*247)',
    caseSensitive: false,
  );

  static final RegExp _transferIncomeRegex = RegExp(
    r'(nh[aậ]n\s*[đd][uư][oợ]c\s*ti[eề]n|nh[aậ]n\s*ti[eề]n\s*th[aà]nh\s*c[oô]ng|ti[eề]n\s*v[aà]o|ho[aà]n\s*ti[eề]n\s*th[aà]nh\s*c[oô]ng|ng[uư][oờ]i\s*g[uử]i)',
    caseSensitive: false,
  );

  static final RegExp _recipientLineRegex = RegExp(
    r'^(?:t[eê]n\s*ng[uư][oờ]i\s*nh[aậ]n|ng[uư][oờ]i\s*nh[aậ]n|ng[uư][oờ]i\s*th[uụ]\s*h[uư][oở]ng|nguoi\s*nhan|[đd][eế]n|t[oớ]i)\s*[:\-]\s*(.+)$',
    caseSensitive: false,
  );

  static final RegExp _merchantNoiseRegex = RegExp(
    r'^(h[oó]a\s*[đd][oơ]n|hoa\s*don|phi[eế]u\s*(?:t[ií]nh\s*ti[eề]n|thanh\s*to[aá]n|thu)|bi[eê]n\s*lai|'
    r'receipt|invoice|giao\s*d[iị]ch|chuy[eể]n\s*(?:ti[eề]n|kho[aả]n)|thanh\s*to[aá]n|'
    r'(?:momo|vnpay|zalopay|shopeepay)\s+thanh\s*to[aá]n|'
    r'mst|m[aã]\s*s[oố]\s*thu[eế]|[đd][iị]a\s*ch[iỉ]|[đd]c\s*:|\btel\b|hotline|s[đd]t|'
    r'ng[aà]y\s*:|date\s*:|qu[aầ]y|thu\s*ng[aâ]n|nh[aâ]n\s*vi[eê]n)',
    caseSensitive: false,
  );

  // Matches candidate amount tokens preserving surrounding currency markers and OCR-confused characters
  // in numeric segments (O/o/Q -> 0, l/I/| -> 1, S/s -> 5, B -> 8).
  static final RegExp _amountCandidateRegex = RegExp(
    r'(?:^|[\s:=\-\+])([0-9OoQlI|SsB]+(?:[.,][0-9OoQlI|SsB]+)*)(?:\s*(vn[đd]|vnd|đ|₫|d|k))?(?=$|[\s,;)\]/])',
    caseSensitive: false,
  );

  static ParsedReceiptResult parseRawText(String text, {DateTime? now}) {
    final split = text
        .split(RegExp(r'\r?\n'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final lines = <ReceiptOcrLine>[];
    for (var i = 0; i < split.length; i++) {
      final ny = split.length <= 1 ? 0.5 : i / (split.length - 1);
      lines.add(ReceiptOcrLine(text: split[i], normalizedY: ny));
    }
    return parse(
      ReceiptOcrRawResult(
        fullText: split.join('\n'),
        lines: lines,
        requiresManualEntry: split.isEmpty,
      ),
      now: now,
    );
  }

  static ParsedReceiptResult parse(ReceiptOcrRawResult raw, {DateTime? now}) {
    final fallbackNow = (now ?? DateTime.now()).toLocal();
    final lines = raw.lines
        .where((l) => l.text.trim().isNotEmpty)
        .toList(growable: false);

    if (raw.requiresManualEntry || lines.isEmpty) {
      final msg = raw.errorMessage ?? 'v2.ocr.blurry_or_unreadable'.tr();
      return ParsedReceiptResult(
        merchantOrTitle: 'v2.ocr.receipt_needs_review'.tr(),
        amountMinor: null,
        occurredAt: fallbackNow,
        confidence: 0.0,
        needsManualReview: true,
        sanitizedSnippet: _sanitizeSnippet('v2.ocr.receipt_label'.tr(), msg),
        warningMessage: msg,
        documentKind: ReceiptDocumentKind.unknown,
        direction: 'expense',
      );
    }

    final occurredAt = _extractDateTime(lines, fallbackNow);
    final merchant = _extractMerchant(lines);

    final bottomTier1 = <_AmountMatch>[];
    final bottomTier2 = <_AmountMatch>[];
    final anyTier1 = <_AmountMatch>[];
    final anyTier2 = <_AmountMatch>[];
    final anyCurrencyNonExcluded = <_AmountMatch>[];
    final bottomAllNonExcluded = <_AmountMatch>[];
    final anyReliableNonExcluded = <_AmountMatch>[];

    String? bestKeywordTier1Bottom;
    String? bestKeywordTier2Bottom;
    String? bestKeywordTier1Any;
    String? bestKeywordTier2Any;

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final text = line.text.trim();
      final isExcluded = _excludedLineRegex.hasMatch(text);
      final isBottomHalf = line.normalizedY >= 0.45;
      final isTableHeader = _tableHeaderRegex.hasMatch(text);

      final directAmounts = _extractAmountsFromLine(text, line.normalizedY);

      final t1Label = _matchKeyword(text, _tier1Keywords);
      final t2Label = _matchKeyword(text, _tier2Keywords);

      // Handle wrapped thermal totals: keyword on line i, standalone amount on line i + 1
      List<_AmountMatch> keywordAmounts = directAmounts;
      if ((t1Label != null || t2Label != null) &&
          keywordAmounts.isEmpty &&
          !(isTableHeader && t2Label != null) &&
          i + 1 < lines.length) {
        final nextLine = lines[i + 1];
        if (!_excludedLineRegex.hasMatch(nextLine.text)) {
          keywordAmounts =
              _extractAmountsFromLine(nextLine.text.trim(), nextLine.normalizedY);
        }
      }

      if (!isExcluded) {
        if (t1Label != null && keywordAmounts.isNotEmpty) {
          anyTier1.addAll(keywordAmounts);
          bestKeywordTier1Any ??= t1Label;
          if (isBottomHalf) {
            bottomTier1.addAll(keywordAmounts);
            bestKeywordTier1Bottom ??= t1Label;
          }
        }
        if (t2Label != null &&
            !(isTableHeader && directAmounts.isEmpty) &&
            keywordAmounts.isNotEmpty) {
          anyTier2.addAll(keywordAmounts);
          bestKeywordTier2Any ??= t2Label;
          if (isBottomHalf) {
            bottomTier2.addAll(keywordAmounts);
            bestKeywordTier2Bottom ??= t2Label;
          }
        }

        for (final amt in directAmounts) {
          if (amt.hasCurrencySuffix) {
            anyCurrencyNonExcluded.add(amt);
          }
          if (isBottomHalf) {
            bottomAllNonExcluded.add(amt);
          }
          if (amt.hasCurrencySuffix || amt.hasGroupingSeparator) {
            anyReliableNonExcluded.add(amt);
          }
        }
      }
    }

    final isTransferReceipt = _transferSuccessRegex.hasMatch(raw.fullText);
    final isTransferIncome = isTransferReceipt &&
        _transferIncomeRegex.hasMatch(raw.fullText) &&
        !RegExp(r'chuy[eể]n\s*ti[eề]n\s*th[aà]nh\s*c[oô]ng|chuy[eể]n\s*kho[aả]n\s*th[aà]nh\s*c[oô]ng',
                caseSensitive: false)
            .hasMatch(raw.fullText);
    final documentKind = isTransferReceipt
        ? ReceiptDocumentKind.transferBill
        : ReceiptDocumentKind.shoppingReceipt;
    final direction = isTransferIncome ? 'income' : 'expense';

    _AmountMatch? picked;
    double confidence;
    bool needsReview = false;
    String? matchedKeyword;

    if (bottomTier1.isNotEmpty) {
      picked = _pickLargest(bottomTier1);
      confidence = 0.92;
      matchedKeyword = bestKeywordTier1Bottom;
    } else if (bottomTier2.isNotEmpty) {
      picked = _pickLargest(bottomTier2);
      confidence = 0.85;
      matchedKeyword = bestKeywordTier2Bottom;
    } else if (anyTier1.isNotEmpty) {
      picked = _pickLargest(anyTier1);
      confidence = 0.82;
      matchedKeyword = bestKeywordTier1Any;
    } else if (anyTier2.isNotEmpty) {
      picked = _pickLargest(anyTier2);
      confidence = 0.78;
      matchedKeyword = bestKeywordTier2Any;
    } else if (isTransferReceipt && anyCurrencyNonExcluded.isNotEmpty) {
      picked = _pickLargest(anyCurrencyNonExcluded);
      confidence = 0.80;
      matchedKeyword = 'v2.ocr.transfer_receipt'.tr();
    } else if (bottomAllNonExcluded.isNotEmpty) {
      picked = _pickLargest(bottomAllNonExcluded);
      confidence = 0.55;
      needsReview = true;
    } else if (anyReliableNonExcluded.isNotEmpty) {
      picked = _pickLargest(anyReliableNonExcluded);
      confidence = 0.42;
      needsReview = true;
    } else {
      picked = null;
      confidence = 0.20;
      needsReview = true;
    }

    final evidenceLine = picked?.rawLine ?? lines.first.text;
    final warning = needsReview
        ? (picked == null
            ? 'v2.ocr.no_total_found'.tr()
            : 'v2.ocr.low_confidence'.tr())
        : null;

    return ParsedReceiptResult(
      merchantOrTitle: merchant,
      amountMinor: picked?.amountMinor,
      occurredAt: occurredAt,
      confidence: confidence,
      needsManualReview: needsReview,
      sanitizedSnippet: _sanitizeSnippet(merchant, evidenceLine),
      matchedKeyword: matchedKeyword,
      warningMessage: warning,
      documentKind: documentKind,
      direction: direction,
    );
  }

  /// Repairs common thermal-printer OCR confusions strictly on candidate amount tokens
  /// containing at least 2 real digits so plain English/Vietnamese words stay untouched.
  static int? repairNumericToken(String rawNumberToken, {String? unitSuffix}) {
    final cleaned = rawNumberToken.trim();
    if (cleaned.isEmpty) return null;

    final realDigits = RegExp(r'[0-9]').allMatches(cleaned).length;
    final hasSeparators = cleaned.contains('.') || cleaned.contains(',');
    final suffixLower = (unitSuffix ?? '').trim().toLowerCase();
    final hasCurrency = suffixLower.isNotEmpty;
    if (realDigits == 0) return null;
    if (realDigits == 1 && !hasSeparators && !hasCurrency) return null;

    final mapped = _replaceOcrDigitLookalikes(cleaned);
    if (!RegExp(r'^[0-9.,]+$').hasMatch(mapped)) return null;

    if (!hasSeparators && !hasCurrency) {
      if (mapped.startsWith('0') && mapped.length >= 9) return null;
      // Reject long unformatted barcodes / receipt IDs (9+ digits without separators or currency)
      if (mapped.length >= 9) return null;
    }

    if (suffixLower == 'k') {
      final base = double.tryParse(mapped.replaceAll(',', '.'));
      if (base == null) return null;
      final val = (base * 1000).round();
      return (val >= _minValidVnd && val <= _maxValidVnd) ? val : null;
    }

    // Strip decimal `.00` or `,00` cents when formatted as e.g. 140,000.00
    var normalized = mapped;
    if (RegExp(r'^\d{1,3}(?:,\d{3})+\.\d{2}$').hasMatch(normalized)) {
      normalized = normalized.substring(0, normalized.length - 3);
    } else if (RegExp(r'^\d+\.\d{2}$').hasMatch(normalized) &&
        !normalized.contains(',')) {
      normalized = normalized.substring(0, normalized.length - 3);
    } else if (RegExp(r'^\d{1,3}(?:\.\d{3})+,\d{2}$').hasMatch(normalized)) {
      normalized = normalized.substring(0, normalized.length - 3);
    }

    // Reject obvious quantity expressions like "1.5" or "2.50" without currency/thousand structure
    if (!hasCurrency && RegExp(r'^\d{1,2}[.,]\d{1,2}$').hasMatch(normalized)) {
      return null;
    }

    final digitsOnly = normalized.replaceAll(RegExp(r'[.,]'), '');
    final parsed = int.tryParse(digitsOnly);
    if (parsed == null) return null;

    // Reject standalone calendar years (2020..2035) when lacking separators/currency
    if (!hasSeparators && !hasCurrency && parsed >= 2020 && parsed <= 2035) {
      return null;
    }

    if (parsed < _minValidVnd || parsed > _maxValidVnd) return null;
    return parsed;
  }

  static String _replaceOcrDigitLookalikes(String token) {
    final buf = StringBuffer();
    for (var i = 0; i < token.length; i++) {
      final ch = token[i];
      switch (ch) {
        case 'O':
        case 'o':
        case 'Q':
          buf.write('0');
          break;
        case 'l':
        case 'I':
        case '|':
          buf.write('1');
          break;
        case 'S':
        case 's':
          buf.write('5');
          break;
        case 'B':
          buf.write('8');
          break;
        default:
          buf.write(ch);
      }
    }
    return buf.toString();
  }

  static List<_AmountMatch> _extractAmountsFromLine(
    String line,
    double normalizedY,
  ) {
    // Strip date/time patterns so timestamps like 17/12/2026 or 14:35 aren't misread as amounts
    final withoutDates = line
        .replaceAll(RegExp(r'\b\d{1,2}[/\-]\d{1,2}[/\-]\d{2,4}\b'), ' ')
        .replaceAll(RegExp(r'\b\d{1,2}:\d{2}(?::\d{2})?\b'), ' ');

    final out = <_AmountMatch>[];
    for (final m in _amountCandidateRegex.allMatches(withoutDates)) {
      final token = m.group(1);
      if (token == null) continue;
      final suffix = m.group(2);
      final value = repairNumericToken(token, unitSuffix: suffix);
      if (value == null) continue;
      out.add(
        _AmountMatch(
          amountMinor: value,
          hasCurrencySuffix: suffix != null && suffix.trim().isNotEmpty,
          hasGroupingSeparator: token.contains('.') || token.contains(','),
          normalizedY: normalizedY,
          rawLine: line,
        ),
      );
    }
    return out;
  }

  static _AmountMatch _pickLargest(List<_AmountMatch> items) {
    return items.reduce((a, b) {
      if (a.amountMinor != b.amountMinor) {
        return a.amountMinor >= b.amountMinor ? a : b;
      }
      return a.normalizedY >= b.normalizedY ? a : b;
    });
  }

  static String? _matchKeyword(String text, List<(String, RegExp)> table) {
    for (final entry in table) {
      if (entry.$2.hasMatch(text)) return entry.$1;
    }
    return null;
  }

  static String _extractMerchant(List<ReceiptOcrLine> lines) {
    final isTransferReceipt =
        lines.any((l) => _transferSuccessRegex.hasMatch(l.text));

    if (isTransferReceipt) {
      for (final line in lines) {
        final match = _recipientLineRegex.firstMatch(line.text.trim());
        if (match != null) {
          final recipient = (match.group(1) ?? '').trim();
          if (recipient.length >= 2) {
            final clean = recipient.length > 60
                ? recipient.substring(0, 60).trim()
                : recipient;
            if (!NotificationSanitizer.containsOtp(clean)) {
              return clean;
            }
          }
        }
      }
    }

    final limit = math.min(lines.length, 5);
    for (var i = 0; i < limit; i++) {
      final candidate = lines[i].text.trim();
      if (candidate.length < 3) continue;
      if (_merchantNoiseRegex.hasMatch(candidate)) continue;
      if (_excludedLineRegex.hasMatch(candidate)) continue;
      if (RegExp(r'^[\d\s\-_=*./:+,]+$').hasMatch(candidate)) continue;
      if (RegExp(r'^[\d.,]+\s*(?:vn[đd]|vnd|đ|₫)?$', caseSensitive: false)
          .hasMatch(candidate)) {
        continue;
      }
      if (NotificationSanitizer.containsOtp(candidate)) continue;
      // Prefer top 3 lines strongly; lines 4-5 only if we found nothing in top 3
      return candidate.length > 60
          ? candidate.substring(0, 60).trim()
          : candidate;
    }
    return 'v2.ocr.receipt_needs_review'.tr();
  }

  static DateTime _extractDateTime(
    List<ReceiptOcrLine> lines,
    DateTime fallback,
  ) {
    final full = lines.map((l) => l.text).join('\n');

    final dmyHm = RegExp(
      r'([0-9OoIl]{1,2})[/\-]([0-9OoIl]{1,2})[/\-]([0-9OoIl]{4})\s+([0-9OoIl]{1,2}):([0-9OoIl]{2})(?::([0-9OoIl]{2}))?',
    ).firstMatch(full);
    if (dmyHm != null) {
      final d = int.tryParse(_replaceOcrDigitLookalikes(dmyHm.group(1)!));
      final mo = int.tryParse(_replaceOcrDigitLookalikes(dmyHm.group(2)!));
      final y = int.tryParse(_replaceOcrDigitLookalikes(dmyHm.group(3)!));
      final hh = int.tryParse(_replaceOcrDigitLookalikes(dmyHm.group(4)!));
      final mm = int.tryParse(_replaceOcrDigitLookalikes(dmyHm.group(5)!));
      final ss = dmyHm.group(6) != null
          ? int.tryParse(_replaceOcrDigitLookalikes(dmyHm.group(6)!)) ?? 0
          : 0;
      if (_validDateTime(y, mo, d, hh, mm, ss)) {
        return DateTime(y!, mo!, d!, hh!, mm!, ss);
      }
    }

    final hmDmy = RegExp(
      r'([0-9OoIl]{1,2}):([0-9OoIl]{2})(?::([0-9OoIl]{2}))?\s*[,\-]?\s*([0-9OoIl]{1,2})[/\-]([0-9OoIl]{1,2})[/\-]([0-9OoIl]{4})',
    ).firstMatch(full);
    if (hmDmy != null) {
      final hh = int.tryParse(_replaceOcrDigitLookalikes(hmDmy.group(1)!));
      final mm = int.tryParse(_replaceOcrDigitLookalikes(hmDmy.group(2)!));
      final ss = hmDmy.group(3) != null
          ? int.tryParse(_replaceOcrDigitLookalikes(hmDmy.group(3)!)) ?? 0
          : 0;
      final d = int.tryParse(_replaceOcrDigitLookalikes(hmDmy.group(4)!));
      final mo = int.tryParse(_replaceOcrDigitLookalikes(hmDmy.group(5)!));
      final y = int.tryParse(_replaceOcrDigitLookalikes(hmDmy.group(6)!));
      if (_validDateTime(y, mo, d, hh, mm, ss)) {
        return DateTime(y!, mo!, d!, hh!, mm!, ss);
      }
    }

    final ymdHm = RegExp(
      r'([0-9]{4})[/\-]([0-9]{1,2})[/\-]([0-9]{1,2})(?:\s+([0-9]{1,2}):([0-9]{2}))?',
    ).firstMatch(full);
    if (ymdHm != null) {
      final y = int.tryParse(ymdHm.group(1)!);
      final mo = int.tryParse(ymdHm.group(2)!);
      final d = int.tryParse(ymdHm.group(3)!);
      final hh = ymdHm.group(4) != null
          ? int.tryParse(ymdHm.group(4)!) ?? 12
          : 12;
      final mm = ymdHm.group(5) != null
          ? int.tryParse(ymdHm.group(5)!) ?? 0
          : 0;
      if (_validDateTime(y, mo, d, hh, mm, 0)) {
        return DateTime(y!, mo!, d!, hh, mm);
      }
    }

    final dmyOnly = RegExp(
      r'([0-9OoIl]{1,2})[/\-]([0-9OoIl]{1,2})[/\-]([0-9OoIl]{4})',
    ).firstMatch(full);
    if (dmyOnly != null) {
      final d = int.tryParse(_replaceOcrDigitLookalikes(dmyOnly.group(1)!));
      final mo = int.tryParse(_replaceOcrDigitLookalikes(dmyOnly.group(2)!));
      final y = int.tryParse(_replaceOcrDigitLookalikes(dmyOnly.group(3)!));
      if (_validDateTime(y, mo, d, fallback.hour, fallback.minute, 0)) {
        return DateTime(y!, mo!, d!, fallback.hour, fallback.minute);
      }
    }

    return fallback;
  }

  static bool _validDateTime(
    int? year,
    int? month,
    int? day,
    int? hour,
    int? minute,
    int? second,
  ) {
    if (year == null ||
        month == null ||
        day == null ||
        hour == null ||
        minute == null ||
        second == null) {
      return false;
    }
    return year >= 2020 &&
        year <= 2035 &&
        month >= 1 &&
        month <= 12 &&
        day >= 1 &&
        day <= 31 &&
        hour >= 0 &&
        hour <= 23 &&
        minute >= 0 &&
        minute <= 59 &&
        second >= 0 &&
        second <= 59;
  }

  static String _sanitizeSnippet(String merchant, String evidenceLine) {
    final combined = '$merchant | OCR: $evidenceLine';
    final sanitized = NotificationSanitizer.sanitizeSnippet(combined);
    if (sanitized == null) {
      return 'v2.ocr.redacted_snippet'.tr();
    }
    return sanitized.length > 160
        ? '${sanitized.substring(0, 157)}...'
        : sanitized;
  }
}
