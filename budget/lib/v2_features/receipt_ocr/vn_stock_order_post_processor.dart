import 'dart:math' as math;

import '../receipt_ocr/receipt_ocr_provider.dart';

/// Structured stock execution extracted from a Vietnam brokerage screenshot
/// (VPS SmartOne, TCBS TCInvest, SSI iBoard, DNSE EntradeX, VNDIRECT, MBS, Vietcap, HSC, FPTS).
class ParsedStockOrder {
  final String side; // 'buy' | 'sell'
  final String? symbol;
  final int? quantity;
  final int? priceVnd;
  final int? grossAmountVnd;
  final int? feeVnd;
  final int? taxVnd;
  final String? brokerBrandId;
  final DateTime occurredAt;
  final double confidence;
  final bool needsManualReview;
  final String evidenceSnippet;

  const ParsedStockOrder({
    required this.side,
    required this.symbol,
    required this.quantity,
    required this.priceVnd,
    this.grossAmountVnd,
    this.feeVnd,
    this.taxVnd,
    this.brokerBrandId,
    required this.occurredAt,
    required this.confidence,
    required this.needsManualReview,
    this.evidenceSnippet = '',
  });

  bool get isComplete =>
      (symbol ?? '').isNotEmpty &&
      (quantity ?? 0) > 0 &&
      (priceVnd ?? 0) > 0;
}

/// 0-token offline Vietnamese matched-stock-order OCR parser.
class VnStockOrderPostProcessor {
  const VnStockOrderPostProcessor._();

  static final RegExp _stockOrderSignals = RegExp(
    r'(kh[oớ]p\s*l[eệ]nh|l[eệ]nh\s*[đd][aã]\s*kh[oớ]p|gi[aá]\s*kh[oớ]p|kl\s*kh[oớ]p|'
    r'kh[oố]i\s*l[uư][oợ]ng\s*kh[oớ]p|m[aã]\s*(?:ck|c[oổ]\s*phi[eế]u|ch[uứ]ng\s*kho[aá]n)|'
    r's[oổ]\s*l[eệ]nh|th[oô]ng\s*b[aá]o\s*kh[oớ]p|smartone|tcinvest|entrade|iboard|dboard|'
    r'chi\s*ti[eế]t\s*l[eệ]nh|gi[aá]\s*tr[iị]\s*kh[oớ]p|t\+2(?:\.5)?|'
    r'\b(?:mua|b[aá]n)\b.{0,18}\b[A-Z]{3}\b)',
    caseSensitive: false,
  );

  static final RegExp _buyRegex = RegExp(
    r'(\bmua\b|\bl[eệ]nh\s*mua\b|\bbuy\b|kh[oớ]p\s*mua|\bm\s*:\s*[A-Z]{3})',
    caseSensitive: false,
  );
  static final RegExp _sellRegex = RegExp(
    r'(\bb[aá]n\b|\bl[eệ]nh\s*b[aá]n\b|\bsell\b|kh[oớ]p\s*b[aá]n|\bb\s*:\s*[A-Z]{3})',
    caseSensitive: false,
  );

  static const Set<String> _tickerNoise = {
    'MUA', 'BAN', 'BUY', 'SEL', 'VND', 'USD', 'ATO', 'ATC', 'PLO', 'HSX',
    'HNX', 'UPX', 'VAT', 'OTP', 'REF', 'STT', 'MIN', 'MAX', 'ALL', 'SUM',
    'AVG', 'FEE', 'TAX', 'LOI', 'GIA', 'SOI', 'LEN', 'KHO', 'PHI', 'THU',
    'CTY', 'CPH', 'TKP', 'TKQ', 'NGAY', 'GIO', 'THE', 'HOI', 'MOI',
    'DAT', 'CHO', 'HUY', 'LO', 'MP', 'MTL', 'MAK', 'MOK', 'PRO',
  };

