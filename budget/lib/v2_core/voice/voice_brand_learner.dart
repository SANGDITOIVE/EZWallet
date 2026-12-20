import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../brands/brand_catalog.dart';

/// A single learned mapping from a normalized spoken STT phrase
/// (e.g. `"gho et 25"`, `"g hai muoi lam"`) to a brand/category.
class LearnedVoiceBrand {
  final String spokenKey;
  final String? brandId;
  final String displayName;
  final String? categoryPk;
  final int hits;
  final int updatedAtMs;

  const LearnedVoiceBrand({
    required this.spokenKey,
    this.brandId,
    required this.displayName,
    this.categoryPk,
    this.hits = 1,
    required this.updatedAtMs,
  });

  Map<String, dynamic> toJson() => {
        'k': spokenKey,
        if (brandId != null && brandId!.isNotEmpty) 'b': brandId,
        'n': displayName,
        if (categoryPk != null && categoryPk!.isNotEmpty) 'c': categoryPk,
        'h': hits,
        't': updatedAtMs,
      };

  factory LearnedVoiceBrand.fromJson(Map<String, dynamic> json) {
    return LearnedVoiceBrand(
      spokenKey: (json['k'] ?? '').toString(),
      brandId: (json['b'] as String?)?.trim().isNotEmpty == true
          ? (json['b'] as String).trim().toLowerCase()
          : null,
      displayName: (json['n'] ?? '').toString(),
      categoryPk: (json['c'] as String?)?.trim().isNotEmpty == true
          ? (json['c'] as String).trim()
          : null,
      hits: (json['h'] is int) ? json['h'] as int : 1,
      updatedAtMs: (json['t'] is int) ? json['t'] as int : 0,
    );
  }
}

class LearnedVoiceBrandMatch {
  final LearnedVoiceBrand entry;
  final String matchedPhrase;

  const LearnedVoiceBrandMatch({
    required this.entry,
    required this.matchedPhrase,
  });
}

/// 0-token local phonetic matcher + self-learning memory for voice STT brands.
///
/// Handles two problems:
/// 1. Vietnamese STT often spells out Latin/English brands phonetically
///    (e.g. "GS25" -> "ghờ ét 25", "gờ ét 25", "g hai mươi lăm";
///     "Circle K" -> "xơ cờ kây", "sơ cờ cây").
/// 2. After a user saves a voice transaction and corrects the brand (or puts a
///    brand name into Title/Note), we extract the spoken phrase from the raw
///    transcript and persist the mapping locally in `SharedPreferences` with
///    zero extra API tokens on future parses.
class VoiceBrandLearner {
  VoiceBrandLearner._();
  static final VoiceBrandLearner instance = VoiceBrandLearner._();

  static const String _prefsKey = 'voice_learned_brands_v1';
  static const int _maxEntries = 120;

  Map<String, LearnedVoiceBrand> _map = {};
  bool _loaded = false;

