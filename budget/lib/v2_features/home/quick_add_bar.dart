import 'dart:math';
import 'dart:ui';

import 'package:budget/colors.dart';
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_primitives.dart';
import 'package:budget/core/theme/pro_lucide_icons.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/functions.dart';
import 'package:budget/v2_core/brands/brand_catalog.dart';
import 'package:budget/v2_core/brands/brand_widgets.dart';
import 'package:budget/pages/addWalletPage.dart';
import 'package:budget/pages/editCategoriesPage.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/theme/notion_tokens.dart';
import 'package:budget/v2_core/widgets/distortion_wave.dart';
import 'package:budget/v2_data/db/v2_db_provider.dart';
import 'package:budget/v2_features/receipt_ocr/ocr_scanner_page.dart';
import 'package:budget/widgets/categoryIcon.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/openSnackbar.dart';
import 'package:budget/widgets/tappable.dart';
import 'package:budget/widgets/textWidgets.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:budget/v2_core/localization/v2_locale.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' hide Provider;
import 'package:math_expressions/math_expressions.dart';
import 'package:provider/provider.dart';

/// Shows the horizontal quick-add bar sliding up from the bottom menu bar:
/// - Optional horizontal category suggestion bubbles on top
/// - Full-width horizontal rectangular cluster: [ Spend | Income | Transfer | Camera (icon only) ]
Future<void> showQuickAddFromBottomBar(
  BuildContext context, {
  VoidCallback? onScanCompleted,
  String? initialWalletPk,
}) async {
  final bool isSubPage = Navigator.of(context).canPop();
  final double bottomOffset = isSubPage
      ? max(16.0, MediaQuery.paddingOf(context).bottom + 16.0) + 74.0
      : max(10.0, MediaQuery.paddingOf(context).bottom + 6.0) + 96.0;

  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'QuickAdd',
    barrierColor: Colors.black.withOpacity(0.45),
    transitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (dialogCtx, anim, secondaryAnim) {
      return _QuickAddBottomOverlay(
        bottomOffset: bottomOffset,
        parentContext: context,
        animation: anim,
        onScanCompleted: onScanCompleted,
        initialWalletPk: initialWalletPk,
      );
    },
    transitionBuilder: (ctx, anim, secondaryAnim, child) => child,
  );
}

class _QuickAddBottomOverlay extends StatelessWidget {
  final double bottomOffset;
  final BuildContext parentContext;
  final Animation<double> animation;
  final VoidCallback? onScanCompleted;
  final String? initialWalletPk;

  const _QuickAddBottomOverlay({
    required this.bottomOffset,
    required this.parentContext,
    required this.animation,
    this.onScanCompleted,
    this.initialWalletPk,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = Theme.of(context).colorScheme.primary;
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          // Tap outside to dismiss
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).pop(),
              child: const SizedBox.expand(),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            bottom: bottomOffset,
            child: ClipRect(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: FadeTransition(
                  opacity: curved,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
                    alignment: Alignment.bottomCenter,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.05),
                        end: Offset.zero,
                      ).animate(curved),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                // Top curved, edge-faded horizontal category suggestion strip
                FutureBuilder<List<TransactionCategory>>(
                  future: database.getAllCategories(includeSubCategories: false),
                  builder: (ctx, snap) {
                    final cats = (snap.data ?? const <TransactionCategory>[])
                        .take(10)
                        .toList();
                    if (cats.isEmpty) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _CurvedFocusCategoryStrip(
                        categories: cats,
                        isDark: isDark,
                        onSelect: (cat) {
                          HapticService.instance.play(Haptic.select);
                          Navigator.of(context).pop();
                          showCategoryFirstTransactionForm(
                            parentContext,
                            initialCategory: cat,
                            initialIsIncome: cat.income,
                            initialWalletPk: initialWalletPk,
                          );
                        },
                      ),
                    );
                  },
                ),