  static const List<(String, String)> _brokerPatterns = [
    ('vps', 'vps|smartone'),
    ('tcbs', 'tcbs|tcinvest|techcom securities'),
    ('ssi', 'ssi|iboard'),
    ('dnse', 'dnse|entrade'),
    ('vndirect', 'vndirect|dboard|dstock|vnd'),
    ('mbs', 'mbs|mb securities'),
    ('vietcap', 'vietcap|vci|vcsc'),
    ('hsc', 'hsc|ho chi minh city securities'),
    ('fpts', 'fpts|eztrade'),
    ('shs', 'shs|shsmart'),
    ('vcbs', 'vcbs'),
    ('acbs', 'acbs'),
    ('bsc', 'bsc|bidv securities'),
    ('mirae-asset', 'mirae asset|masvn'),
    ('kis-vietnam', 'kis vietnam|kis'),
    ('pinetree', 'pinetree|alphatrading'),
    ('vpbanks', 'vpbanks|neo invest'),
  ];

  static bool looksLikeStockOrder(String fullText) {
    if (fullText.trim().length < 6) return false;
    var score = 0;
    if (_stockOrderSignals.hasMatch(fullText)) score += 2;
    if (RegExp(r'(kh[oố]i\s*l[uư][oợ]ng|s[oố]\s*l[uư][oợ]ng|\bkl\b|\bsl\b|\bqty\b)',
            caseSensitive: false)
        .hasMatch(fullText)) {
      score += 1;
    }
    if (RegExp(r'(gi[aá]\s*kh[oớ]p|gi[aá]\s*[đd][aặ]t|gi[aá]\s*tb|avg\s*price|\bprice\b)',
            caseSensitive: false)
        .hasMatch(fullText)) {
      score += 1;
    }
    if (detectBroker(fullText) != null) score += 1;
    if (_buyRegex.hasMatch(fullText) || _sellRegex.hasMatch(fullText)) score += 1;
    return score >= 3;
  }

  static String? detectBroker(String fullText) {
    final lower = fullText.toLowerCase();
    for (final (brandId, pattern) in _brokerPatterns) {
      if (RegExp('\\b(?:$pattern)\\b', caseSensitive: false).hasMatch(lower)) {
        return brandId;
      }
    }
    return null;
  }