  /// Built-in Vietnamese phonetic aliases (normalized, diacritics stripped)
  /// mapped to `catalog.json` brand IDs.
  static const Map<String, String> _builtInPhoneticAliases = {
    // GS25
    'gho et 25': 'gs25',
    'go et 25': 'gs25',
    'g et 25': 'gs25',
    'g s 25': 'gs25',
    'gi et 25': 'gs25',
    'gs 25': 'gs25',
    'g 25': 'gs25',
    'gho et hai muoi lam': 'gs25',
    'go et hai muoi lam': 'gs25',
    'g et hai muoi lam': 'gs25',
    'g s hai muoi lam': 'gs25',
    'gi et hai muoi lam': 'gs25',
    'g hai muoi lam': 'gs25',
    'gs hai muoi lam': 'gs25',
    'gho et hai lam': 'gs25',
    'go et hai lam': 'gs25',
    'g hai lam': 'gs25',
    'gs hai lam': 'gs25',
    'g e 25': 'gs25',
    'gi e 25': 'gs25',
    'gho e 25': 'gs25',
    'g hai muoi nam': 'gs25',
    'gho et hai muoi nam': 'gs25',
    // Circle K
    'xo co kay': 'circle-k',
    'so co kay': 'circle-k',
    'xo co cay': 'circle-k',
    'so co cay': 'circle-k',
    'xo co k': 'circle-k',
    'so co k': 'circle-k',
    'xo co ca': 'circle-k',
    'so co ca': 'circle-k',
    'co co kay': 'circle-k',
    'co co cay': 'circle-k',
    'co co k': 'circle-k',
    'xocok': 'circle-k',
    'circlek': 'circle-k',
    // FamilyMart
    'pha mi ly mat': 'familymart',
    'phe mi ly mat': 'familymart',
    'fa mi ly mat': 'familymart',
    'family mat': 'familymart',
    // 7-Eleven
    'bay muoi mot': '7-eleven',
    'se ven e le ven': '7-eleven',
    'se ven': '7-eleven',
    '7 muoi mot': '7-eleven',
    '7 11': '7-eleven',
    '711': '7-eleven',
    // Ministop
    'mi ni xo top': 'ministop',
    'mi ni stop': 'ministop',
    // WinMart
    'uyn mat': 'winmart',
    'win mat': 'winmart',
    'vin mat': 'winmart',
    // Co.opmart
    'cop mat': 'coopmart',
    'co op mat': 'coopmart',
    // AEON
    'i on': 'aeon',
    'e on': 'aeon',
    // Highlands Coffee
    'hai len': 'highlands',
    'hai lan': 'highlands',
    'hai lo': 'highlands',
    'highland': 'highlands',
    'highlands': 'highlands',
    // Starbucks
    'xo ta bac': 'starbucks',
    'so ta bac': 'starbucks',
    'sta bac': 'starbucks',
    'star buck': 'starbucks',
    // Katinat
    'ca ti nat': 'katinat',
    'ka ti nat': 'katinat',
    // KFC / Lotteria / CGV
    'ca ep xe': 'kfc',
    'k ep xe': 'kfc',
    'lot te ri a': 'lotteria',
    'lot te': 'lotteria',
    'xe gie ve': 'cgv',
    'xe go ve': 'cgv',
    'co go ve': 'cgv',
    // Ride-hailing / E-commerce / E-wallets
    'go rap': 'grab',
    'sop pi': 'shopee',
    'xop pi': 'shopee',
    'mo mo': 'momo',
    'da lo pay': 'zalopay',
    'za lo pay': 'zalopay',
    // Banks
    've xe be': 'vcb',
    'vi xi bi': 'vcb',
    'bi ai di vi': 'bidv',
    'be i de ve': 'bidv',
    'a xe be': 'acb',
    'ay xi bi': 'acb',
    'em bi': 'mbb',
    'mo be': 'mbb',
    'ti pi banh': 'tpb',
    'te pe banh': 'tpb',
    'vi pi banh': 'vpb',
    've pe banh': 'vpb',
  };

  /// Vietnamese spoken letter-name map for folding unknown spelled-out acronyms.
  static const Map<String, String> _spokenLetters = {
    'gho': 'g',
    'go': 'g',
    'gi': 'g',
    'die': 'g',
    'et': 's',
    'es': 's',
    'ech': 's',
    'xo': 'c',
    'xe': 'c',
    'co': 'c',
    'kay': 'k',
    'cay': 'k',
    'ca': 'k',
    'be': 'b',
    'de': 'd',
    've': 'v',
    'em': 'm',
    'en': 'n',
    'el': 'l',
    'ep': 'f',
    'pe': 'p',
    'te': 't',
    'ai': 'i',
    'ay': 'a',
  };

  static const Set<String> _locationTriggers = {
    'ra',
    'di',
    'o',
    'tai',
    'ghe',
    'den',
    'vao',
    'sang',
    'qua',
    'ben',
    'tiem',
    'quan',
    'cua',
  };

  static const Set<String> _skipAfterTrigger = {
    'quan',
    'tiem',
    'cua',
    'hang',
    'sieu',
    'thi',
    'ben',
    'ngoai',
    'cho',
    'cai',
    'nay',
  };

  static const Set<String> _stopAfterBrand = {
    'mua',
    'uong',
    'an',
    'lay',
    'dat',
    'order',
    'goi',
    'do',
    'thanh',
    'het',
    'ton',
    'mat',
    'tra',
    'gia',
    'tong',
    'khoang',
    'tam',
    'bang',
    'tien',
    'ck',
    'chuyen',
    'nap',
    'rut',
    'dong',
    'nghin',
    'ngan',
    'trieu',
    'canh',
    'cu',
    'tram',
    'chuc',
    'de',
    'xong',
    'roi',
    'voi',
    'va',
    'la',
  };

