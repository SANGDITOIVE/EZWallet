import 'dart:math';
import 'dart:ui';

import 'package:budget/colors.dart';
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/theme/pro_lucide_icons.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:budget/widgets/categoryIcon.dart';
import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/material.dart';

/// Settings key storing ordered list of user-pinned category PKs for the
/// curved quick-category strip (shared across Mobile & Tablet).
const String kPinnedQuickCategoriesKey = 'pinnedQuickCategoryPks';

/// Incremented whenever the user changes pinned quick categories so both
/// Mobile's quick-add overlay and Tablet's Dock bubble menu refresh live.
final ValueNotifier<int> quickCategoriesRevision = ValueNotifier<int>(0);

/// Returns the ordered list of pinned category PKs from `appStateSettings`.
List<String> getPinnedQuickCategoryPks() {
  final dynamic raw = appStateSettings[kPinnedQuickCategoriesKey];
  if (raw is List) {
    final List<String> out = <String>[];
    for (final dynamic item in raw) {
      if (item is String && item.isNotEmpty && !out.contains(item)) {
        out.add(item);
      }
    }
    return out;
  }
  return const <String>[];
}

/// Persists pinned category PKs and broadcasts a live refresh signal.
Future<void> savePinnedQuickCategoryPks(List<String> pks) async {
  final List<String> cleaned = <String>[];
  for (final String pk in pks) {
    if (pk.isNotEmpty && !cleaned.contains(pk)) {
      cleaned.add(pk);
    }
  }
  await updateSettings(
    kPinnedQuickCategoriesKey,
    cleaned,
    updateGlobalState: false,
  );
  quickCategoriesRevision.value++;
}

/// Loads quick categories ordered by:
/// 1. User-pinned categories (in exact user order)
/// 2. Most-used & recent categories (from the latest 250 transactions)
/// 3. Remaining top-level categories
Future<List<TransactionCategory>> loadSmartQuickCategories({
  int limit = 12,
}) async {
  try {
    final List<TransactionCategory> allCats =
        await database.getAllCategories(includeSubCategories: false);
    if (allCats.isEmpty) return const <TransactionCategory>[];

    final Map<String, TransactionCategory> byPk = <String, TransactionCategory>{
      for (final TransactionCategory c in allCats) c.categoryPk: c,
    };

    // 1. Pinned categories first
    final List<String> pinnedPks = getPinnedQuickCategoryPks();
    final List<TransactionCategory> ordered = <TransactionCategory>[];
    final Set<String> used = <String>{};

    for (final String pk in pinnedPks) {
      final TransactionCategory? cat = byPk[pk];
      if (cat != null && used.add(pk)) {
        ordered.add(cat);
      }
    }

    // 2. Score non-pinned categories by recent frequency + recency boost
    final Map<String, double> scores = <String, double>{};
    try {
      final List<Transaction> recentTxns = await (database.select(
        database.transactions,
      )
            ..orderBy([
              (t) => OrderingTerm.desc(t.dateCreated),
            ])
            ..limit(250))
          .get();

      final DateTime now = DateTime.now();
      for (final Transaction tx in recentTxns) {
        final String pk = tx.categoryFk;
        if (used.contains(pk) || !byPk.containsKey(pk)) continue;
        final int daysAgo = max(0, now.difference(tx.dateCreated).inDays);
        // Recent transactions carry slightly higher weight than older ones.
        final double recencyWeight = 1.0 + (daysAgo <= 7 ? 0.8 : (daysAgo <= 30 ? 0.4 : 0.0));
        scores[pk] = (scores[pk] ?? 0.0) + recencyWeight;
      }
    } catch (_) {
      // Ignore query failures in isolated tests; fall through to default order.
    }

    final List<String> scoredPks = scores.keys.toList()
      ..sort((a, b) => (scores[b] ?? 0).compareTo(scores[a] ?? 0));

    for (final String pk in scoredPks) {
      final TransactionCategory? cat = byPk[pk];
      if (cat != null && used.add(pk)) {
        ordered.add(cat);
      }
    }

    // 3. Remaining categories (loan-related first as a sensible cold-start fallback)
    final List<TransactionCategory> loanFallback = <TransactionCategory>[];
    final List<TransactionCategory> otherFallback = <TransactionCategory>[];
    for (final TransactionCategory c in allCats) {
      if (used.contains(c.categoryPk)) continue;
      final String lower = c.name.toLowerCase();
      final bool isLoanCat = lower.contains('cho vay') ||
          lower.contains('vay nợ') ||
          lower.contains('nợ được trả') ||
          lower.contains('thu nợ') ||
          lower.contains('trả nợ') ||
          lower.contains('lent') ||
          lower.contains('borrow') ||
          lower.contains('loan');
      if (isLoanCat) {
        loanFallback.add(c);
      } else {
        otherFallback.add(c);
      }
    }

    ordered.addAll(loanFallback);
    ordered.addAll(otherFallback);

    if (limit > 0 && ordered.length > limit) {
      return ordered.take(limit).toList(growable: false);
    }
    return ordered;
  } catch (_) {
    return const <TransactionCategory>[];
  }
}