                // Horizontal rectangular cluster: Spend | Income | Transfer | Camera (no title)
                Builder(builder: (context) {
                  final ProTokens? pro = context.maybePro;
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: NotionMetrics.screenPadding),
                    child: Container(
                      height: 64,
                      decoration: BoxDecoration(
                        borderRadius:
                            BorderRadius.circular(NotionMetrics.radiusCard),
                        gradient: pro?.gradCard,
                        color: pro != null
                            ? null
                            : (isDark
                                ? const Color(0xFF161616)
                                : NotionColors.pureWhite),
                        border: Border.all(
                          width: 1,
                          color: pro != null
                              ? pro.borderSubtle
                              : (isDark
                                  ? Colors.white.withOpacity(0.14)
                                  : NotionColors.hairlineBorder),
                        ),
                        boxShadow: pro != null
                            ? [pro.shadowAmbient, pro.shadowKey]
                            : (isDark
                                ? [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.42),
                                      blurRadius: 18,
                                      offset: const Offset(0, 6),
                                    ),
                                  ]
                                : const [
                                    BoxShadow(
                                      color: Color(0x14000000),
                                      blurRadius: 12,
                                      offset: Offset(0, 4),
                                    ),
                                  ]),
                      ),
                      child: ClipRRect(
                        borderRadius:
                            BorderRadius.circular(NotionMetrics.radiusCard),
                        child: Row(
                          children: [
                            Expanded(
                              child: _QuickClusterButton(
                                icon: pro != null
                                    ? LucideIcons.trendingDown
                                    : Icons.trending_down_rounded,
                                label: 'expense'.tr(),
                                accent: pro?.expense ?? NotionColors.coral,
                                onTap: () {
                                  HapticService.instance.play(Haptic.tap);
                                  Navigator.of(context).pop();
                                  showCategoryFirstPickerAndForm(
                                    parentContext,
                                    isIncome: false,
                                    initialWalletPk: initialWalletPk,
                                  );
                                },
                              ),
                            ),
                            _ClusterDivider(isDark: isDark),
                            Expanded(
                              child: _QuickClusterButton(
                                icon: pro != null
                                    ? LucideIcons.trendingUp
                                    : Icons.trending_up_rounded,
                                label: 'income'.tr(),
                                accent: pro?.income ?? NotionColors.incomeGreen,
                                onTap: () {
                                  HapticService.instance.play(Haptic.tap);
                                  Navigator.of(context).pop();
                                  showCategoryFirstPickerAndForm(
                                    parentContext,
                                    isIncome: true,
                                    initialWalletPk: initialWalletPk,
                                  );
                                },
                              ),
                            ),
                            _ClusterDivider(isDark: isDark),
                            Expanded(
                              child: _QuickClusterButton(
                                icon: pro != null
                                    ? LucideIcons.arrowLeftRight
                                    : Icons.swap_horiz_rounded,
                                label: 'transfer'.tr(),
                                accent: pro?.info ?? NotionColors.notionBlue,
                                onTap: () {
                                  HapticService.instance.play(Haptic.tap);
                                  Navigator.of(context).pop();
                                  _openTransferSheet(parentContext);
                                },
                              ),
                            ),
                          _ClusterDivider(isDark: isDark),
                          // Square Camera icon cell (no title)
                          SizedBox(
                            width: 64,
                            height: 64,
                            child: InkWell(
                              onTap: () {
                                HapticService.instance.play(Haptic.tap);
                                Navigator.of(context).pop();
                                _runReceiptScan(
                                  parentContext,
                                  onScanCompleted: onScanCompleted,
                                );
                              },
                              child: Center(
                                child: Container(
                                  width: NotionMetrics.minTapTarget,
                                  height: NotionMetrics.minTapTarget,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(
                                        NotionMetrics.radiusButton),
                                    color: pro != null
                                        ? (pro.isDark
                                            ? pro.brandLimeSoft
                                            : pro.bgElevated)
                                        : (isDark
                                            ? primary.withOpacity(0.18)
                                            : NotionColors.skyTint),
                                    border: Border.all(
                                      color: pro != null
                                          ? (pro.isDark
                                              ? pro.brandLime.withOpacity(0.32)
                                              : pro.borderSubtle)
                                          : (isDark
                                              ? primary.withOpacity(0.32)
                                              : NotionColors.hairlineBorder),
                                    ),
                                  ),
                                  child: Icon(
                                    pro != null
                                        ? LucideIcons.camera
                                        : Icons.camera_alt_rounded,
                                    size: 22,
                                    color: pro != null
                                        ? proIconColor(context)
                                        : (isDark
                                            ? primary
                                            : NotionColors.notionBlue),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
                }),
              ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CurvedFocusCategoryStrip extends StatefulWidget {
  final List<TransactionCategory> categories;
  final bool isDark;
  final ValueChanged<TransactionCategory> onSelect;

  const _CurvedFocusCategoryStrip({
    required this.categories,
    required this.isDark,
    required this.onSelect,
  });

  @override
  State<_CurvedFocusCategoryStrip> createState() =>
      _CurvedFocusCategoryStripState();
}

class _CurvedFocusCategoryStripState extends State<_CurvedFocusCategoryStrip> {
  final ScrollController _scrollController = ScrollController();
  late final List<GlobalKey> _itemKeys;
  int _lastHapticStep = -1;
  bool _wasAtMin = true;
  bool _wasAtMax = false;
  DateTime _lastTickAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _itemKeys = List<GlobalKey>.generate(
      widget.categories.length,
      (_) => GlobalKey(),
    );
    _scrollController.addListener(_handleScrollHaptics);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  void _handleScrollHaptics() {
    if (!_scrollController.hasClients) return;
    final ScrollPosition pos = _scrollController.position;
    final double px = pos.pixels;
    final double minPx = pos.minScrollExtent;
    final double maxPx = pos.maxScrollExtent;
    if (maxPx <= minPx) return;

    // Stronger haptic when hitting min/start or max/end edge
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

    // Subtle tick as each category pill passes across the viewport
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
    return SizedBox(
      height: 54,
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

                    // Compute normalized horizontal offset from viewport center (-1..1)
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
                    // Gentle downward arc + subtle wheel tilt + center focus scale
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
                                      _CategoryPickerGlyph(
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

class _ClusterDivider extends StatelessWidget {
  final bool isDark;
  const _ClusterDivider({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 34,
      color: isDark
          ? Colors.white.withOpacity(0.12)
          : Colors.black.withOpacity(0.08),
    );
  }
}

class _QuickClusterButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  const _QuickClusterButton({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 21, color: accent),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white : const Color(0xFF1F2430),
            ),
          ),
        ],
      ),
    );
  }
}

void openQuickTransferSheet(BuildContext context) => _openTransferSheet(context);

Future<void> runQuickReceiptScan(
  BuildContext context, {
  VoidCallback? onScanCompleted,
}) =>
    _runReceiptScan(context, onScanCompleted: onScanCompleted);

void _openTransferSheet(BuildContext context) {
  final allWallets = Provider.of<AllWallets>(context, listen: false);
  final selectedWallet =
      allWallets.indexedByPk[appStateSettings["selectedWalletPk"]] ??
          (allWallets.list.isNotEmpty ? allWallets.list.first : null);
  if (selectedWallet == null) return;
  openBottomSheet(
    context,
    fullSnap: true,
    TransferBalancePopup(
      allowEditWallet: true,
      wallet: selectedWallet,
    ),
  );
}

/// Opens receipt OCR scan flow directly from a home-screen widget shortcut.
Future<void> triggerReceiptScanFromWidget(BuildContext context) =>
    _runReceiptScan(context);

Future<void> _runReceiptScan(
  BuildContext context, {
  VoidCallback? onScanCompleted,
}) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final db = container.read(v2DatabaseProvider);
  if (db == null) return;

  final outcome = await OcrScannerPage.open(
    context,
    returnParsedOnly: false,
    prefs: sharedPreferences,
  );
  if (outcome == null || !context.mounted) return;

  final res = outcome.ingestionResult;
  if (res != null) {
    openSnackbar(
      SnackbarMessage(
        icon: Icons.document_scanner_rounded,
        title: 'v2.tabs.receipt_added_title'.tr(),
        description: res.parsed.merchantOrTitle,
      ),
    );
  }
  onScanCompleted?.call();
}

Future<TransactionCategory?> _showCategoryPickerSheet(
  BuildContext context, {
  required int initialFilterMode,
}) {
  // 0 = Expense, 1 = Income, 2 = All
  int filterMode = initialFilterMode;

  return showModalBottomSheet<TransactionCategory>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      final ProTokens? pro = sheetCtx.maybePro;
      final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
      final bg = pro?.bgElevated2 ?? (isDark ? const Color(0xFF1A1C24) : Colors.white);
      final cardBg = pro?.surfaceHigh ??
          (isDark ? const Color(0xFF232632) : const Color(0xFFF3F5F9));
      final accent = pro != null
          ? proIconColor(sheetCtx)
          : Theme.of(sheetCtx).colorScheme.primary;
      return StatefulBuilder(
        builder: (modalCtx, setModalState) {
          final bool? selectedIncome =
              filterMode == 2 ? null : (filterMode == 1);
          return DraggableScrollableSheet(
            initialChildSize: 0.72,
            minChildSize: 0.45,
            maxChildSize: 0.92,
            expand: false,
            builder: (_, scrollCtrl) {
              return Container(
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(28)),
                  border: pro != null
                      ? Border(top: BorderSide(color: pro.borderSubtle, width: 1))
                      : null,
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: pro?.borderStrong ?? Colors.grey.withOpacity(0.35),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 16, 8),
                      child: Row(
                        children: [
                          const Spacer(),
                          Text(
                            'category'.tr(),
                            style: Theme.of(sheetCtx)
                                .textTheme
                                .titleLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () {
                              pushRoute(sheetCtx, EditCategoriesPage());
                            },
                            style: TextButton.styleFrom(
                              backgroundColor: cardBg,
                              foregroundColor: pro?.textPrimary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                                side: pro != null
                                    ? BorderSide(color: pro.borderSubtle)
                                    : BorderSide.none,
                              ),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 8),
                            ),
                            child: Text('edit'.tr()),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: pro?.bgElevated ?? cardBg,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            for (final entry in [
                              (0, 'expense'.tr()),
                              (1, 'income'.tr()),
                              (2, 'all'.tr()),
                            ])
                              Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    HapticService.instance.play(Haptic.select);
                                    setModalState(() => filterMode = entry.$1);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 8),
                                    decoration: BoxDecoration(
                                      color: filterMode == entry.$1
                                          ? (pro != null
                                              ? (pro.isDark
                                                  ? pro.brandLimeSoft
                                                  : pro.surface)
                                              : accent.withOpacity(
                                                  isDark ? 0.24 : 0.14))
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(10),
                                      border: filterMode == entry.$1 &&
                                              pro != null &&
                                              !pro.isDark
                                          ? Border.all(color: pro.borderSubtle)
                                          : null,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      entry.$2,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: filterMode == entry.$1
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: filterMode == entry.$1
                                            ? accent
                                            : (pro?.textTertiary ??
                                                (isDark
                                                    ? Colors.white70
                                                    : Colors.black54)),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: StreamBuilder<List<TransactionCategory>>(
                        stream: database.watchAllCategories(
                          selectedIncome: selectedIncome,
                        ),
                        builder: (_, snapshot) {
                          final displayCats =
                              snapshot.data ?? const <TransactionCategory>[];
                          if (snapshot.connectionState ==
                                  ConnectionState.waiting &&
                              displayCats.isEmpty) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          if (displayCats.isEmpty) {
                            return Center(
                              child: TextFont(
                                text: 'no-categories'.tr(),
                                fontSize: 14,
                                textColor:
                                    isDark ? Colors.white54 : Colors.black45,
                              ),
                            );
                          }
                          return ListView.separated(
                            controller: scrollCtrl,
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            itemCount: displayCats.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final cat = displayCats[i];
                              return Tappable(
                                color: cardBg,
                                borderRadius: 16,
                                onTap: () {
                                  HapticService.instance.play(Haptic.select);
                                  Navigator.of(sheetCtx).pop(cat);
                                },
                                child: Container(
                                  decoration: pro != null
                                      ? BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(16),
                                          border: Border.all(
                                            color: pro.borderSubtle,
                                            width: 0.75,
                                          ),
                                        )
                                      : null,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 11),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 40,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: pro != null
                                              ? (pro.isDark
                                                  ? pro.brandLimeSoft
                                                  : pro.bgElevated)
                                              : accent.withOpacity(
                                                  isDark ? 0.16 : 0.10),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        alignment: Alignment.center,
                                        child: _CategoryPickerGlyph(
                                          category: cat,
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: TextFont(
                                          text: cat.name,
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w600,
                                          maxLines: 1,
                                        ),
                                      ),
                                      if (filterMode == 2)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 9, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: (cat.income
                                                    ? (pro?.income ??
                                                        Colors.green)
                                                    : (pro?.expense ??
                                                        Colors.redAccent))
                                                .withOpacity(0.14),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            cat.income
                                                ? 'income'.tr()
                                                : 'expense'.tr(),
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: cat.income
                                                  ? (pro?.income ??
                                                      Colors.green)
                                                  : (pro?.expense ??
                                                      Colors.redAccent),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      );
    },
  );
}

class _CategoryPickerGlyph extends StatelessWidget {
  const _CategoryPickerGlyph({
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

class _ThousandsDotInputFormatter extends TextInputFormatter {
  static String formatDigits(String raw) {
    if (raw.isEmpty) return '';
    // Keep math operators intact while formatting every integer segment with `.`
    final buffer = StringBuffer();
    final digitBuf = StringBuffer();
    void flushDigits() {
      if (digitBuf.isEmpty) return;
      String digits = digitBuf.toString();
      digitBuf.clear();
      // Preserve leading single zero only if entire token is zeros
      final trimmed = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
      final chars = trimmed.split('');
      for (int i = 0; i < chars.length; i++) {
        if (i > 0 && (chars.length - i) % 3 == 0) {
          buffer.write('.');
        }
        buffer.write(chars[i]);
      }
    }

    for (int i = 0; i < raw.length; i++) {
      final ch = raw[i];
      if (ch.codeUnitAt(0) >= 48 && ch.codeUnitAt(0) <= 57) {
        digitBuf.write(ch);
      } else if (ch == '.' || ch == ' ') {
        // Ignore existing thousand dots and spaces while re-grouping
        continue;
      } else {
        flushDigits();
        buffer.write(ch);
      }
    }
    flushDigits();
    return buffer.toString();
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Allow digits, math operators, dots, commas
    final sanitized = newValue.text.replaceAll(',', '.');
    final filtered = sanitized.replaceAll(RegExp(r'[^0-9+\-*/().]'), '');
    final formatted = formatDigits(filtered);

    // Compute adjusted cursor based on number of significant chars before cursor
    final beforeCursor = newValue.text
        .substring(0, newValue.selection.end.clamp(0, newValue.text.length))
        .replaceAll(RegExp(r'[.,\s]'), '');
    int targetOffset = formatted.length;
    if (beforeCursor.isEmpty) {
      targetOffset = 0;
    } else {
      int seen = 0;
      for (int i = 0; i < formatted.length; i++) {
        if (formatted[i] != '.') {
          seen++;
        }
        if (seen >= beforeCursor.length) {
          targetOffset = i + 1;
          break;
        }
      }
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(
        offset: targetOffset.clamp(0, formatted.length),
      ),
    );
  }
}

/// Step 1 of category-first transaction entry: pick Category first.
/// Stays live-synced with [EditCategoriesPage] via `database.watchAllCategories`
/// and lets the user toggle between Expense / Income / All directly.
Future<void> showCategoryFirstPickerAndForm(
  BuildContext context, {
  required bool isIncome,
  String? initialWalletPk,
}) async {
  final selectedCategory = await _showCategoryPickerSheet(
    context,
    initialFilterMode: isIncome ? 1 : 0,
  );
  if (selectedCategory == null || !context.mounted) return;
  await showCategoryFirstTransactionForm(
    context,
    initialCategory: selectedCategory,
    initialIsIncome: selectedCategory.income,
    initialWalletPk: initialWalletPk,
  );
}

/// Step 2 of category-first transaction entry: full detail form
/// (Category, Amount + Calculator + Currency + Paid, Account, Date + Today, Time, Name, MORE ^).
Future<void> showCategoryFirstTransactionForm(
  BuildContext context, {
  required TransactionCategory initialCategory,
  required bool initialIsIncome,
  String? initialWalletPk,
}) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => _CategoryFirstTransactionFormPage(
        initialCategory: initialCategory,
        initialIsIncome: initialIsIncome,
        initialWalletPk: initialWalletPk,
      ),
    ),
  );
}

class _CategoryFirstTransactionFormPage extends StatefulWidget {
  final TransactionCategory initialCategory;
  final bool initialIsIncome;
  final String? initialWalletPk;

  const _CategoryFirstTransactionFormPage({
    required this.initialCategory,
    required this.initialIsIncome,
    this.initialWalletPk,
  });

  @override
  State<_CategoryFirstTransactionFormPage> createState() =>
      _CategoryFirstTransactionFormPageState();
}

class _CategoryFirstTransactionFormPageState
    extends State<_CategoryFirstTransactionFormPage> {
  late TransactionCategory _selectedCategory;
  late bool _isIncome;
  bool _isPaid = true;
  bool _showMore = false;
  late String _selectedWalletPk;
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();

  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  final ShakeErrorController _amountShakeCtrl = ShakeErrorController();
  String? _selectedBrandId;

  BudgetReoccurence _reoccurrence = BudgetReoccurence.monthly;
  bool _doesRepeat = false;
  String _remindLabel = 'Don\'t remind';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
    _isIncome = widget.initialIsIncome;
    _selectedWalletPk =
        widget.initialWalletPk ?? appStateSettings["selectedWalletPk"] ?? "0";
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _nameCtrl.dispose();
    _notesCtrl.dispose();
    _amountShakeCtrl.dispose();
    super.dispose();
  }

  double? _evaluateAmount(String raw) {
    final cleaned = raw.replaceAll('.', '').replaceAll(',', '').trim();
    if (cleaned.isEmpty) return null;
    final direct = double.tryParse(cleaned);
    if (direct != null) return direct;
    try {
      final p = Parser();
      final exp = p.parse(cleaned);
      final val = exp.evaluate(EvaluationType.REAL, ContextModel());
      if (val is num && val.isFinite) return val.toDouble();
    } catch (_) {}
    return null;
  }

  Future<void> _pickCategory() async {
    final picked = await _showCategoryPickerSheet(
      context,
      initialFilterMode: _isIncome ? 1 : 0,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedCategory = picked;
        _isIncome = picked.income;
      });
    }
  }

  Future<void> _pickWallet(AllWallets allWallets) async {
    final picked = await showModalBottomSheet<TransactionWallet>(
      context: context,
      builder: (ctx) => ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: allWallets.list.length,
        itemBuilder: (_, i) {
          final w = allWallets.list[i];
          final walletBrandId = BrandTagCodec.decodeWalletIcon(w.iconName);
          return ListTile(
            leading: walletBrandId != null
                ? BrandIconWidget(brandId: walletBrandId, size: 30)
                : const Icon(Icons.account_balance_wallet_rounded),
            title: Text(w.name),
            subtitle: Text((w.currency ?? 'vnd').toUpperCase()),
            onTap: () => Navigator.of(ctx).pop(w),
          );
        },
      ),
    );
    if (picked != null && mounted) {
      setState(() => _selectedWalletPk = picked.walletPk);
    }
  }

  Future<void> _saveTransaction() async {
    if (_saving) return;
    final parsedAmount = _evaluateAmount(_amountCtrl.text);
    if (parsedAmount == null || parsedAmount <= 0) {
      _amountShakeCtrl.shake();
      openSnackbar(
        SnackbarMessage(
          icon: Icons.warning_amber_rounded,
          title: 'please-enter-amount'.tr(),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final combinedDateTime = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

      final tx = Transaction(
        transactionPk: "-1",
        pairedTransactionFk: null,
        name: _nameCtrl.text.trim().isEmpty
            ? _selectedCategory.name
            : _nameCtrl.text.trim(),
        amount: _isIncome ? parsedAmount.abs() : -parsedAmount.abs(),
        note: BrandTagCodec.encodeNoteWithBrand(
          _notesCtrl.text.trim(),
          _selectedBrandId,
        ),
        categoryFk: _selectedCategory.categoryPk,
        subCategoryFk: null,
        dateCreated: combinedDateTime,
        endDate: null,
        dateTimeModified: null,
        income: _isIncome,
        walletFk: _selectedWalletPk,
        paid: _doesRepeat ? false : _isPaid,
        skipPaid: false,
        type: _doesRepeat ? TransactionSpecialType.subscription : null,
        reoccurrence: _doesRepeat ? _reoccurrence : null,
        periodLength: _doesRepeat ? 1 : null,
        methodAdded: null,
        createdAnotherFutureTransaction: false,
        sharedKey: null,
        sharedOldKey: null,
        transactionOwnerEmail: null,
        transactionOriginalOwnerEmail: null,
        sharedStatus: null,
        sharedDateUpdated: null,
        sharedReferenceBudgetPk: null,
        upcomingTransactionNotification: null,
        originalDateDue: null,
        objectiveFk: null,
        objectiveLoanFk: null,
        budgetFksExclude: null,
      );

      await database.createOrUpdateTransaction(tx, insert: true);
      if (!mounted) return;
      HapticService.instance.play(Haptic.success);
      if (context.maybePro != null) {
        await showDialog<void>(
          context: context,
          barrierDismissible: true,
          barrierColor: Colors.black26,
          builder: (dlgCtx) => Center(
            child: ProSuccessCheck(
              playHaptic: false,
              onCompleted: () {
                Future.delayed(const Duration(milliseconds: 140), () {
                  if (Navigator.of(dlgCtx).canPop()) {
                    Navigator.of(dlgCtx).pop();
                  }
                });
              },
            ),
          ),
        );
      }
      if (!mounted) return;
      showDistortionWaveOverlay(
        context,
        type: DistortionWaveType.vertical,
        palette: _isIncome
            ? DistortionWavePalette.green
            : DistortionWavePalette.sunset,
        waveStyle: DistortionWaveStyle.subtle,
      );
      Navigator.of(context).pop();
      openSnackbar(
        SnackbarMessage(
          icon: Icons.check_circle_rounded,
          title: 'created-transaction'.tr(),
          description: tx.name,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final allWallets = Provider.of<AllWallets>(context);
    final wallet = allWallets.indexedByPk[_selectedWalletPk] ??
        (allWallets.list.isNotEmpty ? allWallets.list.first : null);
    final currencyCode =
        (wallet?.currency ?? 'vnd').toUpperCase();
    final primary = Theme.of(context).colorScheme.primary;
    final borderColor = isDark
        ? Colors.white.withOpacity(0.14)
        : Colors.black.withOpacity(0.12);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          _isIncome ? 'add-income'.tr() : 'add-expense'.tr(),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
              children: [
                // 1. Category selector
                _LabeledBox(
                  label: 'category'.tr(),
                  borderColor: borderColor,
                  onTap: _pickCategory,
                  child: Row(
                    children: [
                      _CategoryPickerGlyph(
                        category: _selectedCategory,
                        size: 22,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _selectedCategory.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      const Icon(Icons.arrow_drop_down_rounded),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 2. Amount + Currency + Paid toggle
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 5,
                      child: ShakeError(
                        controller: _amountShakeCtrl,
                        child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'amount'.tr(),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          suffixIcon: IconButton(
                            icon: Icon(
                              context.maybePro != null
                                  ? LucideIcons.calculator
                                  : Icons.calculate_outlined,
                              color: context.maybePro != null
                                  ? proIconColor(context)
                                  : null,
                            ),
                            onPressed: () {
                              final evaluated =
                                  _evaluateAmount(_amountCtrl.text);
                              if (evaluated != null) {
                                final formatted = _ThousandsDotInputFormatter
                                    .formatDigits(evaluated.round().toString());
                                _amountCtrl.value = TextEditingValue(
                                  text: formatted,
                                  selection: TextSelection.collapsed(
                                    offset: formatted.length,
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                        child: TextField(
                          controller: _amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: [
                            _ThousandsDotInputFormatter(),
                          ],
                          autofocus: true,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          decoration: const InputDecoration(
                            border: InputBorder.none,
                            isDense: true,
                            hintText: '10.000',
                          ),
                        ),
                      ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderColor),
                      ),
                      child: Text(
                        currencyCode,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      children: [
                        Text(
                          'paid'.tr(),
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        Switch(
                          value: _isPaid,
                          onChanged: (v) => setState(() => _isPaid = v),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 3. Account / Wallet selector
                _LabeledBox(
                  label: 'account'.tr(),
                  borderColor: borderColor,
                  onTap: () => _pickWallet(allWallets),
                  child: Row(
                    children: [
                      if (BrandTagCodec.decodeWalletIcon(wallet?.iconName) !=
                          null)
                        BrandIconWidget(
                          brandId:
                              BrandTagCodec.decodeWalletIcon(wallet?.iconName)!,
                          size: 24,
                        )
                      else
                        const Icon(Icons.credit_card_rounded, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          wallet?.name ?? 'account'.tr(),
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                      const Icon(Icons.arrow_drop_down_rounded),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 4. Date + Today pill
                Row(
                  children: [
                    Expanded(
                      child: _LabeledBox(
                        label: 'date'.tr(),
                        borderColor: borderColor,
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _selectedDate,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100),
                          );
                          if (picked != null) {
                            setState(() => _selectedDate = picked);
                          }
                        },
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                DateFormat.yMMMMd(
                                        safeLocaleOf(context).toLanguageTag())
                                    .format(_selectedDate),
                                style: const TextStyle(fontSize: 15),
                              ),
                            ),
                            const Icon(Icons.calendar_today_rounded, size: 18),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.tonal(
                      onPressed: () {
                        setState(() => _selectedDate = DateTime.now());
                      },
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 18),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text('today'.tr()),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // 5. Time
                _LabeledBox(
                  label: 'time'.tr(),
                  borderColor: borderColor,
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: _selectedTime,
                    );
                    if (picked != null) {
                      setState(() => _selectedTime = picked);
                    }
                  },
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _selectedTime.format(context),
                          style: const TextStyle(fontSize: 15),
                        ),
                      ),
                      const Icon(Icons.access_time_rounded, size: 20),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 6. Name
                TextField(
                  controller: _nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'name'.tr(),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                AnimatedBuilder(
                  animation: Listenable.merge([_nameCtrl, _notesCtrl]),
                  builder: (context, _) {
                    final combinedQuery =
                        '${_nameCtrl.text} ${_notesCtrl.text}'.trim();
                    return BrandSuggestionStrip(
                      queryText: combinedQuery,
                      selectedBrandId: _selectedBrandId,
                      preferBanks: false,
                      padding: const EdgeInsets.only(top: 8, bottom: 2),
                      onSelect: (brand) {
                        setState(() => _selectedBrandId = brand.id);
                      },
                      onClear: () {
                        setState(() => _selectedBrandId = null);
                      },
                      onOpenPicker: () async {
                        final res = await showBrandPickerSheet(
                          context,
                          initialBrandId: _selectedBrandId,
                          preferBanks: false,
                          initialQuery:
                              _selectedBrandId == null ? combinedQuery : null,
                        );
                        if (!mounted || res == null) return;
                        if (res == kBrandPickerCleared) {
                          setState(() => _selectedBrandId = null);
                        } else if (res is BrandItem) {
                          setState(() => _selectedBrandId = res.id);
                        }
                      },
                    );
                  },
                ),
                const SizedBox(height: 10),

                // 7. MORE ^ expandable toggle
                Center(
                  child: TextButton.icon(
                    onPressed: () => setState(() => _showMore = !_showMore),
                    icon: Icon(
                      _showMore
                          ? Icons.arrow_drop_up_rounded
                          : Icons.arrow_drop_down_rounded,
                    ),
                    label: Text(
                      'MORE',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.8,
                        color: primary,
                      ),
                    ),
                  ),
                ),

                if (_showMore) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: 'notes'.tr(),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _LabeledBox(
                    label: 'repeat'.tr(),
                    borderColor: borderColor,
                    onTap: () {
                      setState(() => _doesRepeat = !_doesRepeat);
                    },
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _doesRepeat
                                ? _reoccurrence.name.capitalizeFirst
                                : 'Does not repeat',
                          ),
                        ),
                        const Icon(Icons.arrow_drop_down_rounded),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _LabeledBox(
                    label: 'remind'.tr(),
                    borderColor: borderColor,
                    onTap: () {
                      setState(() {
                        _remindLabel = _remindLabel == "Don't remind"
                            ? "At time"
                            : "Don't remind";
                      });
                    },
                    child: Text(_remindLabel),
                  ),
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _isIncome,
                    onChanged: (v) => setState(() => _isIncome = v ?? false),
                    title: Text('income'.tr()),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                ],
              ],
            ),
          ),

          // Sticky Create / Cancel buttons
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    onPressed: _saving ? null : _saveTransaction,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                    ),
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            'create'.tr(),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text('cancel'.tr()),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LabeledBox extends StatelessWidget {
  final String label;
  final Color borderColor;
  final VoidCallback onTap;
  final Widget child;

  const _LabeledBox({
    required this.label,
    required this.borderColor,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: borderColor),
          ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        ),
        child: child,
      ),
    );
  }
}
