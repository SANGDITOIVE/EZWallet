import 'package:budget/database/tables.dart';
import 'package:budget/struct/categoryVectorIcons.dart';
import 'package:budget/v2_data/parsers/local_category_matcher.dart';

import 'import_models.dart';

class SmartCategoryMatch {
  final String categoryName;
  final String? subCategoryName;
  final String? matchedCategoryPk;
  final String? matchedSubCategoryPk;
  final String? iconName;
  final CategoryMatchOrigin origin;
  final double confidence;

  const SmartCategoryMatch({
    required this.categoryName,
    this.subCategoryName,
    this.matchedCategoryPk,
    this.matchedSubCategoryPk,
    this.iconName,
    required this.origin,
    required this.confidence,
  });
}

/// Deterministic 0-token bilingual (VI/EN) category classifier for CSV/PDF imports.
/// Uses existing Cashew categories -> learned rules -> Vietnamese merchant/note keywords.
class SmartCategoryClassifier {
  const SmartCategoryClassifier._();

  static const _placeholderNames = <String>{
    '',
    '~none~',
    'none',
    'khong',
    'khong co',
    'uncategorized',
    'chua phan loai',
    'n/a',
    'na',
    '-',
  };

  /// Maps external category names & semantic keywords to Cashew default category slots.
  static const Map<String, _BuiltinSlot> _builtinSlots = {
    'dining': _BuiltinSlot(
      pk: '1',
      defaultVi: 'Ăn uống',
      iconName: 'mi:restaurant',
      aliases: [
        'an uong',
        'dining',
        'food',
        'food & drink',
        'food and drink',
        'restaurant',
        'nha hang',
        'cafe',
        'coffee',
        'ca phe',
        'tra sua',
        'do uong',
        'drink',
        'drinks',
        'breakfast',
        'lunch',
        'dinner',
        'an sang',
        'an trua',
        'an toi',
        'an vat',
      ],
    ),
    'groceries': _BuiltinSlot(
      pk: '2',
      defaultVi: 'Tạp hóa & Đi chợ',
      iconName: 'mi:local_grocery_store',
      aliases: [
        'groceries',
        'grocery',
        'tap hoa',
        'di cho',
        'sieu thi',
        'supermarket',
        'thuc pham',
        'cho',
      ],
    ),
    'shopping': _BuiltinSlot(
      pk: '3',
      defaultVi: 'Mua sắm',
      iconName: 'mi:shopping_bag',
      aliases: [
        'shopping',
        'mua sam',
        'clothes',
        'quan ao',
        'thoi trang',
        'electronics',
        'dien tu',
        'gia dung',
        'home & living',
      ],
    ),
    'transit': _BuiltinSlot(
      pk: '4',
      defaultVi: 'Di chuyển',
      iconName: 'mi:directions_car',
      aliases: [
        'transit',
        'transport',
        'transportation',
        'di chuyen',
        'di lai',
        'xe',
        'xang',
        'xang xe',
        'fuel',
        'gas',
        'taxi',
        'parking',
        'gui xe',
        'grab',
      ],
    ),
    'entertainment': _BuiltinSlot(
      pk: '5',
      defaultVi: 'Giải trí',
      iconName: 'mi:movie',
      aliases: [
        'entertainment',
        'giai tri',
        'xem phim',
        'cinema',
        'game',
        'sport',
        'the thao',
        'gym',
        'music',
        'am nhac',
      ],
    ),
    'bills': _BuiltinSlot(
      pk: '6',
      defaultVi: 'Hóa đơn & Phí',
      iconName: 'mi:receipt_long',
      aliases: [
        'bills & fees',
        'bills and fees',
        'bills',
        'utilities',
        'hoa don',
        'hoa don & phi',
        'hoa don & tien ich',
        'tien dien',
        'tien nuoc',
        'tien nha',
        'thue nha',
        'rent',
        'housing',
        'internet',
        'wifi',
        'subscription',
        'subscriptions',
        'phi dich vu',
        'insurance',
        'bao hiem',
      ],
    ),
    'gifts': _BuiltinSlot(
      pk: '7',
      defaultVi: 'Quà tặng',
      iconName: 'mi:card_giftcard',
      aliases: [
        'gifts',
        'gift',
        'qua tang',
        'hieu hi',
        'dam cuoi',
        'mung tuoi',
        'li xi',
        'donation',
        'tu thien',
      ],
    ),
    'beauty': _BuiltinSlot(
      pk: '8',
      defaultVi: 'Sức khỏe & Làm đẹp',
      iconName: 'mi:spa',
      aliases: [
        'beauty',
        'lam dep',
        'health',
        'suc khoe',
        'y te',
        'healthcare',
        'medical',
        'pharmacy',
        'nha thuoc',
        'kham benh',
        'my pham',
        'skincare',
        'spa',
        'cat toc',
      ],
    ),
    'work': _BuiltinSlot(
      pk: '9',
      defaultVi: 'Công việc & Học tập',
      iconName: 'mi:work',
      aliases: [
        'work',
        'cong viec',
        'education',
        'hoc tap',
        'giao duc',
        'hoc phi',
        'office',
        'van phong pham',
        'business',
        'sach',
      ],
    ),
    'travel': _BuiltinSlot(
      pk: '10',
      defaultVi: 'Du lịch',
      iconName: 'mi:flight',
      aliases: [
        'travel',
        'du lich',
        'hotel',
        'khach san',
        've may bay',
        'flight',
        'nghi duong',
      ],
    ),
    'income': _BuiltinSlot(
      pk: '11',
      defaultVi: 'Thu nhập',
      iconName: 'mi:payments',
      isIncome: true,
      aliases: [
        'income',
        'salary',
        'thu nhap',
        'luong',
        'thuong',
        'bonus',
        'hoan tien',
        'cashback',
        'refund',
        'interest',
        'tien lai',
        'ban hang',
        'freelance',
        'other income',
      ],
    ),
  };