  static ParsedStockOrder parseRawText(
    String text, {
    DateTime? now,
    Set<String>? knownSymbols,
  }) {
    final lines = text
        .split(RegExp(r'\r?\n'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return parse(
      ReceiptOcrRawResult(
        fullText: lines.join('\n'),
        lines: [
          for (var i = 0; i < lines.length; i++)
            ReceiptOcrLine(
              text: lines[i],
              normalizedY: lines.length <= 1 ? 0.5 : i / (lines.length - 1),
            ),
        ],
      ),
      now: now,
      knownSymbols: knownSymbols,
    );
  }

  static ParsedStockOrder parse(
    ReceiptOcrRawResult raw, {
    DateTime? now,
    Set<String>? knownSymbols,
  }) {
    final fallbackNow = (now ?? DateTime.now()).toLocal();
    final full = raw.fullText;
    final lines = raw.lines.map((l) => l.text.trim()).where((s) => s.isNotEmpty).toList();

    final isSell = _sellRegex.hasMatch(full) &&
        (!_buyRegex.hasMatch(full) ||
            full.toLowerCase().contains('lệnh bán') ||
            full.toLowerCase().contains('khớp bán'));
    final side = isSell ? 'sell' : 'buy';

    final symbol = _extractSymbol(lines, full, knownSymbols: knownSymbols);
    final qty = _extractQuantity(lines);
    final price = _extractUnitPriceVnd(lines, quantity: qty);
    final gross = _extractMoneyByLabel(
      lines,
      RegExp(
        r'(t[oổ]ng\s*gi[aá]\s*tr[iị]|gi[aá]\s*tr[iị]\s*kh[oớ]p|gi[aá]\s*tr[iị]\s*l[eệ]nh|th[aà]nh\s*ti[eề]n|th[uự]c\s*(?:nh[aậ]n|tr[aả])|t[oổ]ng\s*ti[eề]n)',
        caseSensitive: false,
      ),
    );
    final fee = _extractMoneyByLabel(
      lines,
      RegExp(r'(ph[ií]\s*(?:giao\s*d[iị]ch|mua|b[aá]n|gd|m[oô]i\s*gi[oớ]i)?|\bfee\b)',
          caseSensitive: false),
      allowSmall: true,
    );
    final tax = _extractMoneyByLabel(
      lines,
      RegExp(r'(thu[eế]\s*(?:tncn|b[aá]n|gd|chuy[eể]n\s*nh[uư][oợ]ng)?|\btax\b)',
          caseSensitive: false),
      allowSmall: true,
    );

    final resolvedGross = gross ??
        ((qty != null && qty > 0 && price != null && price > 0)
            ? qty * price
            : null);

    // Cross-check unit price if gross & qty were detected cleanly but price wasn't.
    final resolvedPrice = price ??
        ((resolvedGross != null && qty != null && qty > 0)
            ? (resolvedGross / qty).round()
            : null);

    final occurredAt = _extractDateTime(full, fallbackNow);
    final broker = detectBroker(full);

    double conf = 0.25;
    if (symbol != null) conf += 0.25;
    if (qty != null && qty > 0) conf += 0.20;
    if (resolvedPrice != null && resolvedPrice > 0) conf += 0.20;
    if (broker != null) conf += 0.05;
    conf = conf.clamp(0.0, 0.95);

    final needsReview = symbol == null ||
        qty == null ||
        qty <= 0 ||
        resolvedPrice == null ||
        resolvedPrice <= 0;

    final snippet = [
      side == 'sell' ? 'Bán' : 'Mua',
      if (qty != null) '$qty',
      symbol ?? '?',
      if (resolvedPrice != null) '@ $resolvedPriceđ',
      if (broker != null) '(${broker.toUpperCase()})',
    ].join(' ');

    return ParsedStockOrder(
      side: side,
      symbol: symbol,
      quantity: qty,
      priceVnd: resolvedPrice,
      grossAmountVnd: resolvedGross,
      feeVnd: fee,
      taxVnd: tax,
      brokerBrandId: broker,
      occurredAt: occurredAt,
      confidence: conf,
      needsManualReview: needsReview,
      evidenceSnippet: snippet,
    );
  }

  static String? _extractSymbol(
    List<String> lines,
    String full, {
    Set<String>? knownSymbols,
  }) {
    // 1. Explicit label match: "Mã CK: FPT" / "Mã CP FPT" / "Mã: FPT" / "Symbol: VCB"
    final labelRegex = RegExp(
      r'\b(?:m[aã]\s*(?:ck|cp|c[oổ]\s*phi[eế]u|ch[uứ]ng\s*kho[aá]n)|m[aã]\s*[:\-]|symbol\s*[:\-]?|ticker\s*[:\-]?)\s*[:\-]?\s*([A-Z][A-Z0-9]{2})\b',
      caseSensitive: false,
    );
    for (final line in lines) {
      final m = labelRegex.firstMatch(line);
      if (m != null) {
        final cand = m.group(1)!.toUpperCase();
        if (!_tickerNoise.contains(cand)) return cand;
      }
    }

    // 2. Match next to buy/sell keyword: "MUA FPT" / "Khớp lệnh bán HPG"
    final sideTickerRegex = RegExp(
      r'\b(?:mua|b[aá]n|buy|sell)\s+(?:cp\s+|ck\s+)?([A-Za-z][A-Za-z0-9]{2})\b',
      caseSensitive: false,
    );
    for (final sideMatch in sideTickerRegex.allMatches(full)) {
      final rawCand = sideMatch.group(1)!;
      if (rawCand != rawCand.toUpperCase()) continue;
      if (!_tickerNoise.contains(rawCand) &&
          (knownSymbols == null || knownSymbols.isEmpty || knownSymbols.contains(rawCand))) {
        return rawCand;
      }
    }

    // 3. Scan standalone 3-letter uppercase tokens validated against knownSymbols
    if (knownSymbols != null && knownSymbols.isNotEmpty) {
      final tokenRegex = RegExp(r'\b([A-Z][A-Z0-9]{2})\b');
      for (final line in lines.take(math.min(lines.length, 10))) {
        for (final m in tokenRegex.allMatches(line)) {
          final cand = m.group(1)!;
          if (!_tickerNoise.contains(cand) && knownSymbols.contains(cand)) {
            return cand;
          }
        }
      }
    }

    // 4. Fallback: first clean 3-letter uppercase token on lines 1-6
    final upperToken = RegExp(r'\b([A-Z]{3})\b');
    for (final line in lines.take(math.min(lines.length, 6))) {
      for (final m in upperToken.allMatches(line)) {
        final cand = m.group(1)!;
        if (!_tickerNoise.contains(cand)) return cand;
      }
    }
    return null;
  }

  static int? _extractQuantity(List<String> lines) {
    final labelRegex = RegExp(
      r'(?:kl\s*kh[oớ]p|kh[oố]i\s*l[uư][oợ]ng(?:\s*kh[oớ]p)?|s[oố]\s*l[uư][oợ]ng|\bkl\b|\bsl\b|\bqty\b|\bquantity\b)',
      caseSensitive: false,
    );
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (!labelRegex.hasMatch(line)) continue;
      final candidate = _parseFirstInt(line) ??
          (i + 1 < lines.length ? _parseFirstInt(lines[i + 1]) : null);
      if (candidate != null && candidate > 0 && candidate <= 10000000) {
        return candidate;
      }
    }
    // Inline e.g. "500 cp" / "1,000 cổ phiếu"
    final cpRegex = RegExp(r'([0-9][0-9.,]*)\s*(?:cp|c[oổ]\s*phi[eế]u|shares?)\b',
        caseSensitive: false);
    for (final line in lines) {
      final m = cpRegex.firstMatch(line);
      if (m != null) {
        final v = _parseIntLoose(m.group(1)!);
        if (v != null && v > 0 && v <= 10000000) return v;
      }
    }
    return null;
  }

  static int? _extractUnitPriceVnd(List<String> lines, {int? quantity}) {
    final labelRegex = RegExp(
      r'(?:gi[aá]\s*kh[oớ]p(?:\s*tb)?|gi[aá]\s*trung\s*b[iì]nh|gi[aá]\s*tb|gi[aá]\s*[đd][aặ]t|avg\s*price|matched\s*price|\bgi[aá]\b|\bprice\b)',
      caseSensitive: false,
    );
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (RegExp(r'gi[aá]\s*tr[iị]', caseSensitive: false).hasMatch(line)) {
        continue;
      }
      if (!labelRegex.hasMatch(line)) continue;
      final raw = _parsePriceTokenVnd(line) ??
          (i + 1 < lines.length ? _parsePriceTokenVnd(lines[i + 1]) : null);
      if (raw != null && raw >= 100 && raw <= 5000000) {
        // Avoid accidentally picking total value when quantity > 1
        if (quantity != null && quantity > 10 && raw > 500000) {
          continue;
        }
        return raw;
      }
    }
    return null;
  }

