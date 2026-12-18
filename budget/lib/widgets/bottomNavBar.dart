import 'dart:math';
import 'dart:ui';
import 'package:budget/functions.dart';
import 'package:budget/pages/editBudgetPage.dart';
import 'package:budget/pages/editHomePage.dart';
import 'package:budget/pages/editObjectivesPage.dart';
import 'package:budget/pages/subscriptionsPage.dart';
import 'package:budget/pages/transactionsListPage.dart';
import 'package:budget/pages/upcomingOverdueTransactionsPage.dart';
import 'package:budget/struct/navBarIconsData.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/widgets/framework/popupFramework.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/openBottomSheet.dart';
import 'package:budget/widgets/outlinedButtonStacked.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  late Animation<double> _pillAnimation;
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
      _pillController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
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

  int getNavigationStackedIndexFromBarIndex(int barIndex) {
    if (barIndex == 0) {
      return navBarIconsData[appStateSettings["customNavBarShortcut0"]]
              ?.navigationIndexedStackIndex ??
          0;
    } else if (barIndex == 1) {
      return navBarIconsData[appStateSettings["customNavBarShortcut1"]]
              ?.navigationIndexedStackIndex ??
          1;
    } else if (barIndex == 2) {
      return navBarIconsData[appStateSettings["customNavBarShortcut2"]]
              ?.navigationIndexedStackIndex ??
          17;
    } else if (barIndex == 3) {
      return navBarIconsData[appStateSettings["customNavBarShortcut3"]]
              ?.navigationIndexedStackIndex ??
          7;
    } else {
      return 3;
    }
  }

  int getNavigationBarIndexFromStackedIndex(int stackedIndex) {
    if (stackedIndex ==
        (navBarIconsData[appStateSettings["customNavBarShortcut0"]]
                ?.navigationIndexedStackIndex ??
            0))
      return 0;
    else if (stackedIndex ==
        (navBarIconsData[appStateSettings["customNavBarShortcut1"]]
                ?.navigationIndexedStackIndex ??
            1))
      return 1;
    else if (stackedIndex ==
        (navBarIconsData[appStateSettings["customNavBarShortcut2"]]
                ?.navigationIndexedStackIndex ??
            17))
      return 2;
    else if (stackedIndex ==
        (navBarIconsData[appStateSettings["customNavBarShortcut3"]]
                ?.navigationIndexedStackIndex ??
            7))
      return 3;
    else
      return 4;
  }

  NavBarIconData _getIconDataForSlot(int slotIndex) {
    if (slotIndex == 4) {
      return navBarIconsData["more"]!;
    }
    final key = appStateSettings["customNavBarShortcut$slotIndex"];
    final String fallbackKey = switch (slotIndex) {
      0 => "home",
      1 => "transactions",
      2 => "loans",
      3 => "allSpending",
      _ => "home",
    };
    return navBarIconsData[key] ?? navBarIconsData[fallbackKey]!;
  }

  Rect _slotRect(
    int slotIndex, {
    required double totalWidth,
    required double wingHorizontalInset,
    required double notchHalfOpening,
  }) {
    final double centerX = totalWidth / 2;
    final double leftWingStart = wingHorizontalInset;
    final double leftWingEnd = centerX - notchHalfOpening;
    final double leftSlotWidth = (leftWingEnd - leftWingStart) / 2;

    final double rightWingStart = centerX + notchHalfOpening;
    final double rightWingEnd = totalWidth - wingHorizontalInset;
    final double rightSlotWidth = (rightWingEnd - rightWingStart) / 3;

    if (slotIndex < 2) {
      final double left = leftWingStart + slotIndex * leftSlotWidth;
      return Rect.fromLTWH(left, 0, leftSlotWidth, 62.0);
    } else {
      final int rightIdx = slotIndex - 2;
      final double left = rightWingStart + rightIdx * rightSlotWidth;
      return Rect.fromLTWH(left, 0, rightSlotWidth, 62.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    EasyLocalization.of(context)?.locale;
    if (getIsFullScreen(context)) return const SizedBox.shrink();

    final int navigationBarIndex = getNavigationBarIndexFromStackedIndex(
        widget.currentNavigationStackedIndex);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    // Figma Liquid Glass tokens (Lezione 20 - Menu bar tab bar)
    const Color figmaAccentBlue = Color(0xFF0088FF);
    final Color inactiveColor =
        isDark ? Colors.white.withOpacity(0.88) : const Color(0xFF1A1A1A);

    const double barHeight = 62.0; // Figma Sfondo height = 62
    const double selectionHeight = 54.0; // Figma Selection height = 54 (4px inset)
    const double selectionVerticalInset = (barHeight - selectionHeight) / 2;
    const double fabDiameter = 50.0;
    const double fabRadius = fabDiameter / 2;
    const double notchGap = 5.5;
    const double notchRadius = fabRadius + notchGap; // 30.5
    const double shoulderRadius = 9.0;
    const double topProtrusion = fabRadius; // Center of '+' aligns with bar top
    const double totalStackHeight = barHeight + topProtrusion;
    const double wingHorizontalInset = 6.0;
    final double notchHalfOpening =
        sqrt(notchRadius * notchRadius + 2 * notchRadius * shoulderRadius) -
            shoulderRadius * 0.35;

    final double bottomSafePadding =
        max(10.0, MediaQuery.paddingOf(context).bottom + 6.0);

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottomSafePadding),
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
                  child: CustomPaint(
                    painter: _LiquidGlassShadowPainter(
                      notchRadius: notchRadius,
                      shoulderRadius: shoulderRadius,
                      isDark: isDark,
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
                    ),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                      child: Stack(
                        children: [
                          // Translucent Liquid Glass body (Figma Sfondo #ffffff26 in dark, frosted glass in light)
                          Positioned.fill(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: isDark
                                      ? const [
                                          Color(0x36FFFFFF),
                                          Color(0x26FFFFFF),
                                          Color(0x2EFFFFFF),
                                        ]
                                      : const [
                                          Color(0xB8FFFFFF),
                                          Color(0x8CFFFFFF),
                                          Color(0xA6FFFFFF),
                                        ],
                                ),
                              ),
                            ),
                          ),

                          // Figma Selection Pill (#ffffffb3, height 54, full capsule)
                          AnimatedBuilder(
                            animation: _pillAnimation,
                            builder: (context, _) {
                              final Rect fromRect = _slotRect(
                                _fromBarIndex,
                                totalWidth: totalWidth,
                                wingHorizontalInset: wingHorizontalInset,
                                notchHalfOpening: notchHalfOpening,
                              );
                              final Rect toRect = _slotRect(
                                _toBarIndex,
                                totalWidth: totalWidth,
                                wingHorizontalInset: wingHorizontalInset,
                                notchHalfOpening: notchHalfOpening,
                              );
                              final double t = _pillAnimation.value;
                              final double pillLeft =
                                  lerpDouble(fromRect.left, toRect.left, t)! +
                                      1.5;
                              final double pillWidth =
                                  lerpDouble(fromRect.width, toRect.width, t)! -
                                      3.0;

                              return Positioned(
                                left: pillLeft,
                                top: selectionVerticalInset,
                                width: max(36.0, pillWidth),
                                height: selectionHeight,
                                child: IgnorePointer(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(100),
                                      color: isDark
                                          ? const Color(0xB3FFFFFF)
                                          : const Color(0xD9FFFFFF),
                                      border: Border.all(
                                        color: Colors.white
                                            .withOpacity(isDark ? 0.65 : 0.95),
                                        width: 0.9,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(
                                              isDark ? 0.16 : 0.06),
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

                          // 5 Tab Items: [Trang chủ, Giao dịch] | (+) | [Khoản vay, Tổng quan chi tiêu, Thêm]
                          ...List.generate(5, (slotIndex) {
                            final Rect rect = _slotRect(
                              slotIndex,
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
                                isSelected ? figmaAccentBlue : inactiveColor;

                            final Widget baseItemWidget = Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 2.0),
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
                            if (slotIndex < 4) {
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
                              child: Semantics(
                                button: true,
                                selected: isSelected,
                                label: labelText,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    Feedback.forTap(context);
                                    onItemTapped(slotIndex);
                                  },
                                  child: Center(child: itemWidget),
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

                // 3. Center Liquid Glass '+' Button nestled inside the curved U-notch
                Positioned(
                  left: centerX - fabRadius,
                  top: 0,
                  width: fabDiameter,
                  height: fabDiameter,
                  child: Semantics(
                    button: true,
                    label: "add-transaction".tr(),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (_) => setState(() => _isPlusPressed = true),
                      onTapCancel: () => setState(() => _isPlusPressed = false),
                      onTapUp: (_) => setState(() => _isPlusPressed = false),
                      onTap: () {
                        HapticFeedback.lightImpact();
                        widget.onQuickAddPressed?.call();
                      },
                      child: AnimatedScale(
                        scale: _isPlusPressed ? 0.92 : 1.0,
                        duration: const Duration(milliseconds: 120),
                        curve: Curves.easeOutCubic,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: figmaAccentBlue
                                    .withOpacity(isDark ? 0.42 : 0.30),
                                blurRadius: 18,
                                spreadRadius: 0.5,
                                offset: const Offset(0, 6),
                              ),
                              BoxShadow(
                                color: Colors.black
                                    .withOpacity(isDark ? 0.36 : 0.10),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: ClipOval(
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: isDark
                                        ? const [
                                            Color(0xE03FA6FF),
                                            Color(0xCC0088FF),
                                            Color(0xD90066CC),
                                          ]
                                        : const [
                                            Color(0xEB38A3FF),
                                            Color(0xDE0088FF),
                                            Color(0xEB006CE0),
                                          ],
                                  ),
                                  border: Border.all(
                                    color: Colors.white
                                        .withOpacity(isDark ? 0.65 : 0.85),
                                    width: 1.35,
                                  ),
                                ),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    // Subtle top-left liquid glass specular sheen
                                    Positioned(
                                      top: 3,
                                      left: 6,
                                      right: 6,
                                      height: fabDiameter * 0.42,
                                      child: IgnorePointer(
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(100),
                                            gradient: LinearGradient(
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                              colors: [
                                                Colors.white.withOpacity(0.42),
                                                Colors.white.withOpacity(0.0),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const Icon(
                                      Icons.add_rounded,
                                      size: 28,
                                      color: Colors.white,
                                    ),
                                  ],
                                ),
                              ),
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
}) {
  final double w = size.width;
  final double h = size.height;
  final double r = h / 2;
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

  // Right capsule semicircle
  path.arcTo(
    Rect.fromCircle(center: Offset(w - r, r), radius: r),
    -pi / 2,
    pi,
    false,
  );

  path.lineTo(r, h);

  // Left capsule semicircle
  path.arcTo(
    Rect.fromCircle(center: Offset(r, r), radius: r),
    pi / 2,
    pi,
    false,
  );

  path.close();
  return path;
}

class _CurvedNotchBarClipper extends CustomClipper<Path> {
  const _CurvedNotchBarClipper({
    required this.notchRadius,
    required this.shoulderRadius,
  });

  final double notchRadius;
  final double shoulderRadius;

  @override
  Path getClip(Size size) => _buildCurvedNotchBarPath(
        size,
        notchRadius: notchRadius,
        shoulderRadius: shoulderRadius,
      );

  @override
  bool shouldReclip(covariant _CurvedNotchBarClipper oldClipper) =>
      oldClipper.notchRadius != notchRadius ||
      oldClipper.shoulderRadius != shoulderRadius;
}

class _LiquidGlassShadowPainter extends CustomPainter {
  const _LiquidGlassShadowPainter({
    required this.notchRadius,
    required this.shoulderRadius,
    required this.isDark,
  });

  final double notchRadius;
  final double shoulderRadius;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = _buildCurvedNotchBarPath(
      size,
      notchRadius: notchRadius,
      shoulderRadius: shoulderRadius,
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
      oldDelegate.isDark != isDark;
}

class _LiquidGlassRimPainter extends CustomPainter {
  const _LiquidGlassRimPainter({
    required this.notchRadius,
    required this.shoulderRadius,
    required this.isDark,
  });

  final double notchRadius;
  final double shoulderRadius;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = _buildCurvedNotchBarPath(
      size,
      notchRadius: notchRadius,
      shoulderRadius: shoulderRadius,
    );

    // Subtle dark hairline in light mode so glass silhouette stays crisp on pure white
    if (!isDark) {
      final Paint hairlinePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.black.withOpacity(0.06);
      canvas.drawPath(path, hairlinePaint);
    }

    // Diagonal specular Liquid Glass rim highlight
    final Paint rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? [
                Colors.white.withOpacity(0.55),
                Colors.white.withOpacity(0.14),
                Colors.white.withOpacity(0.42),
              ]
            : [
                Colors.white.withOpacity(0.95),
                Colors.white.withOpacity(0.45),
                Colors.white.withOpacity(0.85),
              ],
      ).createShader(Offset.zero & size);
    canvas.drawPath(path, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _LiquidGlassRimPainter oldDelegate) =>
      oldDelegate.notchRadius != notchRadius ||
      oldDelegate.shoulderRadius != shoulderRadius ||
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
        HapticFeedback.heavyImpact();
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
