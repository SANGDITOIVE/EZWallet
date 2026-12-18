import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Represents a Vietnamese bank or brand from the bundled vnlogos catalog.
class BrandItem {
  final String id;
  final String name;
  final String type; // 'bank' | 'brand'
  final String category;
  final String colorHex;
  final List<String> aliases;

  // Precomputed normalized strings for fast diacritics-insensitive search.
  final String normalizedId;
  final String normalizedName;
  final List<String> normalizedAliases;

  BrandItem({
    required this.id,
    required this.name,
    required this.type,
    required this.category,
    required this.colorHex,
    required this.aliases,
  })  : normalizedId = BrandCatalogService.normalize(id),
        normalizedName = BrandCatalogService.normalize(name),
        normalizedAliases =
            aliases.map(BrandCatalogService.normalize).where((s) => s.isNotEmpty).toList(growable: false);

  bool get isBank => type == 'bank';
  bool get isEWallet => category == 'E-wallets';
  String get assetPath => 'assets/brands/img/$id.webp';

  Color? get brandColor {
    final cleaned = colorHex.replaceAll('#', '').trim();
    if (cleaned.length != 6 && cleaned.length != 8) return null;
    final val = int.tryParse(cleaned.length == 6 ? 'FF$cleaned' : cleaned, radix: 16);
    return val != null ? Color(val) : null;
  }