  static const Map<String, List<String>> _keywordRulesBySlot = {
    'dining': [
      'highlands',
      'phuc long',
      'starbucks',
      'the coffee house',
      'katinat',
      'cong ca phe',
      'phe la',
      'ca phe',
      'coffee',
      'tra sua',
      'gong cha',
      'koi the',
      'tocotoco',
      'mixue',
      'grabfood',
      'shopeefood',
      'befood',
      'pho ',
      'bun ',
      'com tam',
      'banh mi',
      'lau ',
      'nuong',
      'nha hang',
      'quan an',
      'kfc',
      'lotteria',
      'jollibee',
      'mcdonald',
      'pizza',
      'an sang',
      'an trua',
      'an toi',
      'an vat',
      'do an',
      'nuoc uong',
    ],
    'groceries': [
      'winmart',
      'vinmart',
      'bach hoa xanh',
      'coopmart',
      'circle k',
      'gs25',
      'familymart',
      '7-eleven',
      'aeon',
      'lotte mart',
      'mega market',
      'emart',
      'sieu thi',
      'tap hoa',
      'di cho',
      'rau cu',
      'thit ca',
      'sua tuoi',
    ],
    'shopping': [
      'shopee',
      'lazada',
      'tiki',
      'tiktok shop',
      'uniqlo',
      'zara',
      'h&m',
      'muji',
      'the gioi di dong',
      'fpt shop',
      'cellphones',
      'dien may xanh',
      'mua sam',
      'quan ao',
      'giay dep',
      'my pham',
      'do gia dung',
    ],
    'transit': [
      'grabcar',
      'grabbike',
      'xanh sm',
      'be ',
      'becar',
      'bebike',
      'mai linh',
      'vinasun',
      'petrolimex',
      'pvoil',
      'do xang',
      'tien xang',
      'xang dau',
      'gui xe',
      've xe',
      'vetc',
      'epass',
      'thu phi',
      'sua xe',
      'thay nhot',
      'rua xe',
      'tau dien',
      'xe buyt',
      'metro',
    ],
    'entertainment': [
      'cgv',
      'lotte cinema',
      'galaxy cinema',
      'bhd',
      'beta',
      'netflix',
      'spotify',
      'youtube',
      'steam',
      'playstation',
      'nintendo',
      'xem phim',
      've phim',
      'karaoke',
      'bida',
      'gym',
      'california fitness',
      'game',
    ],
    'bills': [
      'evn',
      'tien dien',
      'dien luc',
      'tien nuoc',
      'cap nuoc',
      'tien nha',
      'thue nha',
      'phong tro',
      'phi quan ly',
      'tien rac',
      'viettel',
      'vnpt',
      'fpt telecom',
      'mobifone',
      'vinaphone',
      'cuoc mang',
      'internet',
      'wifi',
      'nap dien thoai',
      'icloud',
      'google one',
      'chatgpt',
      'bao hiem',
      'phi thuong nien',
      'phi chuyen khoan',
      'phi sms',
      'tra gop',
    ],
    'gifts': [
      'qua tang',
      'mung cuoi',
      'dam cuoi',
      'sinh nhat',
      'li xi',
      'mung tuoi',
      'thoi noi',
      'dam gio',
      'tu thien',
      'ung ho',
    ],
    'beauty': [
      'long chau',
      'pharmacity',
      'an khang',
      'nha thuoc',
      'benh vien',
      'phong kham',
      'kham benh',
      'nha khoa',
      'tien thuoc',
      'hasaki',
      'guardian',
      'watsons',
      'skincare',
      'cat toc',
      'barber',
      'spa',
      'goi dau',
    ],
    'work': [
      'hoc phi',
      'coursera',
      'udemy',
      'fahasa',
      'nha sach',
      'van phong pham',
      'photo',
      'in an',
      'tieng anh',
      'ielts',
      'khoa hoc',
    ],
    'travel': [
      'vietnam airlines',
      'vietjet',
      'bamboo',
      'agoda',
      'booking.com',
      'traveloka',
      'airbnb',
      'khach san',
      'homestay',
      've may bay',
      'du lich',
      'resort',
      'tau hoa',
      'phuong trang',
    ],
    'income': [
      'tien luong',
      'thanh toan luong',
      'salary',
      'payroll',
      'thuong ',
      'bonus',
      'hoan tien',
      'cashback',
      'tien lai',
      'lai suat',
      'co tuc',
      'ban hang',
      'doanh thu',
      'hoa hong',
      'tro cap',
    ],
  };