  static int? _extractMoneyByLabel(
    List<String> lines,
    RegExp labelRegex, {
    bool allowSmall = false,
  }) {
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (!labelRegex.hasMatch(line)) continue;
      final val = _parseMoneyInt(line, allowSmall: allowSmall) ??
          (i + 1 < lines.length
              ? _parseMoneyInt(lines[i + 1], allowSmall: allowSmall)
              : null);
      if (val != null) return val;
    }
    return null;
  }

  /// Normalizes Vietnam stock price formats into VND:
  /// - `47.05` / `47,05` / `125.5` => `47050` / `125500` (thousand-VND board format)
  /// - `47,050` / `47.050` / `125500` => `47050` / `125500` (full VND format)
  static int? normalizeStockPriceToVnd(String rawToken) {
    final cleaned = rawToken.trim().replaceAll(RegExp(r'[^0-9.,]'), '');
    if (cleaned.isEmpty) return null;

    // Thousand-grouped VND: e.g. 47,050 or 125.500 or 1,250,000
    if (RegExp(r'^\d{1,3}(?:[.,]\d{3})+$').hasMatch(cleaned)) {
      return int.tryParse(cleaned.replaceAll(RegExp(r'[.,]'), ''));
    }
    // Decimal thousands format common on VN apps: e.g. 47.05, 47,05, 98.5, 11.25
    if (RegExp(r'^\d{1,3}[.,]\d{1,2}$').hasMatch(cleaned)) {
      final d = double.tryParse(cleaned.replaceAll(',', '.'));
      if (d == null || d <= 0) return null;
      return (d * 1000).round();
    }
    // Plain integer: e.g. 47050 -> VND; 47 -> 47,000 (VN stock price < 500 is thousands)
    final plain = int.tryParse(cleaned.replaceAll(RegExp(r'[.,]'), ''));
    if (plain == null || plain <= 0) return null;
    if (plain < 500) return plain * 1000;
    return plain;
  }

  static int? _parsePriceTokenVnd(String line) {
    final stripped = line
        .replaceAll(RegExp(r'\b\d{1,2}[/\-]\d{1,2}[/\-]\d{2,4}\b'), ' ')
        .replaceAll(RegExp(r'\b\d{1,2}:\d{2}(?::\d{2})?\b'), ' ');
    final m = RegExp(r'([0-9]+(?:[.,][0-9]+)*)').firstMatch(stripped);
    if (m == null) return null;
    return normalizeStockPriceToVnd(m.group(1)!);
  }

  static int? _parseFirstInt(String line) {
    final stripped = line
        .replaceAll(RegExp(r'\b\d{1,2}[/\-]\d{1,2}[/\-]\d{2,4}\b'), ' ')
        .replaceAll(RegExp(r'\b\d{1,2}:\d{2}(?::\d{2})?\b'), ' ');
    final m = RegExp(r'([0-9]+(?:[.,][0-9]{3})*)').firstMatch(stripped);
    if (m == null) return null;
    return _parseIntLoose(m.group(1)!);
  }

  static int? _parseMoneyInt(String line, {bool allowSmall = false}) {
    final stripped = line
        .replaceAll(RegExp(r'\b\d{1,2}[/\-]\d{1,2}[/\-]\d{2,4}\b'), ' ')
        .replaceAll(RegExp(r'\b\d{1,2}:\d{2}(?::\d{2})?\b'), ' ');
    final matches = RegExp(r'([0-9]+(?:[.,][0-9]+)*)').allMatches(stripped);
    for (final m in matches) {
      final token = m.group(1)!;
      // Ignore percentage numbers like "0.15%"
      final end = m.end;
      if (end < stripped.length && stripped[end] == '%') continue;
      final val = _parseIntLoose(token);
      if (val == null) continue;
      if (allowSmall ? val >= 0 : val >= 1000) return val;
    }
    return null;
  }

  static int? _parseIntLoose(String token) {
    var normalized = token.trim();
    if (RegExp(r'^\d{1,3}(?:,\d{3})+\.\d{2}$').hasMatch(normalized) ||
        RegExp(r'^\d{1,3}(?:\.\d{3})+,\d{2}$').hasMatch(normalized)) {
      normalized = normalized.substring(0, normalized.length - 3);
    }
    final digits = normalized.replaceAll(RegExp(r'[^0-9]'), '');
    return int.tryParse(digits);
  }

  static DateTime _extractDateTime(String full, DateTime fallback) {
    final dmy = RegExp(
      r'(\d{1,2})[/\-](\d{1,2})[/\-](\d{4})(?:\s+(\d{1,2}):(\d{2}))?',
    ).firstMatch(full);
    if (dmy != null) {
      final d = int.tryParse(dmy.group(1)!);
      final mo = int.tryParse(dmy.group(2)!);
      final y = int.tryParse(dmy.group(3)!);
      final hh = dmy.group(4) != null ? (int.tryParse(dmy.group(4)!) ?? 12) : fallback.hour;
      final mm = dmy.group(5) != null ? (int.tryParse(dmy.group(5)!) ?? 0) : fallback.minute;
      if (y != null &&
          mo != null &&
          d != null &&
          y >= 2020 &&
          y <= 2035 &&
          mo >= 1 &&
          mo <= 12 &&
          d >= 1 &&
          d <= 31) {
        return DateTime(y, mo, d, hh, mm);
      }
    }
    return fallback;
  }
}