/// Compact category icon/emoji glyph shared across quick-category strip and picker.
class QuickCategoryGlyph extends StatelessWidget {
  const QuickCategoryGlyph({
    super.key,
    required this.category,
    required this.size,
  });

  final TransactionCategory category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final String emoji = (category.emojiIconName ?? '').trim();
    if (emoji.isNotEmpty) {
      return Text(
        emoji,
        style: TextStyle(fontSize: size * 0.95, height: 1.0),
      );
    }
    final ProTokens? pro = context.maybePro;
    if (pro != null) {
      return Icon(
        lucideCategoryIconFor(
          category.iconName,
          categoryName: category.name,
          isIncome: category.income,
        ),
        size: size,
        color: proIconColor(context),
      );
    }
    final Color catColor = HexColor(
      category.colour,
      defaultColor: Theme.of(context).colorScheme.primary,
    );
    return CategoryIcon(
      category: category,
      categoryPk: category.categoryPk,
      size: size,
      sizePadding: 0,
      margin: EdgeInsetsDirectional.zero,
      noBackground: true,
      canEditByLongPress: false,
      tintColor: catColor,
    );
  }
}

/// Curved horizontal scrollable focus strip with dimmed left/right edges,
/// subtle wheel tilt, focus scaling, blur backdrop, and scroll haptics.
/// Shared by both Mobile's quick-add overlay and Tablet's expanded `+` BubbleMenu.
class CurvedFocusCategoryStrip extends StatefulWidget {
  final List<TransactionCategory> categories;
  final bool isDark;
  final ValueChanged<TransactionCategory> onSelect;
  final double height;

  const CurvedFocusCategoryStrip({
    super.key,
    required this.categories,
    required this.isDark,
    required this.onSelect,
    this.height = 54,
  });

  @override
  State<CurvedFocusCategoryStrip> createState() =>
      _CurvedFocusCategoryStripState();
}

class _CurvedFocusCategoryStripState extends State<CurvedFocusCategoryStrip> {
  final ScrollController _scrollController = ScrollController();
  List<GlobalKey> _itemKeys = <GlobalKey>[];
  int _lastHapticStep = -1;
  bool _wasAtMin = true;
  bool _wasAtMax = false;
  DateTime _lastTickAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _syncKeys();
    _scrollController.addListener(_handleScrollHaptics);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  void _syncKeys() {
    if (_itemKeys.length != widget.categories.length) {
      _itemKeys = List<GlobalKey>.generate(
        widget.categories.length,
        (_) => GlobalKey(),
      );
    }
  }

