/// Pure-Dart text cleaner & Vietnamese spoken-number parser used before
/// local matching and low-token LLM summarization.
class VoiceTextCleaner {
  const VoiceTextCleaner._();

  static const String _sep = r'[\s,.!?;:]';

  static final List<RegExp> _fillerPatterns = [
    RegExp(
      '(^|$_sep)(nói chung là|mà kiểu như|mà kiểu|kiểu như là|kiểu như)(?=\$|$_sep)',
      caseSensitive: false,
      unicode: true,
    ),
    RegExp(
      '(^|$_sep)(ừm|ờm|à|ờ|ừ|ơ|ê|kiểu|ấy)(?=\$|$_sep)',
      caseSensitive: false,
      unicode: true,
    ),
    RegExp(
      '(^|$_sep)(thì|là)(?=\$|$_sep)',
      caseSensitive: false,
      unicode: true,
    ),
  ];

  /// Removes Vietnamese hesitation/filler tokens while preserving brands,
  /// items, amounts, and wallet names.
  static String clean(String raw) {
    var text = raw.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();
    if (text.isEmpty) return '';

    for (final pattern in _fillerPatterns) {
      // Loop until fixed point so consecutive fillers ("ờ ừm thì") are all stripped.
      String prev;
      do {
        prev = text;
        text = text.replaceAllMapped(pattern, (m) => '${m.group(1) ?? ''} ');
      } while (text != prev);
    }

    text = text
        .replaceAll(RegExp(r'\s+([,.!?;:])'), r'$1')
        .replaceAll(RegExp(r'[,.]{2,}'), ',')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .replaceAll(RegExp(r'^[\s,.;:]+|[\s,.;:]+$'), '')
        .trim();

    if (text.isEmpty) return '';
    return text[0].toUpperCase() + text.substring(1);
  }

  static const Map<String, int> _digitWords = {
    'không': 0,
    'khong': 0,
    'một': 1,
    'mot': 1,
    'mốt': 1,
    'hai': 2,
    'ba': 3,
    'bốn': 4,
    'bon': 4,
    'tư': 4,
    'năm': 5,
    'nam': 5,
    'lăm': 5,
    'lam': 5,
    'nhăm': 5,
    'sáu': 6,
    'sau': 6,
    'bảy': 7,
    'bay': 7,
    'bẩy': 7,
    'tám': 8,
    'tam': 8,
    'chín': 9,
    'chin': 9,
  };

  /// Parses common Vietnamese spoken or shorthand currency amounts into VND integer.
  /// Examples:
  /// - `"100 nghìn"` -> `100000`
  /// - `"một trăm nghìn"` -> `100000`
  /// - `"1 triệu rưỡi"` -> `1500000`
  /// - `"2 trăm rưỡi"` -> `250000`
  /// - `"50k"` -> `50000`
  /// - `"100 cành"` -> `100000`
  /// - `"2 củ"` -> `2000000`
  /// - `"5 chục"` -> `50000`
  /// - `"100.000đ"` -> `100000`
  static int? extractAmountVnd(String input) {
    final lower = input.toLowerCase().trim();
    if (lower.isEmpty) return null;

    // 1. Compound numeric with "rưỡi" (e.g. "1 triệu rưỡi", "2 trăm rưỡi", "1 củ rưỡi")
    final halfNumRegex = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(triệu|trieu|củ|cu|tr|tỷ|ty|trăm|tram|nghìn|nghin|ngàn|ngan|k|cành|canh|lít|lit)\s+rưỡi|(\d+(?:[.,]\d+)?)\s*(triệu|trieu|củ|cu|tr|tỷ|ty|trăm|tram|nghìn|nghin|ngàn|ngan|k|cành|canh|lít|lit)\s+ruoi',
      caseSensitive: false,
      unicode: true,
    );
    final halfNumMatch = halfNumRegex.firstMatch(lower);
    if (halfNumMatch != null) {
      final numStr = (halfNumMatch.group(1) ?? halfNumMatch.group(3) ?? '')
          .replaceAll(',', '.');
      final unit = (halfNumMatch.group(2) ?? halfNumMatch.group(4) ?? '').toLowerCase();
      final base = double.tryParse(numStr);
      if (base != null && base > 0) {
        final mult = _unitMultiplier(unit, isHalfContext: true);
        return ((base + 0.5) * mult).round();
      }
    }

    // 2. Spoken word + "rưỡi" (e.g. "một triệu rưỡi", "hai trăm rưỡi")
    final halfWordRegex = RegExp(
      r'(?:^|[\s,.!?;:])(một|mot|hai|ba|bốn|bon|năm|nam|sáu|sau|bảy|bay|tám|tam|chín|chin)\s+(triệu|trieu|củ|cu|trăm|tram|lít|lit|chục|chuc)\s+(?:rưỡi|ruoi)(?=$|[\s,.!?;:])',
      caseSensitive: false,
      unicode: true,
    );
    final halfWordMatch = halfWordRegex.firstMatch(lower);
    if (halfWordMatch != null) {
      final d = _digitWords[halfWordMatch.group(1)!];
      final unit = halfWordMatch.group(2)!;
      if (d != null && d > 0) {
        final mult = _unitMultiplier(unit, isHalfContext: true);
        return ((d + 0.5) * mult).round();
      }
    }

