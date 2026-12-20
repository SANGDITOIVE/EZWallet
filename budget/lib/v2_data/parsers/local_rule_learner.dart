import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'bank_rule_engine.dart';
import 'notification_sanitizer.dart';
import 'structural_fingerprint.dart';
import 'vn_bank_regex_parser.dart';

/// A locally learned structural anchor rule inferred from a user's manual
/// correction of a bank notification transaction.
class LocalLearnedBankRule {
  final String id;
  final String packageName;
  final String direction; // expense | income
  final String prefixAnchor;
  final String suffixAnchor;
  final int hitCount;
  final int updatedAtMs;

  const LocalLearnedBankRule({
    required this.id,
    required this.packageName,
    required this.direction,
    required this.prefixAnchor,
    required this.suffixAnchor,
    required this.hitCount,
    required this.updatedAtMs,
  });

  bool get isActive => hitCount >= LocalRuleLearner.activationHitThreshold;

  LocalLearnedBankRule copyWith({
    int? hitCount,
    int? updatedAtMs,
  }) {
    return LocalLearnedBankRule(
      id: id,
      packageName: packageName,
      direction: direction,
      prefixAnchor: prefixAnchor,
      suffixAnchor: suffixAnchor,
      hitCount: hitCount ?? this.hitCount,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'packageName': packageName,
        'direction': direction,
        'prefixAnchor': prefixAnchor,
        'suffixAnchor': suffixAnchor,
        'hitCount': hitCount,
        'updatedAtMs': updatedAtMs,
      };

  static LocalLearnedBankRule? tryFromJson(Map<String, dynamic> json) {
    final id = (json['id'] ?? '').toString().trim();
    final pkg = (json['packageName'] ?? '').toString().trim();
    final dir = (json['direction'] ?? '').toString().trim();
    if (id.isEmpty || pkg.isEmpty || (dir != 'expense' && dir != 'income')) {
      return null;
    }
    return LocalLearnedBankRule(
      id: id,
      packageName: pkg,
      direction: dir,
      prefixAnchor: (json['prefixAnchor'] ?? '').toString(),
      suffixAnchor: (json['suffixAnchor'] ?? '').toString(),
      hitCount: (json['hitCount'] as num?)?.toInt() ?? 1,
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Local self-healing learner (Programming by Example).
/// Aligns user-corrected amount & direction back onto the sanitized bank
/// notification snippet, extracts safe structural anchors, and activates
/// locally once observed >= 2 times.
class LocalRuleLearner {
  const LocalRuleLearner._();

  static const String prefKey = 'local_learned_bank_rules_v1';
  static const int activationHitThreshold = 2;
  static const int maxStoredRules = 60;

  static List<LocalLearnedBankRule> loadRules(SharedPreferences? prefs) {
    if (prefs == null) return const [];
    final raw = prefs.getString(prefKey);
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(LocalLearnedBankRule.tryFromJson)
          .whereType<LocalLearnedBankRule>()
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<void> saveRules(
    SharedPreferences? prefs,
    List<LocalLearnedBankRule> rules,
  ) async {
    if (prefs == null) return;
    final trimmed = rules.length > maxStoredRules
        ? rules.sublist(rules.length - maxStoredRules)
        : rules;
    await prefs.setString(
      prefKey,
      jsonEncode(trimmed.map((e) => e.toJson()).toList()),
    );
  }

  /// Attempts to learn or reinforce a local anchor rule from a user correction.
  /// Returns the updated rule if a clean, unambiguous alignment was found.
  static Future<LocalLearnedBankRule?> learnFromCorrection({
    required SharedPreferences? prefs,
    required String packageName,
    required String rawSnippet,
    required int correctedAmountMinor,
    required String correctedDirection,
    DateTime? nowUtc,
  }) async {
    final pkg = packageName.trim().toLowerCase();
    if (pkg.isEmpty || correctedAmountMinor <= 0) return null;
    if (correctedDirection != 'expense' && correctedDirection != 'income') {
      return null;
    }
    if (NotificationSanitizer.containsOtp(rawSnippet) ||
        NotificationSanitizer.isPromotionalSpam(rawSnippet)) {
      return null;
    }

    final withoutBalance = BankRuleEngine.instance.stripBalances(rawSnippet);
    final variants = _formatAmountVariants(correctedAmountMinor);

    int matchStart = -1;
    int matchEnd = -1;
    int matchCount = 0;

    for (final variant in variants) {
      final re = RegExp('(?<!\\d)${RegExp.escape(variant)}(?!\\d)');
      final matches = re.allMatches(withoutBalance).toList();
      if (matches.isNotEmpty) {
        matchCount += matches.length;
        if (matchStart == -1) {
          matchStart = matches.first.start;
          matchEnd = matches.first.end;
        }
      }
    }

    // Reject if not found or ambiguous (appears multiple times in the snippet).
    if (matchCount != 1 || matchStart < 0) return null;

    final prefixRaw = withoutBalance.substring(0, matchStart);
    final suffixRaw = withoutBalance.substring(matchEnd);

    final prefixAnchor = _extractSafeAnchor(prefixRaw, fromEnd: true);
    final suffixAnchor = _extractSafeAnchor(suffixRaw, fromEnd: false);

    // Require at least one meaningful structural anchor so we never learn a
    // wildcard rule.
    if (prefixAnchor.isEmpty && suffixAnchor.isEmpty) return null;

    final ruleId = '$pkg|$correctedDirection|$prefixAnchor|$suffixAnchor';
    final nowMs = (nowUtc ?? DateTime.now().toUtc()).millisecondsSinceEpoch;
    final existing = loadRules(prefs).toList();
    final idx = existing.indexWhere((r) => r.id == ruleId);

    LocalLearnedBankRule updated;
    if (idx >= 0) {
      updated = existing[idx].copyWith(
        hitCount: existing[idx].hitCount + 1,
        updatedAtMs: nowMs,
      );
      existing[idx] = updated;
    } else {
      updated = LocalLearnedBankRule(
        id: ruleId,
        packageName: pkg,
        direction: correctedDirection,
        prefixAnchor: prefixAnchor,
        suffixAnchor: suffixAnchor,
        hitCount: 1,
        updatedAtMs: nowMs,
      );
      existing.add(updated);
    }

    await saveRules(prefs, existing);
    return updated;
  }

  /// Matches an incoming notification body (with balances stripped) against
  /// activated (`hitCount >= 2`) locally learned rules for [packageName].
  static LocalLearnedBankRuleMatch? matchFromRules({
    required List<LocalLearnedBankRule> rules,
    required String packageName,
    required String bodyWithoutBalance,
  }) {
    final pkg = packageName.trim().toLowerCase();
    if (pkg.isEmpty || rules.isEmpty) return null;

    final candidates = rules
        .where((r) => r.packageName == pkg && r.isActive)
        .toList()
      ..sort((a, b) => b.hitCount.compareTo(a.hitCount));

    for (final rule in candidates) {
      final prefixPattern = rule.prefixAnchor.isNotEmpty
          ? '${_anchorToRegex(rule.prefixAnchor)}\\s*'
          : '';
      final suffixPattern = rule.suffixAnchor.isNotEmpty
          ? '\\s*${_anchorToRegex(rule.suffixAnchor)}'
          : '';
      const amountGroup = r'(\d{1,3}(?:[.,]\d{3})+|\d{4,12})';
      try {
        final re = RegExp(
          '$prefixPattern$amountGroup$suffixPattern',
          caseSensitive: false,
        );
        final m = re.firstMatch(bodyWithoutBalance);
        if (m != null && m.groupCount >= 1) {
          final parsedAmt = VnBankRegexParser.parseVndDigits(m.group(1)!);
          if (parsedAmt != null && parsedAmt > 0) {
            return LocalLearnedBankRuleMatch(
              amountMinor: parsedAmt,
              direction: rule.direction,
              confidence: 0.86,
            );
          }
        }
      } catch (_) {}
    }
    return null;
  }

  static String _anchorToRegex(String anchor) {
    final parts = anchor
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .map(RegExp.escape)
        .toList();
    return parts.join(r'\s*');
  }

  static List<String> _formatAmountVariants(int amount) {
    final plain = amount.toString();
    final withDots = _insertThousandsSeparator(plain, '.');
    final withCommas = _insertThousandsSeparator(plain, ',');
    return {withDots, withCommas, plain}.toList();
  }

  static String _insertThousandsSeparator(String digits, String sep) {
    final buf = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final remaining = digits.length - i;
      if (i > 0 && remaining % 3 == 0) {
        buf.write(sep);
      }
      buf.write(digits[i]);
    }
    return buf.toString();
  }

  static String _extractSafeAnchor(String slice, {required bool fromEnd}) {
    final tokens = RegExp(r'[A-Za-zÀ-ỹ]+|[+:\-]')
        .allMatches(slice)
        .map((m) => m.group(0)!.toLowerCase())
        .toList();
    if (tokens.isEmpty) return '';

    final picked = <String>[];
    if (fromEnd) {
      for (int i = tokens.length - 1; i >= 0 && picked.length < 2; i--) {
        final t = tokens[i];
        if (StructuralFingerprint.structuralAllowlist.contains(t)) {
          picked.insert(0, t);
        } else {
          break;
        }
      }
    } else {
      for (int i = 0; i < tokens.length && picked.length < 2; i++) {
        final t = tokens[i];
        if (StructuralFingerprint.structuralAllowlist.contains(t)) {
          picked.add(t);
        } else {
          break;
        }
      }
    }
    return picked.join(' ').trim();
  }
}