  @override
  void didUpdateWidget(covariant CurvedFocusCategoryStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.categories.length != widget.categories.length) {
      _syncKeys();
    }
  }

  void _handleScrollHaptics() {
    if (!_scrollController.hasClients) return;
    final ScrollPosition pos = _scrollController.position;
    final double px = pos.pixels;
    final double minPx = pos.minScrollExtent;
    final double maxPx = pos.maxScrollExtent;
    if (maxPx <= minPx) return;

    final bool atMin = px <= minPx + 1.0;
    final bool atMax = px >= maxPx - 1.0;
    if (atMin && !_wasAtMin) {
      _wasAtMin = true;
      HapticService.instance.play(Haptic.snap);
      return;
    } else if (!atMin) {
      _wasAtMin = false;
    }
    if (atMax && !_wasAtMax) {
      _wasAtMax = true;
      HapticService.instance.play(Haptic.snap);
      return;
    } else if (!atMax) {
      _wasAtMax = false;
    }

    const double approxItemWidth = 96.0;
    final int step = ((px - minPx) / approxItemWidth).round();
    if (step != _lastHapticStep) {
      final DateTime now = DateTime.now();
      if (now.difference(_lastTickAt).inMilliseconds >= 55) {
        _lastHapticStep = step;
        _lastTickAt = now;
        HapticService.instance.play(Haptic.select);
      }
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScrollHaptics);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.categories.isEmpty) return const SizedBox.shrink();
    _syncKeys();

    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double viewportWidth = constraints.maxWidth;
          final double halfViewport = viewportWidth / 2;
          final double edgePad = max(24.0, viewportWidth * 0.14);

          return ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (Rect bounds) {
              return const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Colors.transparent,
                  Colors.white,
                  Colors.white,
                  Colors.transparent,
                ],
                stops: [0.0, 0.16, 0.84, 1.0],
              ).createShader(bounds);
            },
            child: AnimatedBuilder(
              animation: _scrollController,
              builder: (context, _) {
                final RenderBox? listBox =
                    context.findRenderObject() as RenderBox?;
                return ListView.separated(
                  controller: _scrollController,
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.symmetric(horizontal: edgePad),
                  itemCount: widget.categories.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final cat = widget.categories[i];

                    double normOffset = 0.0;
                    final itemContext = _itemKeys[i].currentContext;
                    if (itemContext != null &&
                        listBox != null &&
                        listBox.hasSize) {
                      final RenderBox? itemBox =
                          itemContext.findRenderObject() as RenderBox?;
                      if (itemBox != null && itemBox.hasSize) {
                        final Offset itemGlobalCenter = itemBox.localToGlobal(
                          Offset(itemBox.size.width / 2, 0),
                        );
                        final Offset itemLocalCenter =
                            listBox.globalToLocal(itemGlobalCenter);
                        normOffset = ((itemLocalCenter.dx - halfViewport) /
                                max(1.0, halfViewport))
                            .clamp(-1.15, 1.15);
                      }
                    }

                    final double absOffset = normOffset.abs();
                    final double arcDropY = absOffset * absOffset * 9.0;
                    final double tiltRad = normOffset * 0.055;
                    final double scale =
                        (1.0 - absOffset * 0.13).clamp(0.85, 1.0);
                    final double pillOpacity =
                        (1.0 - absOffset * 0.42).clamp(0.45, 1.0);

                    return Center(
                      child: KeyedSubtree(
                        key: _itemKeys[i],
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..translate(0.0, arcDropY)
                            ..rotateZ(tiltRad)
                            ..scale(scale, scale),
                          child: Opacity(
                            opacity: pillOpacity,
                            child: GestureDetector(
                              onTap: () => widget.onSelect(cat),
                              child: Builder(builder: (context) {
                                final ProTokens? pro = context.maybePro;
                                final Widget pillBody = Container(
                                  height: 40,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    color: pro != null
                                        ? pro.surfaceHigh
                                        : (widget.isDark
                                            ? const Color(0xCC1E212B)
                                            : Colors.white.withOpacity(0.92)),
                                    border: Border.all(
                                      color: pro != null
                                          ? pro.borderSubtle
                                          : (widget.isDark
                                              ? Colors.white.withOpacity(0.20)
                                              : Colors.black.withOpacity(0.08)),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      QuickCategoryGlyph(
                                        category: cat,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 7),
                                      Text(
                                        cat.name,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: pro?.textPrimary ??
                                              (widget.isDark
                                                  ? Colors.white
                                                  : const Color(0xFF1A1D26)),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                                if (pro != null) {
                                  return pillBody;
                                }
                                return ClipRRect(
                                  borderRadius: BorderRadius.circular(20),
                                  child: BackdropFilter(
                                    filter: ImageFilter.blur(
                                        sigmaX: 16, sigmaY: 16),
                                    child: pillBody,
                                  ),
                                );
                              }),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }
}

/// Tablet-only curved horizontal focus strip optimized for silky-smooth
/// 60–120fps scrolling (zero `GlobalKey.localToGlobal` per frame, zero
/// `ListView` rebuilds on scroll, zero per-pill `Opacity` saveLayers, and
/// pure GPU `Transform`s computed from pre-measured pill widths).
///
/// Phone continues using [CurvedFocusCategoryStrip] untouched (0px diff).
class TabletCurvedCategoryStrip extends StatefulWidget {
  final List<TransactionCategory> categories;
  final bool isDark;
  final ValueChanged<TransactionCategory> onSelect;
  final double height;

  const TabletCurvedCategoryStrip({
    super.key,
    required this.categories,
    required this.isDark,
    required this.onSelect,
    this.height = 58,
  });

  @override
  State<TabletCurvedCategoryStrip> createState() =>
      _TabletCurvedCategoryStripState();
}

class _TabletCurvedCategoryStripState extends State<TabletCurvedCategoryStrip> {
  static const double _itemGap = 8.0;
  static const double _pillHeight = 40.0;
  static const double _horizontalPadding = 13.0;
  static const double _iconSize = 18.0;
  static const double _iconGap = 7.0;
  static const double _borderExtra = 2.0;

  final ScrollController _scrollController = ScrollController();
  List<double> _itemWidths = const <double>[];
  List<double> _itemStarts = const <double>[];
  List<Widget> _cachedPills = const <Widget>[];
  int _lastHapticIdx = -1;
  bool _wasAtMin = true;
  bool _wasAtMax = false;
  DateTime _lastTickAt = DateTime.fromMillisecondsSinceEpoch(0);
  double _cachedTextScale = -1.0;
  bool? _cachedIsDark;
  bool? _cachedHasPro;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_handleScrollHaptics);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_handleScrollHaptics);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant TabletCurvedCategoryStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.categories != widget.categories ||
        oldWidget.isDark != widget.isDark) {
      _cachedPills = const <Widget>[];
      _itemWidths = const <double>[];
      _itemStarts = const <double>[];
    }
  }

  void _ensureMeasuredAndCached(BuildContext context, double textScale) {
    final ProTokens? pro = context.maybePro;
    final bool hasPro = pro != null;
    if (_cachedPills.length == widget.categories.length &&
        _cachedTextScale == textScale &&
        _cachedIsDark == widget.isDark &&
        _cachedHasPro == hasPro &&
        _itemWidths.length == widget.categories.length) {
      return;
    }

    _cachedTextScale = textScale;
    _cachedIsDark = widget.isDark;
    _cachedHasPro = hasPro;

    final TextStyle labelStyle = TextStyle(
      fontSize: 13.0,
      fontWeight: FontWeight.w600,
      color: pro?.textPrimary ??
          (widget.isDark ? Colors.white : const Color(0xFF1A1D26)),
    );

    final List<double> widths = <double>[];
    final List<double> starts = <double>[];
    final List<Widget> pills = <Widget>[];

    double cursor = 0.0;
    for (final TransactionCategory cat in widget.categories) {
      final TextPainter tp = TextPainter(
        text: TextSpan(text: cat.name, style: labelStyle),
        maxLines: 1,
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.linear(textScale),
      )..layout();
      final double pillW = _horizontalPadding * 2 +
          _iconSize +
          _iconGap +
          tp.width.ceilToDouble() +
          _borderExtra;
      widths.add(pillW);
      starts.add(cursor);
      cursor += pillW + _itemGap;

      pills.add(
        RepaintBoundary(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => widget.onSelect(cat),
            child: Container(
              height: _pillHeight,
              padding: const EdgeInsets.symmetric(
                horizontal: _horizontalPadding,
                vertical: 6,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: pro != null
                    ? pro.surfaceHigh
                    : (widget.isDark
                        ? const Color(0xE61E212B)
                        : Colors.white.withOpacity(0.95)),
                border: Border.all(
                  color: pro != null
                      ? pro.borderSubtle
                      : (widget.isDark
                          ? Colors.white.withOpacity(0.20)
                          : Colors.black.withOpacity(0.08)),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  QuickCategoryGlyph(category: cat, size: _iconSize),
                  const SizedBox(width: _iconGap),
                  Text(
                    cat.name,
                    maxLines: 1,
                    style: labelStyle,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    _itemWidths = widths;
    _itemStarts = starts;
    _cachedPills = pills;
  }

  void _handleScrollHaptics() {
    if (!_scrollController.hasClients || _itemStarts.isEmpty) return;
    final ScrollPosition pos = _scrollController.position;
    final double px = pos.pixels;
    final double minPx = pos.minScrollExtent;
    final double maxPx = pos.maxScrollExtent;
    if (maxPx <= minPx) return;

    final bool atMin = px <= minPx + 1.0;
    final bool atMax = px >= maxPx - 1.0;
    if (atMin && !_wasAtMin) {
      _wasAtMin = true;
      HapticService.instance.play(Haptic.snap);
      return;
    } else if (!atMin) {
      _wasAtMin = false;
    }
    if (atMax && !_wasAtMax) {
      _wasAtMax = true;
      HapticService.instance.play(Haptic.snap);
      return;
    } else if (!atMax) {
      _wasAtMax = false;
    }

    final double centerX = px + pos.viewportDimension * 0.5;
    int closest = 0;
    double bestDist = double.infinity;
    for (int i = 0; i < _itemStarts.length; i++) {
      final double itemCenter = _itemStarts[i] + _itemWidths[i] * 0.5;
      final double d = (itemCenter - centerX).abs();
      if (d < bestDist) {
        bestDist = d;
        closest = i;
      }
    }
    if (closest != _lastHapticIdx) {
      final DateTime now = DateTime.now();
      if (now.difference(_lastTickAt).inMilliseconds >= 70) {
        _lastHapticIdx = closest;
        _lastTickAt = now;
        HapticService.instance.play(Haptic.select);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.categories.isEmpty) return const SizedBox.shrink();
    final double textScale = MediaQuery.textScalerOf(context).scale(1.0);
    _ensureMeasuredAndCached(context, textScale);

    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double viewportWidth = constraints.maxWidth;
          final double halfViewport = max(1.0, viewportWidth * 0.5);
          final double edgePad = max(18.0, viewportWidth * 0.06);

          return ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (Rect bounds) {
              return const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: <Color>[
                  Colors.transparent,
                  Colors.white,
                  Colors.white,
                  Colors.transparent,
                ],
                stops: <double>[0.0, 0.10, 0.90, 1.0],
              ).createShader(bounds);
            },
            child: SingleChildScrollView(
              controller: _scrollController,
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(
                decelerationRate: ScrollDecelerationRate.fast,
              ),
              padding: EdgeInsets.symmetric(horizontal: edgePad),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: List<Widget>.generate(
                  _cachedPills.length,
                  (int i) {
                    final double itemCenterBase =
                        edgePad + _itemStarts[i] + _itemWidths[i] * 0.5;
                    final Widget pill = AnimatedBuilder(
                      animation: _scrollController,
                      child: _cachedPills[i],
                      builder: (BuildContext _, Widget? child) {
                        final double scrollPx = _scrollController.hasClients
                            ? _scrollController.offset
                            : 0.0;
                        final double normOffset =
                            ((itemCenterBase - scrollPx - halfViewport) /
                                    halfViewport)
                                .clamp(-1.2, 1.2);
                        final double absOffset = normOffset.abs();
                        final double arcDropY = absOffset * absOffset * 13.0;
                        final double tiltRad = normOffset * 0.05;
                        final double scale =
                            (1.0 - absOffset * 0.12).clamp(0.84, 1.0);
                        return Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..translate(0.0, arcDropY)
                            ..rotateZ(tiltRad)
                            ..scale(scale, scale),
                          child: child,
                        );
                      },
                    );
                    if (i == _cachedPills.length - 1) return pill;
                    return Padding(
                      padding: const EdgeInsets.only(right: _itemGap),
                      child: pill,
                    );
                  },
                  growable: false,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Modal sheet letting users pin/unpin & reorder categories shown first in the
/// curved quick-category strip (both Mobile & Tablet). Remaining slots
/// automatically prioritize most-used & recent categories.
Future<void> showQuickCategoriesSettingsSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _QuickCategoriesSettingsSheet(),
  );
}

class _QuickCategoriesSettingsSheet extends StatefulWidget {
  const _QuickCategoriesSettingsSheet();

  @override
  State<_QuickCategoriesSettingsSheet> createState() =>
      _QuickCategoriesSettingsSheetState();
}

class _QuickCategoriesSettingsSheetState
    extends State<_QuickCategoriesSettingsSheet> {
  List<TransactionCategory> _allCategories = <TransactionCategory>[];
  List<String> _pinnedPks = <String>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final List<TransactionCategory> cats =
        await database.getAllCategories(includeSubCategories: false);
    if (!mounted) return;
    setState(() {
      _allCategories = cats;
      _pinnedPks = List<String>.from(getPinnedQuickCategoryPks())
          .where((pk) => cats.any((c) => c.categoryPk == pk))
          .toList();
      _loading = false;
    });
  }

  Future<void> _persist() async {
    await savePinnedQuickCategoryPks(_pinnedPks);
  }

  void _togglePin(String pk) {
    HapticService.instance.play(Haptic.select);
    setState(() {
      if (_pinnedPks.contains(pk)) {
        _pinnedPks.remove(pk);
      } else {
        _pinnedPks.add(pk);
      }
    });
    _persist();
  }

  void _movePinned(int oldIndex, int newIndex) {
    HapticService.instance.play(Haptic.snap);
    setState(() {
      if (newIndex > oldIndex) newIndex -= 1;
      final String item = _pinnedPks.removeAt(oldIndex);
      _pinnedPks.insert(newIndex, item);
    });
    _persist();
  }

  @override
  Widget build(BuildContext context) {
    final bool isVi = isVietnameseLocale(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color bg = isDark ? const Color(0xFF16181F) : Colors.white;
    final Color cardBg = isDark ? const Color(0xFF222531) : const Color(0xFFF4F6FA);
    final Color primary = Theme.of(context).colorScheme.primary;
    final Map<String, TransactionCategory> byPk = <String, TransactionCategory>{
      for (final TransactionCategory c in _allCategories) c.categoryPk: c,
    };
    final List<TransactionCategory> unpinned = _allCategories
        .where((c) => !_pinnedPks.contains(c.categoryPk))
        .toList(growable: false);

    return DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      expand: false,
      builder: (_, scrollCtrl) {
        return Container(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.black12,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 14, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        isVi ? 'Danh mục nhanh' : 'Quick Categories',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (_pinnedPks.isNotEmpty)
                      TextButton(
                        onPressed: () {
                          HapticService.instance.play(Haptic.tap);
                          setState(() => _pinnedPks.clear());
                          _persist();
                        },
                        child: Text(isVi ? 'Bỏ ghim hết' : 'Clear pins'),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    isVi
                        ? 'Danh mục đã ghim luôn hiện trước (kéo để sắp xếp). Các vị trí còn lại tự động ưu tiên danh mục hay dùng & gần đây.'
                        : 'Pinned categories always appear first (drag to reorder). Remaining slots auto-fill with your most-used & recent categories.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: isDark ? Colors.white60 : Colors.black54,
                      height: 1.35,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        controller: scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        children: [
                          if (_pinnedPks.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
                              child: Text(
                                isVi
                                    ? 'ĐÃ GHIM (${_pinnedPks.length})'
                                    : 'PINNED (${_pinnedPks.length})',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.6,
                                  color: primary,
                                ),
                              ),
                            ),
                            ReorderableListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: _pinnedPks.length,
                              onReorder: _movePinned,
                              itemBuilder: (_, idx) {
                                final String pk = _pinnedPks[idx];
                                final TransactionCategory? cat = byPk[pk];
                                if (cat == null) {
                                  return SizedBox.shrink(key: ValueKey(pk));
                                }
                                return Container(
                                  key: ValueKey(pk),
                                  margin: const EdgeInsets.only(bottom: 8),
                                  decoration: BoxDecoration(
                                    color: cardBg,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: primary.withOpacity(0.35),
                                      width: 1,
                                    ),
                                  ),
                                  child: ListTile(
                                    dense: true,
                                    leading: QuickCategoryGlyph(
                                      category: cat,
                                      size: 22,
                                    ),
                                    title: Text(
                                      cat.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                      ),
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        IconButton(
                                          icon: const Icon(
                                            Icons.push_pin_rounded,
                                            size: 18,
                                          ),
                                          color: primary,
                                          onPressed: () => _togglePin(pk),
                                        ),
                                        Icon(
                                          Icons.drag_handle_rounded,
                                          size: 20,
                                          color: isDark
                                              ? Colors.white54
                                              : Colors.black45,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 12),
                          ],
                          Padding(
                            padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
                            child: Text(
                              isVi
                                  ? 'TỰ ĐỘNG THEO TẦN SUẤT (CHẠM ĐỂ GHIM)'
                                  : 'AUTO BY USAGE (TAP TO PIN)',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                                color: isDark ? Colors.white54 : Colors.black54,
                              ),
                            ),
                          ),
                          for (final TransactionCategory cat in unpinned)
                            Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(
                                color: cardBg,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: ListTile(
                                dense: true,
                                onTap: () => _togglePin(cat.categoryPk),
                                leading: QuickCategoryGlyph(
                                  category: cat,
                                  size: 22,
                                ),
                                title: Text(
                                  cat.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                    fontSize: 14,
                                  ),
                                ),
                                trailing: Icon(
                                  Icons.push_pin_outlined,
                                  size: 18,
                                  color: isDark ? Colors.white54 : Colors.black45,
                                ),
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