    // 3. Explicit numeric + Vietnamese unit (e.g. "100 nghìn", "50k", "1.5 triệu", "100 cành", "5 chục", "2 củ")
    final numUnitRegex = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(tỷ|ty|triệu|trieu|củ|cu|tr|trăm|tram|lít|lit|chục|chuc|nghìn|nghin|ngàn|ngan|k|cành|canh)(?=$|[\s,.!?;:])',
      caseSensitive: false,
      unicode: true,
    );
    final numUnitMatch = numUnitRegex.firstMatch(lower);
    if (numUnitMatch != null) {
      final rawNum = numUnitMatch.group(1)!;
      final unit = numUnitMatch.group(2)!.toLowerCase();
      final val = double.tryParse(rawNum.replaceAll(',', '.'));
      if (val != null && val > 0) {
        final mult = _unitMultiplier(unit);
        // Handle "1 triệu 5" / "1 củ 2"
        final after = lower.substring(numUnitMatch.end);
        final tailMatch = RegExp(r'^\s*(\d)\b').firstMatch(after);
        var total = (val * mult).round();
        if (tailMatch != null && mult >= 1000000) {
          final tailDigit = int.tryParse(tailMatch.group(1)!) ?? 0;
          total += tailDigit * (mult ~/ 10);
        }
        return total;
      }
    }

    // 4. Full formatted VND digits (e.g. "100.000", "100,000đ", "150000")
    final formattedRegex = RegExp(
      r'(?:^|[\s,.!?;:])(\d{1,3}(?:[.,]\d{3})+)\s*(?:đ|d|vnd|vnđ)?(?=$|[\s,.!?;:])',
      caseSensitive: false,
      unicode: true,
    );
    final formattedMatch = formattedRegex.firstMatch(lower);
    if (formattedMatch != null) {
      final digits = formattedMatch.group(1)!.replaceAll(RegExp(r'[.,]'), '');
      final val = int.tryParse(digits);
      if (val != null && val > 0) return val;
    }

    // 5. Spoken Vietnamese number phrase (e.g. "một trăm nghìn", "hai mươi lăm nghìn", "năm mươi ngàn", "hai triệu")
    final spokenVal = _parseSpokenVietnameseAmount(lower);
    if (spokenVal != null && spokenVal > 0) return spokenVal;

    // 6. Plain large integer >= 1000 (e.g. "100000", "50000đ")
    final plainIntRegex = RegExp(
      r'(?:^|[\s,.!?;:])(\d{4,10})\s*(?:đ|d|vnd|vnđ)?(?=$|[\s,.!?;:])',
      caseSensitive: false,
      unicode: true,
    );
    final plainIntMatch = plainIntRegex.firstMatch(lower);
    if (plainIntMatch != null) {
      final val = int.tryParse(plainIntMatch.group(1)!);
      if (val != null && val >= 1000) return val;
    }

    return null;
  }

  static int _unitMultiplier(String unit, {bool isHalfContext = false}) {
    switch (unit) {
      case 'tỷ':
      case 'ty':
        return 1000000000;
      case 'triệu':
      case 'trieu':
      case 'củ':
      case 'cu':
      case 'tr':
        return 1000000;
      case 'trăm':
      case 'tram':
      case 'lít':
      case 'lit':
        return isHalfContext ? 100000 : 100000;
      case 'chục':
      case 'chuc':
        return 10000;
      case 'nghìn':
      case 'nghin':
      case 'ngàn':
      case 'ngan':
      case 'k':
      case 'cành':
      case 'canh':
      default:
        return 1000;
    }
  }

  static int? _parseSpokenVietnameseAmount(String lower) {
    final unitRegex = RegExp(
      r'((?:(?:một|mot|mốt|hai|ba|bốn|bon|tư|năm|nam|lăm|sáu|sau|bảy|bay|bẩy|tám|tam|chín|chin|mười|muoi|mươi|trăm|tram|linh|lẻ|le|rưỡi|ruoi)\s+){1,6})(triệu|trieu|củ|cu|nghìn|nghin|ngàn|ngan|cành|canh|lít|lit|chục|chuc)(?=$|[\s,.!?;:])',
      caseSensitive: false,
      unicode: true,
    );
    final match = unitRegex.firstMatch(lower);
    if (match == null) return null;

    final tokens = match
        .group(1)!
        .trim()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    final unit = match.group(2)!.toLowerCase();
    final number = _wordsToNumber(tokens);
    if (number == null || number <= 0) return null;
    return number * _unitMultiplier(unit);
  }

  static int? _wordsToNumber(List<String> tokens) {
    int total = 0;
    int current = 0;
    bool sawAny = false;

    for (final raw in tokens) {
      final t = raw.toLowerCase();
      if (_digitWords.containsKey(t)) {
        current = _digitWords[t]!;
        sawAny = true;
      } else if (t == 'mười' || t == 'muoi') {
        total += 10;
        current = 0;
        sawAny = true;
      } else if (t == 'mươi') {
        total += (current == 0 ? 1 : current) * 10;
        current = 0;
        sawAny = true;
      } else if (t == 'trăm' || t == 'tram') {
        total += (current == 0 ? 1 : current) * 100;
        current = 0;
        sawAny = true;
      } else if (t == 'linh' || t == 'lẻ' || t == 'le') {
        continue;
      }
    }
    if (!sawAny) return null;
    return total + current;
  }
}