  static const Set<String> _tooGenericKeys = {
    'toi',
    'minh',
    'em',
    'anh',
    'chi',
    'ban',
    'hom',
    'nay',
    'qua',
    'vua',
    'moi',
    'mua',
    'do',
    'an',
    'uong',
    'di',
    'ra',
    'o',
    'tai',
    'het',
    'tien',
    'mat',
    'the',
    'vi',
    'banh',
    'bao',
    'sua',
    'tra',
    'ca',
    'phe',
    'com',
    'pho',
    'nuoc',
    'hop',
    'cai',
    'ly',
    'coc',
    'chai',
    'goi',
    'mot',
    'hai',
    'ba',
    'bon',
    'nam',
    'sau',
    'bay',
    'tam',
    'chin',
    'muoi',
    'tram',
    'nghin',
    'ngan',
    'trieu',
  };

  bool get isLoaded => _loaded;
  List<LearnedVoiceBrand> get entries =>
      _map.values.toList()..sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));

  Future<void> ensureLoaded([SharedPreferences? prefs]) async {
    if (_loaded) return;
    final sp = prefs ?? await SharedPreferences.getInstance();
    loadFromPrefs(sp);
  }

  void loadFromPrefs(SharedPreferences prefs) {
    _map = {};
    final raw = prefs.getString(_prefsKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map<String, dynamic>) {
              final entry = LearnedVoiceBrand.fromJson(item);
              if (entry.spokenKey.length >= 2) {
                _map[entry.spokenKey] = entry;
              }
            }
          }
        }
      } catch (_) {
        _map = {};
      }
    }
    _loaded = true;
  }

  /// Clears in-memory and persisted learned aliases (useful in tests/settings).
  Future<void> clear([SharedPreferences? prefs]) async {
    _map = {};
    _loaded = true;
    final sp = prefs ?? await SharedPreferences.getInstance();
    await sp.remove(_prefsKey);
  }

  /// Resets in-memory state only (for unit test isolation).
  void resetInMemory() {
    _map = {};
    _loaded = false;
  }

  Future<void> _persist([SharedPreferences? prefs]) async {
    // Keep only top _maxEntries by recency/hits.
    if (_map.length > _maxEntries) {
      final sorted = _map.values.toList()
        ..sort((a, b) {
          final hc = b.hits.compareTo(a.hits);
          if (hc != 0) return hc;
          return b.updatedAtMs.compareTo(a.updatedAtMs);
        });
      _map = {
        for (final e in sorted.take(_maxEntries)) e.spokenKey: e,
      };
    }
    final sp = prefs ?? await SharedPreferences.getInstance();
    final encoded = jsonEncode(_map.values.map((e) => e.toJson()).toList());
    await sp.setString(_prefsKey, encoded);
  }

  /// Folds common Vietnamese spoken numbers (e.g. "hai muoi lam" -> "25")
  /// inside a normalized string strictly for brand matching.
  static String foldSpokenNumbers(String normalized) {
    var out = ' $normalized ';
    out = out
        .replaceAll(' hai muoi lam ', ' 25 ')
        .replaceAll(' hai muoi nam ', ' 25 ')
        .replaceAll(' hai lam ', ' 25 ')
        .replaceAll(' hai nham ', ' 25 ')
        .replaceAll(' bay muoi mot ', ' 711 ')
        .replaceAll(' bay muoi 1 ', ' 711 ')
        .replaceAll(' 7 muoi mot ', ' 711 ')
        .replaceAll(' 7 11 ', ' 711 ')
        .replaceAll(' muoi mot ', ' 11 ')
        .replaceAll(' hai muoi ', ' 20 ')
        .replaceAll(' ba muoi ', ' 30 ');
    return out.trim();
  }

  /// Folds spelled-out Vietnamese letters adjacent to digits or other letters
  /// (e.g. `"gho et 25"` -> `"gs25"`, `"g s 25"` -> `"gs25"`, `"g 25"` -> `"g25"`).
  static String foldPhoneticLetters(String normalized) {
    final withNums = foldSpokenNumbers(normalized);
    final tokens = withNums.split(' ').where((t) => t.isNotEmpty).toList();
    if (tokens.isEmpty) return '';

    final mapped = tokens.map((t) => _spokenLetters[t] ?? t).toList();
    final out = <String>[];
    for (int i = 0; i < mapped.length; i++) {
      final tok = mapped[i];
      final isShortLetter = tok.length == 1 && RegExp(r'[a-z]').hasMatch(tok);
      final isSmallDigits = RegExp(r'^\d{1,3}$').hasMatch(tok);
      if (out.isNotEmpty && (isShortLetter || isSmallDigits)) {
        final prev = out.last;
        final prevIsShortLetter =
            prev.length == 1 && RegExp(r'[a-z]').hasMatch(prev);
        final prevIsAcronym =
            RegExp(r'^[a-z]{1,3}$').hasMatch(prev) &&
            (i >= 1 && tokens[i - 1].length <= 3);
        if (prevIsShortLetter || (isSmallDigits && prevIsAcronym)) {
          out[out.length - 1] = '$prev$tok';
          continue;
        }
      }
      out.add(tok);
    }
    return out.join(' ');
  }

  /// Attempts 0-token match from:
  /// 1. User-learned voice aliases (`_map`, longest match wins)
  /// 2. Built-in Vietnamese phonetic aliases (`_builtInPhoneticAliases`)
  /// 3. Phonetic-folded `BrandCatalogService` lookup
  LearnedVoiceBrandMatch? matchInText(String rawText) {
    final norm = BrandCatalogService.normalize(rawText);
    if (norm.length < 2) return null;

    final foldedNums = foldSpokenNumbers(norm);
    final foldedPhon = foldPhoneticLetters(norm);
    final candidates = <String>{norm, foldedNums, foldedPhon};

    // 1. User-learned mappings (highest priority, longest key wins)
    if (_map.isNotEmpty) {
      LearnedVoiceBrand? best;
      String? bestPhrase;
      for (final entry in _map.values) {
        final key = entry.spokenKey;
        if (key.length < 2) continue;
        for (final hay in candidates) {
          if (' $hay '.contains(' $key ')) {
            if (best == null || key.length > best.spokenKey.length) {
              best = entry;
              bestPhrase = key;
            }
            break;
          }
        }
      }
      if (best != null && bestPhrase != null) {
        return LearnedVoiceBrandMatch(entry: best, matchedPhrase: bestPhrase);
      }
    }

    // 2. Built-in Vietnamese phonetic alias table (longest phrase wins)
    String? bestAliasKey;
    String? bestBrandId;
    for (final kv in _builtInPhoneticAliases.entries) {
      final key = kv.key;
      for (final hay in candidates) {
        if (' $hay '.contains(' $key ')) {
          if (bestAliasKey == null || key.length > bestAliasKey.length) {
            bestAliasKey = key;
            bestBrandId = kv.value;
          }
          break;
        }
      }
    }
    if (bestBrandId != null && bestAliasKey != null) {
      final brand = BrandCatalogService.instance.byId(bestBrandId);
      if (brand != null) {
        return LearnedVoiceBrandMatch(
          entry: LearnedVoiceBrand(
            spokenKey: bestAliasKey,
            brandId: brand.id,
            displayName: brand.name,
            updatedAtMs: 0,
          ),
          matchedPhrase: bestAliasKey,
        );
      }
    }

    // 3. Phonetic-folded catalog lookup (e.g. "g o e t 25" -> "gs25")
    if (BrandCatalogService.instance.isLoaded) {
      final suggested = BrandCatalogService.instance.suggestForText(
        foldedPhon,
        preferBanks: false,
        limit: 1,
      );
      if (suggested.isNotEmpty) {
        final b = suggested.first;
        final padded = ' $foldedPhon ';
        final keys = [
          b.normalizedName,
          b.normalizedId,
          ...b.normalizedAliases,
        ];
        final hitKey = keys.firstWhere(
          (k) => k.length >= 2 && padded.contains(' $k '),
          orElse: () => '',
        );
        if (hitKey.isNotEmpty) {
          return LearnedVoiceBrandMatch(
            entry: LearnedVoiceBrand(
              spokenKey: hitKey,
              brandId: b.id,
              displayName: b.name,
              updatedAtMs: 0,
            ),
            matchedPhrase: hitKey,
          );
        }
      }
    }

    return null;
  }

  /// Extracts the likely spoken brand phrase from a raw Vietnamese voice
  /// transcript (e.g. `"tôi ra ghờ ét 25 mua bánh bao hết 125k"` -> `"gho et 25"`).
  static String? extractSpokenBrandSpan(String rawTranscript) {
    final norm = BrandCatalogService.normalize(rawTranscript);
    if (norm.isEmpty) return null;
    final tokens = norm.split(' ').where((t) => t.isNotEmpty).toList();
    if (tokens.length < 2) return null;

    int startIdx = -1;
    for (int i = 0; i < tokens.length - 1; i++) {
      if (_locationTriggers.contains(tokens[i])) {
        var next = i + 1;
        while (next < tokens.length && _skipAfterTrigger.contains(tokens[next])) {
          next++;
        }
        if (next < tokens.length) {
          startIdx = next;
          break;
        }
      }
    }
    if (startIdx == -1) return null;

    final span = <String>[];
    for (int i = startIdx; i < tokens.length && span.length < 5; i++) {
      final t = tokens[i];
      if (_stopAfterBrand.contains(t)) break;
      // Stop on currency-like amount tokens ("125k", "100000", "50d")
      if (RegExp(r'^\d{2,}(k|d|vnd|ng|tr)$').hasMatch(t)) break;
      if (RegExp(r'^\d{4,}$').hasMatch(t)) break;
      span.add(t);
    }

    if (span.isEmpty) return null;
    final phrase = span.join(' ').trim();
    if (phrase.length < 2) return null;
    // Reject pure generic single word
    if (span.length == 1 && _tooGenericKeys.contains(span.first)) return null;
    return phrase;
  }

  /// Self-learns after the user saves a voice transaction.
  ///
  /// Returns the learned [LearnedVoiceBrand] if a new or updated mapping was
  /// stored, or `null` if there was nothing safe/meaningful to learn.
  Future<LearnedVoiceBrand?> learnFromCorrection({
    required String rawTranscript,
    String? finalBrandId,
    required String finalTitle,
    String finalNote = '',
    String? finalCategoryPk,
    SharedPreferences? prefs,
  }) async {
    await ensureLoaded(prefs);
    await BrandCatalogService.instance.ensureLoaded();

    final cleanRaw = rawTranscript.trim();
    if (cleanRaw.isEmpty) return null;

    // 1. Determine the final brand (explicit brand icon OR brand mentioned in title/note)
    String? resolvedBrandId = finalBrandId?.trim().toLowerCase();
    String? displayName;
    if (resolvedBrandId != null && resolvedBrandId.isNotEmpty) {
      displayName =
          BrandCatalogService.instance.byId(resolvedBrandId)?.name ??
              resolvedBrandId;
    } else {
      final titleNote = '$finalTitle $finalNote'.trim();
      if (titleNote.isNotEmpty) {
        final suggested = BrandCatalogService.instance.suggestForText(
          titleNote,
          preferBanks: false,
          limit: 1,
        );
        if (suggested.isNotEmpty) {
          final b = suggested.first;
          final normTn = ' ${BrandCatalogService.normalize(titleNote)} ';
          final keys = [
            b.normalizedName,
            b.normalizedId,
            ...b.normalizedAliases,
          ];
          if (keys.any((k) => k.length >= 2 && normTn.contains(' $k '))) {
            resolvedBrandId = b.id;
            displayName = b.name;
          }
        }
      }
    }

    // If still no catalog brand, allow learning a concise custom brand/title
    // when there is an explicit spoken span in the raw transcript.
    if (displayName == null || displayName.isEmpty) {
      final fallbackTitle = finalTitle.trim();
      if (fallbackTitle.length < 2 || fallbackTitle.length > 36) return null;
      displayName = fallbackTitle;
    }

    // 2. Extract the spoken phrase from the raw voice transcript
    final spokenKey = extractSpokenBrandSpan(cleanRaw);
    if (spokenKey == null || spokenKey.length < 2) return null;

    // Don't waste storage learning exact identity ("circle k" -> "Circle K")
    // unless a category correction is also attached.
    final normDisplay = BrandCatalogService.normalize(displayName);
    final existing = _map[spokenKey];
    if (spokenKey == normDisplay &&
        existing == null &&
        (finalCategoryPk == null || finalCategoryPk.isEmpty)) {
      return null;
    }

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final entry = LearnedVoiceBrand(
      spokenKey: spokenKey,
      brandId: resolvedBrandId,
      displayName: displayName,
      categoryPk: finalCategoryPk ?? existing?.categoryPk,
      hits: (existing?.hits ?? 0) + 1,
      updatedAtMs: nowMs,
    );
    _map[spokenKey] = entry;
    await _persist(prefs);
    return entry;
  }

  /// Compact token-minimal hint string for the LLM prompt (only included when
  /// local matching couldn't resolve a brand).
  String compactPromptHint({int maxItems = 8}) {
    if (_map.isEmpty) return '';
    final top = _map.values.toList()
      ..sort((a, b) {
        final hc = b.hits.compareTo(a.hits);
        if (hc != 0) return hc;
        return b.updatedAtMs.compareTo(a.updatedAtMs);
      });
    return top
        .take(maxItems)
        .map((e) => '${e.spokenKey}=>${e.displayName}')
        .join(', ');
  }
}
