import 'dart:math';
import 'dart:ui';
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/motion/pressable.dart';
import 'package:budget/core/theme/app_style.dart';
import 'package:budget/core/theme/category_icon_resolver.dart';
import 'package:budget/core/theme/pro_lucide_icons.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/colors.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/demo/demo_tour_targets.dart';
import 'package:budget/pages/editBudgetPage.dart';
import 'package:budget/pages/editHomePage.dart';
import 'package:budget/pages/editObjectivesPage.dart';
import 'package:budget/pages/subscriptionsPage.dart';
import 'package:budget/pages/transactionsListPage.dart';
import 'package:budget/pages/upcomingOverdueTransactionsPage.dart';
import 'package:budget/struct/navBarIconsData.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/v2_core/widgets/liquid_glass.dart';
import 'package:budget/v2_features/settings_auto/customize_nav_bar_page.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

class BottomNavBar extends StatefulWidget {
  const BottomNavBar({
    required this.onChanged,
    required this.currentNavigationStackedIndex,
    this.onQuickAddPressed,
    Key? key,
  }) : super(key: key);
  final Function(int) onChanged;
  final VoidCallback? onQuickAddPressed;

  // current
  final int currentNavigationStackedIndex;

  @override
  State<BottomNavBar> createState() => BottomNavBarState();
}