  factory BrandItem.fromJson(Map<String, dynamic> json) {
    return BrandItem(
      id: (json['id'] ?? '').toString(),
      name: (json['n'] ?? '').toString(),
      type: (json['t'] ?? 'brand').toString(),
      category: (json['c'] ?? 'Other').toString(),
      colorHex: (json['bg'] ?? '#FFFFFF').toString(),
      aliases: (json['a'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(growable: false),
    );
  }
}

/// Encodes and decodes brand references for Wallets (`iconName`) and Transactions (`note`)
/// without requiring any breaking database schema migrations.
class BrandTagCodec {
  static const String walletPrefix = 'brand:';
  static final RegExp _noteBrandRegex = RegExp(
    r'\[brand:([a-z0-9\-_]+)\]',
    caseSensitive: false,
  );

  /// Encodes a brand ID for storage in `Wallets.iconName`.
  static String? encodeWalletIcon(String? brandId) {
    final clean = brandId?.trim();
    if (clean == null || clean.isEmpty) return null;
    return '$walletPrefix$clean';
  }

  /// Extracts a brand ID from `Wallets.iconName`, or null if not a brand icon.
  static String? decodeWalletIcon(String? iconName) {
    if (iconName == null || !iconName.startsWith(walletPrefix)) return null;
    final id = iconName.substring(walletPrefix.length).trim();
    return id.isEmpty ? null : id;
  }

  /// Extracts the attached brand ID from a transaction's `note` field, if any.
  static String? extractBrandIdFromNote(String? note) {
    if (note == null || note.isEmpty) return null;
    final match = _noteBrandRegex.firstMatch(note);
    if (match == null) return null;
    return match.group(1)?.toLowerCase();
  }

  /// Returns the human-readable note with any `[brand:...]` token removed.
  static String stripBrandTagFromNote(String? note) {
    if (note == null || note.isEmpty) return '';
    return note
        .replaceAll(_noteBrandRegex, '')
        .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  /// Combines a clean note string with an optional brand ID tag.
  static String encodeNoteWithBrand(String cleanNote, String? brandId) {
    final stripped = stripBrandTagFromNote(cleanNote);
    final id = brandId?.trim().toLowerCase();
    if (id == null || id.isEmpty) return stripped;
    if (stripped.isEmpty) return '[brand:$id]';
    return '$stripped [brand:$id]';
  }
}

/// Singleton catalog & smart suggestion engine for Vietnamese banks and brands.
class BrandCatalogService {
  BrandCatalogService._();
  static final BrandCatalogService instance = BrandCatalogService._();

  List<BrandItem> _items = const [];
  Map<String, BrandItem> _byId = const {};
  List<String> _categories = const [];
  Future<void>? _loadingFuture;

  bool get isLoaded => _items.isNotEmpty;
  List<BrandItem> get allItems => _items;
  List<String> get categories => _categories;

  /// Popular bank & e-wallet IDs shown first when browsing for Wallets.
  static const List<String> _popularWalletIds = [
    'vcb', 'tcb', 'bidv', 'mbb', 'vpb', 'acb', 'tpb', 'ctg', 'agribank',
    'stb', 'vib', 'ocb', 'msb', 'hdb', 'shb', 'cake', 'timo',
    'momo', 'zalopay', 'vnpay', 'shopeepay', 'viettel-money',
  ];

  /// Popular merchant brand IDs shown first when browsing for Transactions.
  static const List<String> _popularMerchantIds = [
    'circle-k', 'gs25', 'familymart', '7-eleven', 'ministop',
    'highlands-coffee', 'phuc-long', 'starbucks', 'katinat', 'trung-nguyen',
    'grab', 'be', 'xanh-sm', 'shopee', 'lazada', 'tiki',
    'winmart', 'bach-hoa-xanh', 'coopmart', 'aeon',
    'momo', 'zalopay', 'vcb', 'bidv', 'tcb', 'mbb',
  ];

  Future<void> ensureLoaded() {
    if (_items.isNotEmpty) return Future.value();
    _loadingFuture ??= _loadFromBundle();
    return _loadingFuture!;
  }

  Future<void> _loadFromBundle() async {
    try {
      final raw = await rootBundle.loadString('assets/brands/catalog.json');
      loadFromJsonString(raw);
    } catch (_) {
      _loadingFuture = null;
    }
  }

  /// Loads catalog directly from a JSON string (also useful in unit tests).
  void loadFromJsonString(String rawJson) {
    final decoded = json.decode(rawJson) as List<dynamic>;
    final parsed = decoded
        .whereType<Map<String, dynamic>>()
        .map(BrandItem.fromJson)
        .where((b) => b.id.isNotEmpty && b.name.isNotEmpty)
        .toList(growable: false);

    final map = <String, BrandItem>{};
    final catSet = <String>{};
    for (final item in parsed) {
      map[item.id] = item;
      catSet.add(item.category);
    }

    const priorityCats = [
      'Banks',
      'E-wallets',
      'Convenience',
      'Coffee & tea',
      'Coffee & fast food',
      'Fast food',
      'Food & drinks',
      'Supermarkets',
      'E-commerce',
      'Ride-hailing',
      'Delivery & logistics',
      'Fuel & travel',
      'Telecom',
      'Restaurants',
      'Hotpot & BBQ',
      'Pharmacy & beauty',
      'Entertainment',
      'Electronics & retail',
      'Fashion',
    ];
    final sortedCats = <String>[
      for (final c in priorityCats)
        if (catSet.contains(c)) c,
      ...catSet.where((c) => !priorityCats.contains(c)).toList()..sort(),
    ];

    _items = parsed;
    _byId = map;
    _categories = sortedCats;
  }

  BrandItem? byId(String? id) {
    if (id == null || id.isEmpty) return null;
    return _byId[id.toLowerCase()];
  }

  /// Suggests matching brands from a free-form title, note, or wallet name.
  /// Supports both prefix search ("bidv", "cir") and sentence extraction
  /// ("mua nước ở circle k", "cafe highlands").
  List<BrandItem> suggestForText(
    String text, {
    bool preferBanks = false,
    int limit = 8,
  }) {
    if (_items.isEmpty) return const [];
    final q = normalize(text);
    if (q.length < 2) return const [];

    final tokens = q.split(' ').where((t) => t.isNotEmpty).toList(growable: false);
    final lastToken = tokens.isNotEmpty ? tokens.last : q;
    final lastTwoTokens = tokens.length >= 2
        ? '${tokens[tokens.length - 2]} ${tokens.last}'
        : null;
    final paddedQuery = ' $q ';

    final scored = <(BrandItem, int)>[];

    for (final item in _items) {
      int score = 0;

      // Collect candidate keys for this brand.
      final keys = <String>[
        item.normalizedName,
        item.normalizedId,
        ...item.normalizedAliases,
      ];

      for (final key in keys) {
        if (key.isEmpty) continue;

        // 1. Exact full match
        if (key == q) {
          score = score < 1000 ? 1000 : score;
          continue;
        }

        // 2. Whole-word phrase match inside a longer sentence (e.g. "mua nuoc o circle k")
        if (key.length >= 2 && paddedQuery.contains(' $key ')) {
          final phraseScore = 820 + (key.length * 6).clamp(0, 120);
          if (phraseScore > score) score = phraseScore;
          continue;
        }

        // 3. Prefix match on entire query
        if (q.length >= 2 && key.startsWith(q)) {
          final prefixScore = 640 - (key.length - q.length).clamp(0, 80);
          if (prefixScore > score) score = prefixScore;
          continue;
        }

        // 4. Prefix match on last 2 tokens or last token (typing at end of sentence)
        if (lastTwoTokens != null &&
            lastTwoTokens.length >= 3 &&
            key.startsWith(lastTwoTokens)) {
          const s = 560;
          if (s > score) score = s;
          continue;
        }
        if (lastToken.length >= 2 && key.startsWith(lastToken)) {
          final s = 480 - (key.length - lastToken.length).clamp(0, 80);
          if (s > score) score = s;
          continue;
        }

        // 5. Substring match on full query
        if (q.length >= 3 && key.contains(q)) {
          const s = 320;
          if (s > score) score = s;
        }
      }

      if (score > 0) {
        if (preferBanks && (item.isBank || item.isEWallet)) {
          score += 220;
        }
        scored.add((item, score));
      }
    }

    scored.sort((a, b) {
      final cmp = b.$2.compareTo(a.$2);
      if (cmp != 0) return cmp;
      return a.$1.name.compareTo(b.$1.name);
    });

    return scored.take(limit).map((e) => e.$1).toList(growable: false);
  }

  /// Searches the full catalog for the Brand Picker bottom sheet.
  List<BrandItem> search(
    String query, {
    String? category,
    bool preferBanks = false,
  }) {
    if (_items.isEmpty) return const [];
    final q = normalize(query);

    Iterable<BrandItem> pool = _items;
    if (category != null && category.isNotEmpty) {
      pool = pool.where((b) => b.category == category);
    }

    if (q.isEmpty) {
      final popularOrder = preferBanks ? _popularWalletIds : _popularMerchantIds;
      final popularRank = <String, int>{
        for (int i = 0; i < popularOrder.length; i++) popularOrder[i]: i,
      };
      final list = pool.toList();
      list.sort((a, b) {
        final ra = popularRank[a.id];
        final rb = popularRank[b.id];
        if (ra != null && rb != null) return ra.compareTo(rb);
        if (ra != null) return -1;
        if (rb != null) return 1;
        if (preferBanks) {
          final ba = (a.isBank || a.isEWallet) ? 0 : 1;
          final bb = (b.isBank || b.isEWallet) ? 0 : 1;
          if (ba != bb) return ba.compareTo(bb);
        }
        return a.name.compareTo(b.name);
      });
      return list;
    }

    final matched = <(BrandItem, int)>[];
    for (final item in pool) {
      int score = 0;
      final keys = <String>[
        item.normalizedName,
        item.normalizedId,
        ...item.normalizedAliases,
      ];
      for (final key in keys) {
        if (key == q) {
          score = 1000;
          break;
        } else if (key.startsWith(q)) {
          if (score < 700) score = 700;
        } else if (key.contains(q)) {
          if (score < 400) score = 400;
        }
      }
      if (score > 0) {
        if (preferBanks && (item.isBank || item.isEWallet)) {
          score += 150;
        }
        matched.add((item, score));
      }
    }

    matched.sort((a, b) {
      final cmp = b.$2.compareTo(a.$2);
      if (cmp != 0) return cmp;
      return a.$1.name.compareTo(b.$1.name);
    });
    return matched.map((e) => e.$1).toList(growable: false);
  }

  /// Normalizes Vietnamese text: lowercase, strips diacritics, replaces punctuation with space.
  static String normalize(String input) {
    if (input.isEmpty) return '';
    final lower = input.toLowerCase();
    final sb = StringBuffer();
    for (int i = 0; i < lower.length; i++) {
      final ch = lower[i];
      sb.write(_vnCharMap[ch] ?? ch);
    }
    return sb
        .toString()
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static const Map<String, String> _vnCharMap = {
    'à': 'a', 'á': 'a', 'ạ': 'a', 'ả': 'a', 'ã': 'a',
    'â': 'a', 'ầ': 'a', 'ấ': 'a', 'ậ': 'a', 'ẩ': 'a', 'ẫ': 'a',
    'ă': 'a', 'ằ': 'a', 'ắ': 'a', 'ặ': 'a', 'ẳ': 'a', 'ẵ': 'a',
    'è': 'e', 'é': 'e', 'ẹ': 'e', 'ẻ': 'e', 'ẽ': 'e',
    'ê': 'e', 'ề': 'e', 'ế': 'e', 'ệ': 'e', 'ể': 'e', 'ễ': 'e',
    'ì': 'i', 'í': 'i', 'ị': 'i', 'ỉ': 'i', 'ĩ': 'i',
    'ò': 'o', 'ó': 'o', 'ọ': 'o', 'ỏ': 'o', 'õ': 'o',
    'ô': 'o', 'ồ': 'o', 'ố': 'o', 'ộ': 'o', 'ổ': 'o', 'ỗ': 'o',
    'ơ': 'o', 'ờ': 'o', 'ớ': 'o', 'ợ': 'o', 'ở': 'o', 'ỡ': 'o',
    'ù': 'u', 'ú': 'u', 'ụ': 'u', 'ủ': 'u', 'ũ': 'u',
    'ư': 'u', 'ừ': 'u', 'ứ': 'u', 'ự': 'u', 'ử': 'u', 'ữ': 'u',
    'ỳ': 'y', 'ý': 'y', 'ỵ': 'y', 'ỷ': 'y', 'ỹ': 'y',
    'đ': 'd',
  };
}