  /// Strips Vietnamese diacritics & normalizes whitespace for reliable matching.
  static String normalizeVi(String input) {
    const src =
        'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ'
        'ÀÁẠẢÃÂẦẤẬẨẪĂẰẮẶẲẴÈÉẸẺẼÊỀẾỆỂỄÌÍỊỈĨÒÓỌỎÕÔỒỐỘỔỖƠỜỚỢỞỠÙÚỤỦŨƯỪỨỰỬỮỲÝỴỶỸĐ';
    const dst =
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd'
        'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd';
    final buf = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      final idx = src.indexOf(ch);
      if (idx != -1) {
        buf.write(dst[idx]);
      } else {
        buf.write(ch.toLowerCase());
      }
    }
    return buf
        .toString()
        .replaceAll(RegExp(r'[\u0300-\u036f]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static bool isPlaceholderCategory(String raw) {
    return _placeholderNames.contains(normalizeVi(raw));
  }

  static String suggestCategoryIconName(String categoryName, bool isIncome) {
    return suggestVectorIconName(categoryName, isIncome: isIncome);
  }

  static SmartCategoryMatch classify({
    required String rawCategory,
    String rawSubCategory = '',
    required String title,
    required String note,
    required bool isIncome,
    required List<TransactionCategory> existingCategories,
    List<TransactionAssociatedTitle> associatedTitles = const [],
    List<MerchantCategoryRuleEntry> learnedRules = const [],
  }) {
    final byPk = <String, TransactionCategory>{
      for (final c in existingCategories) c.categoryPk: c,
    };

    // 1. Direct match against existing Cashew categories (prefer subcategory if specified)
    final subTrimmed = rawSubCategory.trim();
    final catTrimmed = rawCategory.trim();
    if (!isPlaceholderCategory(subTrimmed)) {
      final matchedSub = _findExistingCategory(subTrimmed, existingCategories);
      if (matchedSub != null && matchedSub.mainCategoryPk != null) {
        final parent = byPk[matchedSub.mainCategoryPk!];
        return SmartCategoryMatch(
          categoryName: parent?.name ?? matchedSub.name,
          subCategoryName: matchedSub.name,
          matchedCategoryPk: parent?.categoryPk ?? matchedSub.categoryPk,
          matchedSubCategoryPk: parent != null ? matchedSub.categoryPk : null,
          iconName: matchedSub.iconName,
          origin: CategoryMatchOrigin.fileExplicit,
          confidence: 0.99,
        );
      }
    }

    if (!isPlaceholderCategory(catTrimmed)) {
      final direct = _findExistingCategory(catTrimmed, existingCategories);
      if (direct != null) {
        final isSub = direct.mainCategoryPk != null;
        final parent = isSub ? byPk[direct.mainCategoryPk!] : null;
        return SmartCategoryMatch(
          categoryName: parent?.name ?? direct.name,
          subCategoryName: isSub ? direct.name : (subTrimmed.isEmpty ? null : subTrimmed),
          matchedCategoryPk: parent?.categoryPk ?? direct.categoryPk,
          matchedSubCategoryPk: isSub ? direct.categoryPk : null,
          iconName: direct.iconName,
          origin: CategoryMatchOrigin.fileExplicit,
          confidence: 0.98,
        );
      }

      // 2. Bilingual alias match onto existing default/user categories
      final aliasSlot = _matchSlotAlias(catTrimmed);
      if (aliasSlot != null) {
        final mapped = _resolveSlotToExisting(aliasSlot, existingCategories);
        if (mapped != null) {
          return SmartCategoryMatch(
            categoryName: mapped.name,
            subCategoryName: subTrimmed.isEmpty ? null : subTrimmed,
            matchedCategoryPk: mapped.categoryPk,
            iconName: mapped.iconName ?? aliasSlot.iconName,
            origin: CategoryMatchOrigin.fileAlias,
            confidence: 0.94,
          );
        }
        return SmartCategoryMatch(
          categoryName: catTrimmed,
          subCategoryName: subTrimmed.isEmpty ? null : subTrimmed,
          iconName: aliasSlot.iconName,
          origin: CategoryMatchOrigin.fileAlias,
          confidence: 0.92,
        );
      }

      // 3. Explicit custom category provided by source file -> preserve its name cleanly
      return SmartCategoryMatch(
        categoryName: catTrimmed,
        subCategoryName: subTrimmed.isEmpty ? null : subTrimmed,
        iconName: suggestCategoryIconName(catTrimmed, isIncome),
        origin: CategoryMatchOrigin.fileExplicit,
        confidence: 0.92,
      );
    }

    // 4. Learned Cashew AssociatedTitles + v2 merchant rules
    final normTitle = normalizeVi(title);
    final normAll = normalizeVi('$title $note');

    if (normTitle.isNotEmpty) {
      // Exact associated title first, then substring match
      for (final at in associatedTitles) {
        final tNorm = normalizeVi(at.title);
        if (tNorm.isNotEmpty &&
            (normTitle == tNorm ||
                (!at.isExactMatch && normAll.contains(tNorm)))) {
          final cat = byPk[at.categoryFk];
          if (cat != null) {
            final isSub = cat.mainCategoryPk != null;
            final parent = isSub ? byPk[cat.mainCategoryPk!] : null;
            return SmartCategoryMatch(
              categoryName: parent?.name ?? cat.name,
              subCategoryName: isSub ? cat.name : null,
              matchedCategoryPk: parent?.categoryPk ?? cat.categoryPk,
              matchedSubCategoryPk: isSub ? cat.categoryPk : null,
              iconName: cat.iconName,
              origin: CategoryMatchOrigin.userLearned,
              confidence: 0.96,
            );
          }
        }
      }
    }

    final v2Learned = LocalCategoryMatcher.suggest(
      merchantOrTitle: title,
      snippet: note,
      learnedRules: learnedRules,
    );
    if (v2Learned != null && v2Learned.learnedFromUserRule) {
      final cat = byPk[v2Learned.categoryId] ??
          _findExistingCategory(v2Learned.categoryId, existingCategories);
      if (cat != null) {
        return SmartCategoryMatch(
          categoryName: cat.name,
          matchedCategoryPk: cat.categoryPk,
          iconName: cat.iconName,
          origin: CategoryMatchOrigin.userLearned,
          confidence: 0.96,
        );
      }
      final slot = _builtinSlots[v2Learned.categoryId] ??
          (v2Learned.categoryId == 'food' ? _builtinSlots['dining'] : null);
      if (slot != null) {
        final mapped = _resolveSlotToExisting(slot, existingCategories);
        return SmartCategoryMatch(
          categoryName: mapped?.name ?? slot.defaultVi,
          matchedCategoryPk: mapped?.categoryPk,
          iconName: mapped?.iconName ?? slot.iconName,
          origin: CategoryMatchOrigin.userLearned,
          confidence: 0.95,
        );
      }
    }

    // 5. Expanded deterministic Vietnamese/English keyword heuristics on title + note
    for (final entry in _keywordRulesBySlot.entries) {
      // Avoid classifying an expense strictly as income-only or vice-versa unless clear
      if (!isIncome && entry.key == 'income') continue;
      for (final kw in entry.value) {
        if (normAll.contains(kw)) {
          final slot = _builtinSlots[entry.key]!;
          final mapped = _resolveSlotToExisting(slot, existingCategories);
          return SmartCategoryMatch(
            categoryName: mapped?.name ?? slot.defaultVi,
            matchedCategoryPk: mapped?.categoryPk,
            iconName: mapped?.iconName ?? slot.iconName,
            origin: CategoryMatchOrigin.localKeyword,
            confidence: 0.85,
          );
        }
      }
    }

    // If income without specific expense override, check income existing category
    if (isIncome) {
      final incomeSlot = _builtinSlots['income']!;
      final mapped = _resolveSlotToExisting(incomeSlot, existingCategories) ??
          existingCategories.where((c) => c.income && c.categoryPk != '0').firstOrNull;
      if (mapped != null) {
        // Confidence 0.72 so Groq AI can still refine ambiguous income (e.g. refund vs salary vs loan repayment)
        return SmartCategoryMatch(
          categoryName: mapped.name,
          matchedCategoryPk: mapped.categoryPk,
          iconName: mapped.iconName,
          origin: CategoryMatchOrigin.fallback,
          confidence: 0.72,
        );
      }
    }

    // 6. Low-confidence fallback (candidate for Stage 2 Groq AI enrichment)
    final fallbackCat = existingCategories
        .where((c) =>
            c.categoryPk != '0' &&
            c.mainCategoryPk == null &&
            c.income == isIncome)
        .firstOrNull;
    return SmartCategoryMatch(
      categoryName: fallbackCat?.name ?? (isIncome ? 'Thu nhập' : 'Chi tiêu khác'),
      matchedCategoryPk: fallbackCat?.categoryPk,
      iconName: !isPlaceholderOrEmptyIcon(fallbackCat?.iconName)
          ? fallbackCat!.iconName
          : suggestVectorIconName(
              fallbackCat?.name ?? (isIncome ? 'Thu nhập' : 'Chi tiêu khác'),
              isIncome: isIncome,
            ),
      origin: CategoryMatchOrigin.fallback,
      confidence: 0.35,
    );
  }

  static TransactionCategory? _findExistingCategory(
    String rawName,
    List<TransactionCategory> existing,
  ) {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return null;
    for (final c in existing) {
      if (c.categoryPk == '0') continue;
      if (c.name == trimmed) return c;
    }
    final lower = trimmed.toLowerCase();
    for (final c in existing) {
      if (c.categoryPk == '0') continue;
      if (c.name.trim().toLowerCase() == lower) return c;
    }
    final norm = normalizeVi(trimmed);
    for (final c in existing) {
      if (c.categoryPk == '0') continue;
      if (normalizeVi(c.name) == norm) return c;
    }
    return null;
  }

  static _BuiltinSlot? _matchSlotAlias(String rawCategory) {
    final norm = normalizeVi(rawCategory);
    if (norm.isEmpty) return null;
    for (final slot in _builtinSlots.values) {
      if (slot.aliases.contains(norm) || normalizeVi(slot.defaultVi) == norm) {
        return slot;
      }
    }
    for (final slot in _builtinSlots.values) {
      for (final a in slot.aliases) {
        if (a.length >= 4 && norm.contains(a)) {
          return slot;
        }
      }
    }
    return null;
  }

  static TransactionCategory? _resolveSlotToExisting(
    _BuiltinSlot slot,
    List<TransactionCategory> existing,
  ) {
    for (final c in existing) {
      if (c.categoryPk == slot.pk) return c;
    }
    for (final c in existing) {
      if (c.categoryPk == '0') continue;
      final normName = normalizeVi(c.name);
      if (normName == normalizeVi(slot.defaultVi) ||
          slot.aliases.contains(normName)) {
        return c;
      }
    }
    for (final c in existing) {
      if (c.categoryPk == '0') continue;
      if (c.iconName == slot.iconName) return c;
    }
    return null;
  }
}

class _BuiltinSlot {
  final String pk;
  final String defaultVi;
  final String iconName;
  final bool isIncome;
  final List<String> aliases;

  const _BuiltinSlot({
    required this.pk,
    required this.defaultVi,
    required this.iconName,
    this.isIncome = false,
    required this.aliases,
  });
}