class BottomNavBarState extends State<BottomNavBar>
    with SingleTickerProviderStateMixin {
  late AnimationController _pillController;
  late CurvedAnimation _pillAnimation;
  int _fromBarIndex = 0;
  int _toBarIndex = 0;
  bool _isPlusPressed = false;

  @override
  void initState() {
    super.initState();
    final initialBarIndex = getNavigationBarIndexFromStackedIndex(
        widget.currentNavigationStackedIndex);
    _fromBarIndex = initialBarIndex;
    _toBarIndex = initialBarIndex;
    _pillController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      value: 1.0,
    );
    _pillAnimation = CurvedAnimation(
      parent: _pillController,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didUpdateWidget(covariant BottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newBarIndex = getNavigationBarIndexFromStackedIndex(
        widget.currentNavigationStackedIndex);
    if (newBarIndex != _toBarIndex) {
      _fromBarIndex = _toBarIndex;
      _toBarIndex = newBarIndex;
      if (ProExperienceScope.shouldAnimate(context)) {
        _pillController.forward(from: 0.0);
      } else {
        _pillController.value = 1.0;
      }
    }
  }

  @override
  void dispose() {
    _pillAnimation.dispose();
    _pillController.dispose();
    super.dispose();
  }

  void onItemTapped(int indexOfNavigationBar, {bool allowReApply = false}) {
    int navigationStackedIndex =
        getNavigationStackedIndexFromBarIndex(indexOfNavigationBar);

    if (navigationStackedIndex == widget.currentNavigationStackedIndex &&
        allowReApply == false) {
      if (navigationStackedIndex == 0)
        homePageStateKey.currentState?.scrollToTop();
      if (navigationStackedIndex == 1)
        transactionsListPageStateKey.currentState?.scrollToTop();
      if (navigationStackedIndex == 2)
        budgetsListPageStateKey.currentState?.scrollToTop();
      if (navigationStackedIndex == 3)
        settingsPageStateKey.currentState?.scrollToTop();
      if (navigationStackedIndex == 5)
        subscriptionsPageStateKey.currentState?.scrollToTop();
      if (navigationStackedIndex == 7)
        walletDetailsAllSpendingPageStateKey.currentState?.scrollToTop();
      if (navigationStackedIndex == 14)
        objectivesListPageStateKey.currentState?.scrollToTop();
      if (navigationStackedIndex == 16)
        upcomingOverdueTransactionsStateKey.currentState?.scrollToTop();
      if (navigationStackedIndex == 17)
        creditDebtTransactionsKey.currentState?.scrollToTop();
    } else {
      widget.onChanged(navigationStackedIndex);
    }
    FocusScope.of(context).unfocus();
  }

  List<String> get _activeTabKeys => getActiveNavBarTabKeys();

  int get _totalSlots => _activeTabKeys.length + 1;

  int getNavigationStackedIndexFromBarIndex(int barIndex) {
    final active = _activeTabKeys;
    if (barIndex >= 0 && barIndex < active.length) {
      return navBarIconsData[active[barIndex]]?.navigationIndexedStackIndex ??
          0;
    }
    return 3;
  }

  int getNavigationBarIndexFromStackedIndex(int stackedIndex) {
    final active = _activeTabKeys;
    for (int i = 0; i < active.length; i++) {
      if (stackedIndex == navBarIconsData[active[i]]?.navigationIndexedStackIndex) {
        return i;
      }
    }
    return active.length;
  }

  NavBarIconData _getIconDataForSlot(int slotIndex) {
    final active = _activeTabKeys;
    if (slotIndex < active.length) {
      return navBarIconsData[active[slotIndex]] ?? navBarIconsData["home"]!;
    }
    return navBarIconsData["more"]!;
  }

  Rect _slotRect(
    int slotIndex, {
    required int totalSlots,
    required double totalWidth,
    required double wingHorizontalInset,
    required double notchHalfOpening,
  }) {
    final int clampedSlot = slotIndex.clamp(0, max(0, totalSlots - 1));
    // Split slots cleanly around the center '+' button:
    // 4 slots (3 custom + More): 2 left, 2 right
    // 3 slots (2 custom + More): 1 left, 2 right
    // 2 slots (1 custom + More): 1 left, 1 right
    final int leftCount = totalSlots >= 4 ? 2 : 1;
    final int rightCount = max(1, totalSlots - leftCount);

    final double centerX = totalWidth / 2;
    final double leftWingStart = wingHorizontalInset;
    final double leftWingEnd = centerX - notchHalfOpening;
    final double leftSlotWidth = (leftWingEnd - leftWingStart) / leftCount;

    final double rightWingStart = centerX + notchHalfOpening;
    final double rightWingEnd = totalWidth - wingHorizontalInset;
    final double rightSlotWidth = (rightWingEnd - rightWingStart) / rightCount;

    if (clampedSlot < leftCount) {
      final double left = leftWingStart + clampedSlot * leftSlotWidth;
      return Rect.fromLTWH(left, 0, leftSlotWidth, 62.0);
    } else {
      final int rightIdx = clampedSlot - leftCount;
      final double left = rightWingStart + rightIdx * rightSlotWidth;
      return Rect.fromLTWH(left, 0, rightSlotWidth, 62.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    EasyLocalization.of(context)?.locale;
    if (getIsFullScreen(context)) return const SizedBox.shrink();

    final int totalSlots = _totalSlots;
    final int navigationBarIndex = getNavigationBarIndexFromStackedIndex(
        widget.currentNavigationStackedIndex);
    final int safeFromIndex = _fromBarIndex.clamp(0, totalSlots - 1);
    final int safeToIndex = navigationBarIndex.clamp(0, totalSlots - 1);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final ProTokens? pro = context.maybePro;

    // Pro Theme: OKX = Lime/Carbon; Pocket Glass = monochrome pill (black on Light, white on Dark).
    final bool isPocket = pro?.isPocket == true;
    final Color primaryAccent =
        pro?.accent ?? Theme.of(context).colorScheme.primary;
    final Color selectedAccentColor = pro != null
        ? (isPocket
            ? pro.textPrimary
            : (pro.isDark ? pro.brandLime : pro.textPrimary))
        : primaryAccent;
    final Color inactiveColor = pro?.textTertiary ??
        (isDark ? Colors.white.withOpacity(0.86) : const Color(0xFF1A1A1A));

    const double barHeight = 62.0; // Figma Sfondo height = 62
    const double barCornerRadius = 20.0;
    const double selectionHeight = 54.0; // Figma Selection height = 54 (4px inset)
    const double selectionCornerRadius = 16.0; // Concentric with barCornerRadius (20 - 4)
    const double selectionVerticalInset = (barHeight - selectionHeight) / 2;
    const double fabDiameter = 50.0;
    const double fabRadius = fabDiameter / 2;
    const double notchGap = 5.0;
    const double notchRadius = fabRadius + notchGap; // 30.0
    const double shoulderRadius = 8.0;
    const double topProtrusion = fabRadius; // Center of '+' aligns with bar top
    const double totalStackHeight = barHeight + topProtrusion;
    const double wingHorizontalInset = 4.0;
    final double notchHalfOpening =
        sqrt(notchRadius * notchRadius + 2 * notchRadius * shoulderRadius) -
            shoulderRadius * 0.45;

    final double bottomSafePadding =
        max(10.0, MediaQuery.paddingOf(context).bottom + 6.0);

    return Padding(
      padding: EdgeInsets.fromLTRB(10, 0, 10, bottomSafePadding),
      child: SizedBox(
        height: totalStackHeight,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double totalWidth = constraints.maxWidth;
            final double centerX = totalWidth / 2;

            return Stack(
              clipBehavior: Clip.none,
              children: [
                // 1. Soft floating shadow following the exact curved-notch contour
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: barHeight,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _LiquidGlassShadowPainter(
                        notchRadius: notchRadius,
                        shoulderRadius: shoulderRadius,
                        cornerRadius: barCornerRadius,
                        isDark: isDark,
                      ),
                    ),
                  ),
                ),

                // 2. Clipped Liquid Glass Bar with Curved Center Notch
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: barHeight,
                  child: ClipPath(
                    clipper: _CurvedNotchBarClipper(
                      notchRadius: notchRadius,
                      shoulderRadius: shoulderRadius,
                      cornerRadius: barCornerRadius,
                    ),
                    child: pro != null
                        ? _ProNavBackdropWrapper(
                            enableBlur: isPocket && allowProBackdropBlur(),
                            child: Stack(
                              children: [
                                // Dock surface (zero text bleed-through in both OKX and Pocket)
                                Positioned.fill(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: isPocket
                                          ? (pro.isDark
                                              ? const Color(0xF0181620)
                                              : const Color(0xF2F7F3F5))
                                          : (pro.isDark
                                              ? const Color(0xFA09090B)
                                              : const Color(0xFAFFFFFF)),
                                    ),
                                  ),
                                ),
                                // Razor-thin top hairline
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  top: 0,
                                  height: 0.75,
                                  child: IgnorePointer(
                                    child: ColoredBox(
                                      color: isPocket
                                          ? pro.glassBorder
                                          : pro.borderSubtle,
                                    ),
                                  ),
                                ),

                                // Active indicator: OKX lime bar | Pocket crisp circular/pill chip
                                AnimatedBuilder(
                                  animation: _pillAnimation,
                                  builder: (context, _) {
                                    final Rect fromRect = _slotRect(
                                      safeFromIndex,
                                      totalSlots: totalSlots,
                                      totalWidth: totalWidth,
                                      wingHorizontalInset: wingHorizontalInset,
                                      notchHalfOpening: notchHalfOpening,
                                    );
                                    final Rect toRect = _slotRect(
                                      safeToIndex,
                                      totalSlots: totalSlots,
                                      totalWidth: totalWidth,
                                      wingHorizontalInset: wingHorizontalInset,
                                      notchHalfOpening: notchHalfOpening,
                                    );
                                    final double t = _pillAnimation.value;
                                    final double rawLeft =
                                        lerpDouble(fromRect.left, toRect.left, t)!;
                                    final double rawWidth =
                                        lerpDouble(fromRect.width, toRect.width, t)!;
                                    if (isPocket) {
                                      final double pillW =
                                          (rawWidth - 4.0).clamp(52.0, 108.0);
                                      final double pillLeft =
                                          rawLeft + (rawWidth - pillW) / 2;
                                      return Positioned(
                                        left: pillLeft,
                                        top: 5.0,
                                        width: pillW,
                                        height: barHeight - 10.0,
                                        child: IgnorePointer(
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(18.0),
                                              color: pro.isDark
                                                  ? const Color(0x28FFFFFF)
                                                  : const Color(0xFFFFFFFF),
                                              border: Border.all(
                                                color: pro.glassBorder,
                                                width: 1.0,
                                              ),
                                              boxShadow: <BoxShadow>[pro.shadowAmbient],
                                            ),
                                          ),
                                        ),
                                      );
                                    }
                                    final double barW = min(22.0, rawWidth * 0.42);
                                    final double barLeft = rawLeft + (rawWidth - barW) / 2;

                                    return Positioned(
                                      left: barLeft,
                                      bottom: 5.5,
                                      width: barW,
                                      height: 2.5,
                                      child: IgnorePointer(
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(999),
                                            color: pro.brandLimeText,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),

                                // Dynamic Tab Items (exact same layout & rects)
                                ...List.generate(totalSlots, (slotIndex) {
                                  final Rect rect = _slotRect(
                                    slotIndex,
                                    totalSlots: totalSlots,
                                    totalWidth: totalWidth,
                                    wingHorizontalInset: wingHorizontalInset,
                                    notchHalfOpening: notchHalfOpening,
                                  );
                                  final bool isSelected =
                                      slotIndex == navigationBarIndex;
                                  final NavBarIconData iconData =
                                      _getIconDataForSlot(slotIndex);
                                  final String labelText =
                                      (iconData.labelShort ?? iconData.label).tr();
                                  final Color itemColor =
                                      isSelected ? selectedAccentColor : inactiveColor;

                                  final String navKey = slotIndex < _activeTabKeys.length
                                      ? _activeTabKeys[slotIndex]
                                      : 'more';
                                  final IconData resolvedNavIcon =
                                      CategoryIconResolver.navIconForKey(
                                            navKey,
                                            style: isPocket
                                                ? ProStyle.pocketGlass
                                                : ProStyle.okx,
                                          ) ??
                                          lucideNavIconForKey(navKey) ??
                                          iconData.iconData;
                                  final Widget baseItemWidget = Padding(
                                    padding:
                                        const EdgeInsets.symmetric(horizontal: 7.0),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Transform.scale(
                                          scale: iconData.iconScale,
                                          child: Icon(
                                            resolvedNavIcon,
                                            size: 20,
                                            color: itemColor,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            labelText,
                                            maxLines: 1,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                              height: 1.2,
                                              letterSpacing: -0.1,
                                              color: itemColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );

                                  Widget itemWidget = baseItemWidget;
                                  if (slotIndex < totalSlots - 1) {
                                    itemWidget = CustomizableNavigationBarIcon(
                                      shortcutAppSettingKey:
                                          "customNavBarShortcut$slotIndex",
                                      afterSet: () {
                                        onItemTapped(slotIndex, allowReApply: true);
                                      },
                                      navigationBarIconBuilder: (_) => baseItemWidget,
                                    );
                                  }

                                  return Positioned(
                                    left: rect.left,
                                    top: 0,
                                    width: rect.width,
                                    height: barHeight,
                                    child: DemoTourTarget(
                                      id: DemoTourTargetIds.navMoreTab,
                                      enabled: navKey == 'more',
                                      borderRadius: 16,
                                      child: Semantics(
                                        button: true,
                                        selected: isSelected,
                                        label: labelText,
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () {
                                            HapticService.instance.play(Haptic.select);
                                            onItemTapped(slotIndex);
                                          },
                                          child: Center(
                                            child: _NavTabBounce(
                                              selected: isSelected,
                                              child: itemWidget,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                }),

                                // Subtle contour rim in Pro
                                Positioned.fill(
                                  child: IgnorePointer(
                                    child: CustomPaint(
                                      painter: _LiquidGlassRimPainter(
                                        notchRadius: notchRadius,
                                        shoulderRadius: shoulderRadius,
                                        cornerRadius: barCornerRadius,
                                        isDark: isDark,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : LiquidGlassOpticalBackdrop(
                      blurSigma: 3.2,
                      lensMagnification: 1.05,
                      enableLensMagnification: true,
                      child: Stack(
                        children: [
                          // Crystal-clear transparent Liquid Glass body (lets scrolling content shine through)
                          Positioned.fill(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: isDark
                                      ? const [
                                          Color(0x1EFFFFFF),
                                          Color(0x0AFFFFFF),
                                          Color(0x16FFFFFF),
                                        ]
                                      : const [
                                          Color(0x28FFFFFF),
                                          Color(0x0EEBF5FF),
                                          Color(0x1EFFFFFF),
                                        ],
                                ),
                              ),
                            ),
                          ),
                          // Razor-thin top optical catchlight (no frosted milky haze)
                          Positioned(
                            left: 0,
                            right: 0,
                            top: 0,
                            height: 6.0,
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.white
                                          .withOpacity(isDark ? 0.28 : 0.58),
                                      Colors.white.withOpacity(0.0),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),

                          // Crystal-clear Liquid Glass Selection Lens (height 54, capsule)
                          AnimatedBuilder(
                            animation: _pillAnimation,
                            builder: (context, _) {
                              final Rect fromRect = _slotRect(
                                safeFromIndex,
                                totalSlots: totalSlots,
                                totalWidth: totalWidth,
                                wingHorizontalInset: wingHorizontalInset,
                                notchHalfOpening: notchHalfOpening,
                              );
                              final Rect toRect = _slotRect(
                                safeToIndex,
                                totalSlots: totalSlots,
                                totalWidth: totalWidth,
                                wingHorizontalInset: wingHorizontalInset,
                                notchHalfOpening: notchHalfOpening,
                              );
                              final double t = _pillAnimation.value;
                              // Slightly wider highlight so labels like "Transactions" fit comfortably
                              // without touching neighboring tab titles.
                              const double extraExpand = 2.0;
                              final double rawLeft =
                                  lerpDouble(fromRect.left, toRect.left, t)! -
                                      extraExpand;
                              final double rawWidth =
                                  lerpDouble(fromRect.width, toRect.width, t)! +
                                      (extraExpand * 2);
                              final double pillLeft = rawLeft.clamp(
                                4.0,
                                max(4.0, totalWidth - rawWidth - 4.0),
                              );
                              final double pillWidth = min(
                                rawWidth,
                                max(36.0, totalWidth - 8.0),
                              );

                              return Positioned(
                                left: pillLeft,
                                top: selectionVerticalInset,
                                width: max(36.0, pillWidth),
                                height: selectionHeight,
                                child: IgnorePointer(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(
                                          selectionCornerRadius),
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: isDark
                                            ? [
                                                const Color(0x28FFFFFF),
                                                primaryAccent.withOpacity(0.18),
                                                const Color(0x1CFFFFFF),
                                              ]
                                            : [
                                                const Color(0x4AFFFFFF),
                                                primaryAccent.withOpacity(0.16),
                                                const Color(0x36FFFFFF),
                                              ],
                                      ),
                                      border: Border.all(
                                        color: isDark
                                            ? Colors.white.withOpacity(0.42)
                                            : Colors.white.withOpacity(0.92),
                                        width: 1.0,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(
                                              isDark ? 0.22 : 0.07),
                                          blurRadius: 10,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),

                          // Dynamic Tab Items (1..3 customizable + fixed More)
                          ...List.generate(totalSlots, (slotIndex) {
                            final Rect rect = _slotRect(
                              slotIndex,
                              totalSlots: totalSlots,
                              totalWidth: totalWidth,
                              wingHorizontalInset: wingHorizontalInset,
                              notchHalfOpening: notchHalfOpening,
                            );
                            final bool isSelected =
                                slotIndex == navigationBarIndex;
                            final NavBarIconData iconData =
                                _getIconDataForSlot(slotIndex);
                            final String labelText =
                                (iconData.labelShort ?? iconData.label).tr();
                            final Color itemColor =
                                isSelected ? selectedAccentColor : inactiveColor;

                            final Widget baseItemWidget = Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 5.0),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Transform.scale(
                                    scale: iconData.iconScale,
                                    child: Icon(
                                      iconData.iconData,
                                      size: 20,
                                      color: itemColor,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      labelText,
                                      maxLines: 1,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        height: 1.2,
                                        letterSpacing: -0.1,
                                        color: itemColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );

                            Widget itemWidget = baseItemWidget;
                            if (slotIndex < totalSlots - 1) {
                              itemWidget = CustomizableNavigationBarIcon(
                                shortcutAppSettingKey:
                                    "customNavBarShortcut$slotIndex",
                                afterSet: () {
                                  onItemTapped(slotIndex, allowReApply: true);
                                },
                                navigationBarIconBuilder: (_) => baseItemWidget,
                              );
                            }

                            return Positioned(
                              left: rect.left,
                              top: 0,
                              width: rect.width,
                              height: barHeight,
                              child: DemoTourTarget(
                                id: DemoTourTargetIds.navMoreTab,
                                enabled: slotIndex == _activeTabKeys.length,
                                borderRadius: 16,
                                child: Semantics(
                                  button: true,
                                  selected: isSelected,
                                  label: labelText,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () {
                                      HapticService.instance.play(Haptic.select);
                                      onItemTapped(slotIndex);
                                    },
                                    child: Center(
                                      child: _NavTabBounce(
                                        selected: isSelected,
                                        child: itemWidget,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),

                          // Specular Liquid Glass Rim tracing the exact curved-notch contour
                          Positioned.fill(
                            child: IgnorePointer(
                              child: CustomPaint(
                                painter: _LiquidGlassRimPainter(
                                  notchRadius: notchRadius,
                                  shoulderRadius: shoulderRadius,
                                  cornerRadius: barCornerRadius,
                                  isDark: isDark,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // 3. Center '+' Button nestled inside the curved U-notch (Notion Blue #0075de Primary CTA)
                Positioned(
                  left: centerX - fabRadius,
                  top: 0,
                  width: fabDiameter,
                  height: fabDiameter,
                  child: DemoTourTarget(
                    id: DemoTourTargetIds.quickAddPlus,
                    borderRadius: fabRadius,
                    child: Semantics(
                      button: true,
                      label: "add-transaction".tr(),
                      child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (_) => setState(() => _isPlusPressed = true),
                      onTapCancel: () => setState(() => _isPlusPressed = false),
                      onTapUp: (_) => setState(() => _isPlusPressed = false),
                      onTap: () {
                        HapticService.instance.play(Haptic.press);
                        widget.onQuickAddPressed?.call();
                      },
                      child: SpringPressFeedback(
                        pressedScale: 0.92,
                        child: pro != null
                            ? Container(
                                width: fabDiameter,
                                height: fabDiameter,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isPocket
                                      ? pro.pillSelectedBg
                                      : pro.brandLime,
                                  border: pro.isDark && !isPocket
                                      ? null
                                      : Border.all(
                                          color: isPocket
                                              ? pro.glassBorder
                                              : const Color(0xFF0D0E12)
                                                  .withOpacity(0.10),
                                          width: 1.0,
                                        ),
                                  boxShadow: [
                                    pro.shadowAmbient,
                                    if (!_isPlusPressed) pro.shadowKey,
                                    if (pro.isDark && !isPocket)
                                      BoxShadow(
                                        color: pro.brandLime.withOpacity(0.32),
                                        blurRadius: 18,
                                        spreadRadius: -3,
                                      ),
                                  ],
                                ),
                                child: Center(
                                  child: Icon(
                                    Icons.add_rounded,
                                    size: 28,
                                    color: isPocket
                                        ? pro.pillSelectedFg
                                        : const Color(0xFF0A0B0D),
                                  ),
                                ),
                              )
                            : LiquidGlassCircle(
                                diameter: fabDiameter,
                                tintColor: primaryAccent,
                                isPressed: _isPlusPressed,
                                isDarkOverride: isDark,
                                child: Icon(
                                  Icons.add_rounded,
                                  size: 28,
                                  color: isDark ? Colors.white : primaryAccent,
                                  shadows: [
                                    Shadow(
                                      color: isDark
                                          ? Colors.black.withOpacity(0.45)
                                          : Colors.white.withOpacity(0.85),
                                      blurRadius: 5,
                                    ),
                                  ],
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

Path _buildCurvedNotchBarPath(
  Size size, {
  required double notchRadius,
  required double shoulderRadius,
  double cornerRadius = 20.0,
}) {
  final double w = size.width;
  final double h = size.height;
  final double r = min(cornerRadius, h / 2);
  final double cx = w / 2;
  final double R = notchRadius;
  final double s = shoulderRadius;

  // Tangent circle math: fillet (radius s) smoothly bridges y=0 to notch (center (cx,0), radius R)
  final double dx = sqrt(R * R + 2 * R * s);
  final double theta = atan2(s, dx);

  final Path path = Path();
  path.moveTo(r, 0);
  path.lineTo(cx - dx, 0);

  // Left shoulder fillet curving down into the notch
  path.arcTo(
    Rect.fromCircle(center: Offset(cx - dx, s), radius: s),
    -pi / 2,
    pi / 2 - theta,
    false,
  );

  // Center circular U-notch cradling the '+' button
  path.arcTo(
    Rect.fromCircle(center: Offset(cx, 0), radius: R),
    pi - theta,
    -(pi - 2 * theta),
    false,
  );

  // Right shoulder fillet curving back up to the flat top edge
  path.arcTo(
    Rect.fromCircle(center: Offset(cx + dx, s), radius: s),
    pi + theta,
    pi / 2 - theta,
    false,
  );

  path.lineTo(w - r, 0);

  // Top-right rounded corner
  path.arcTo(
    Rect.fromCircle(center: Offset(w - r, r), radius: r),
    -pi / 2,
    pi / 2,
    false,
  );

  path.lineTo(w, h - r);

  // Bottom-right rounded corner
  path.arcTo(
    Rect.fromCircle(center: Offset(w - r, h - r), radius: r),
    0,
    pi / 2,
    false,
  );

  path.lineTo(r, h);

  // Bottom-left rounded corner
  path.arcTo(
    Rect.fromCircle(center: Offset(r, h - r), radius: r),
    pi / 2,
    pi / 2,
    false,
  );

  path.lineTo(0, r);

  // Top-left rounded corner
  path.arcTo(
    Rect.fromCircle(center: Offset(r, r), radius: r),
    pi,
    pi / 2,
    false,
  );

  path.close();
  return path;
}

class _CurvedNotchBarClipper extends CustomClipper<Path> {
  const _CurvedNotchBarClipper({
    required this.notchRadius,
    required this.shoulderRadius,
    required this.cornerRadius,
  });

  final double notchRadius;
  final double shoulderRadius;
  final double cornerRadius;

  @override
  Path getClip(Size size) => _buildCurvedNotchBarPath(
        size,
        notchRadius: notchRadius,
        shoulderRadius: shoulderRadius,
        cornerRadius: cornerRadius,
      );

  @override
  bool shouldReclip(covariant _CurvedNotchBarClipper oldClipper) =>
      oldClipper.notchRadius != notchRadius ||
      oldClipper.shoulderRadius != shoulderRadius ||
      oldClipper.cornerRadius != cornerRadius;
}

class _LiquidGlassShadowPainter extends CustomPainter {
  const _LiquidGlassShadowPainter({
    required this.notchRadius,
    required this.shoulderRadius,
    required this.cornerRadius,
    required this.isDark,
  });

  final double notchRadius;
  final double shoulderRadius;
  final double cornerRadius;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = _buildCurvedNotchBarPath(
      size,
      notchRadius: notchRadius,
      shoulderRadius: shoulderRadius,
      cornerRadius: cornerRadius,
    );
    final Paint shadowPaint = Paint()
      ..color = Colors.black.withOpacity(isDark ? 0.42 : 0.11)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, isDark ? 16 : 14);
    canvas.save();
    canvas.translate(0, isDark ? 8 : 6);
    canvas.drawPath(path, shadowPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LiquidGlassShadowPainter oldDelegate) =>
      oldDelegate.notchRadius != notchRadius ||
      oldDelegate.shoulderRadius != shoulderRadius ||
      oldDelegate.cornerRadius != cornerRadius ||
      oldDelegate.isDark != isDark;
}

class _LiquidGlassRimPainter extends CustomPainter {
  const _LiquidGlassRimPainter({
    required this.notchRadius,
    required this.shoulderRadius,
    required this.cornerRadius,
    required this.isDark,
  });

  final double notchRadius;
  final double shoulderRadius;
  final double cornerRadius;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = _buildCurvedNotchBarPath(
      size,
      notchRadius: notchRadius,
      shoulderRadius: shoulderRadius,
      cornerRadius: cornerRadius,
    );

    // Crisp optical edge hairline so crystal glass silhouette stays sharp
    final Paint hairlinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = isDark
          ? Colors.white.withOpacity(0.14)
          : Colors.black.withOpacity(0.10);
    canvas.drawPath(path, hairlinePaint);

    // Prismatic Fresnel Liquid Glass rim highlight
    final Paint rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.45
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? [
                Colors.white.withOpacity(0.68),
                const Color(0x5575C8FF),
                Colors.white.withOpacity(0.14),
                const Color(0x44B794F4),
                Colors.white.withOpacity(0.50),
              ]
            : [
                Colors.white.withOpacity(0.98),
                const Color(0x6675C8FF),
                Colors.white.withOpacity(0.32),
                const Color(0x40A78BFA),
                Colors.white.withOpacity(0.90),
              ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _LiquidGlassRimPainter oldDelegate) =>
      oldDelegate.notchRadius != notchRadius ||
      oldDelegate.shoulderRadius != shoulderRadius ||
      oldDelegate.cornerRadius != cornerRadius ||
      oldDelegate.isDark != isDark;
}

class NavBarSpaceButton extends StatelessWidget {
  const NavBarSpaceButton(
      {required this.onPress,
      required this.flex,
      required this.child,
      super.key});
  final VoidCallback onPress;
  final int flex;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () {
          Feedback.forTap(context);
          onPress();
        },
        child: child,
      ),
    );
  }
}

class CustomizableNavigationBarIcon extends StatelessWidget {
  const CustomizableNavigationBarIcon({
    required this.navigationBarIconBuilder,
    required this.shortcutAppSettingKey,
    required this.afterSet,
    super.key,
  });
  final Widget Function(NavBarIconData) navigationBarIconBuilder;
  final String shortcutAppSettingKey;
  final VoidCallback afterSet;
  @override
  Widget build(BuildContext context) {
    EasyLocalization.of(context)?.locale;
    NavBarIconData navBarIconData;
    if (navBarIconsData.containsKey(appStateSettings[shortcutAppSettingKey])) {
      navBarIconData =
          navBarIconsData[appStateSettings[shortcutAppSettingKey]]!;
    } else {
      navBarIconData = navBarIconsData["home"]!;
    }

    return GestureDetector(
      onLongPress: () async {
        HapticService.instance.play(Haptic.press);
        dynamic result = await openBottomSheet(
          context,
          PopupFramework(
            title: "select-shortcut".tr(),
            child: SelectNavBarShortcutPopup(
              shortcutAppSettingKey: shortcutAppSettingKey,
            ),
          ),
        );
        if (result == true) {
          // Refresh this because we want to open up the budgets detail page
          // When the budgets icon is tapped on the more page
          // If budgets were removed
          settingsPageStateKey.currentState?.refreshState();
          // User did choose one
          afterSet();
        }
      },
      child: navigationBarIconBuilder(navBarIconData),
    );
  }
}

class SelectNavBarShortcutPopup extends StatelessWidget {
  const SelectNavBarShortcutPopup(
      {required this.shortcutAppSettingKey, super.key});
  final String shortcutAppSettingKey;
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        NavBarShortcutSelection(
          shortcutAppSettingKey: shortcutAppSettingKey,
          navBarIconDataKey: "home",
          onSettings: () {
            pushRoute(context, EditHomePage());
          },
        ),
        NavBarShortcutSelection(
          shortcutAppSettingKey: shortcutAppSettingKey,
          navBarIconDataKey: "transactions",
          onSettings: () {
            openBottomSheet(
              context,
              PopupFramework(
                hasPadding: false,
                child: TransactionsSettings(),
              ),
            );
          },
        ),
        NavBarShortcutSelection(
          shortcutAppSettingKey: shortcutAppSettingKey,
          navBarIconDataKey: "budgets",
          onSettings: () {
            openBottomSheet(
              context,
              PopupFramework(
                hasPadding: false,
                child: BudgetSettings(),
              ),
            );
          },
        ),
        NavBarShortcutSelection(
          shortcutAppSettingKey: shortcutAppSettingKey,
          navBarIconDataKey: "goals",
          onSettings: () {
            openBottomSheet(
              context,
              PopupFramework(
                hasPadding: false,
                child: ObjectiveSettings(),
              ),
            );
          },
        ),
        NavBarShortcutSelection(
          shortcutAppSettingKey: shortcutAppSettingKey,
          navBarIconDataKey: "allSpending",
        ),
        NavBarShortcutSelection(
          shortcutAppSettingKey: shortcutAppSettingKey,
          navBarIconDataKey: "subscriptions",
          onSettings: () {
            openBottomSheet(
              context,
              PopupFramework(
                hasPadding: false,
                child: SubscriptionSettings(),
              ),
            );
          },
        ),
        NavBarShortcutSelection(
          shortcutAppSettingKey: shortcutAppSettingKey,
          navBarIconDataKey: "scheduled",
          onSettings: () {
            openBottomSheet(
              context,
              PopupFramework(
                hasPadding: false,
                child: UpcomingOverdueSettings(),
              ),
            );
          },
        ),
        NavBarShortcutSelection(
          shortcutAppSettingKey: shortcutAppSettingKey,
          navBarIconDataKey: "loans",
        ),
      ],
    );
  }
}

class NavBarShortcutSelection extends StatelessWidget {
  const NavBarShortcutSelection({
    required this.shortcutAppSettingKey,
    required this.navBarIconDataKey,
    this.onSettings,
    super.key,
  });

  final String shortcutAppSettingKey;
  final String navBarIconDataKey;
  final VoidCallback? onSettings;

  @override
  Widget build(BuildContext context) {
    NavBarIconData iconData = navBarIconsData[navBarIconDataKey]!;
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        bottom: 5,
        top: 5,
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButtonStacked(
              filled:
                  appStateSettings[shortcutAppSettingKey] == navBarIconDataKey,
              alignStart: true,
              alignBeside: true,
              padding: onSettings == null
                  ? EdgeInsetsDirectional.symmetric(
                      horizontal: 20, vertical: 15)
                  : EdgeInsetsDirectional.only(
                      start: 20,
                      end: 5,
                      top: 3,
                      bottom: 3,
                    ),
              text: iconData.label.tr().capitalizeFirst,
              iconData: iconData.iconData,
              iconScale: iconData.iconScale,
              onTap: () async {
                await updateSettings(shortcutAppSettingKey, navBarIconDataKey,
                    updateGlobalState: false);
                popRoute(context, true);
              },
              infoButton: onSettings == null
                  ? null
                  : IconButton(
                      padding: EdgeInsetsDirectional.all(15),
                      onPressed: onSettings,
                      icon: Icon(
                        appStateSettings["outlinedIcons"]
                            ? Icons.settings_outlined
                            : Icons.settings_rounded,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavTabBounce extends StatefulWidget {
  const _NavTabBounce({
    required this.selected,
    required this.child,
  });

  final bool selected;
  final Widget child;

  @override
  State<_NavTabBounce> createState() => _NavTabBounceState();
}

class _NavTabBounceState extends State<_NavTabBounce>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Motion.base,
    );
    _scale = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1.0, end: 1.1)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 45,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1.1, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 55,
      ),
    ]).animate(_controller);
  }

  @override
  void didUpdateWidget(covariant _NavTabBounce oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.selected &&
        widget.selected &&
        ProExperienceScope.shouldAnimate(context)) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scale,
      child: widget.child,
    );
  }
}

class _ProNavBackdropWrapper extends StatelessWidget {
  const _ProNavBackdropWrapper({
    required this.enableBlur,
    required this.child,
  });

  final bool enableBlur;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enableBlur) {
      return RepaintBoundary(child: child);
    }
    return RepaintBoundary(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: child,
      ),
    );
  }
}
