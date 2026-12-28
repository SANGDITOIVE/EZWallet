import 'dart:math' as math;
import 'dart:ui';

import 'package:budget/colors.dart';
import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/motion/motion_tokens.dart';
import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/core/theme/pro_tokens.dart';
import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';

/// Floating bottom navigation bar for [PluginsHubPage] featuring:
/// - A full-height (top-to-bottom) center cutout gap between left & right wings.
/// - A large detached circular Explore button with a monochrome compass icon.
/// - Text-only wing labels ("Installed" / "Status") with a sliding pill highlight
///   that animates between the two wings and hides smoothly when Explore is active.
/// - Full theme parity (OKX Dark/Light, Pocket Glass Dark/Light, Classic) and
///   haptic feedback via [HapticService].
class PluginsBottomBar extends StatefulWidget {
  const PluginsBottomBar({
    super.key,
    required this.activeTab,
    required this.installedCount,
    required this.onTabChanged,
  });

  /// 0 = Installed, 1 = Explore, 2 = Status.
  final int activeTab;
  final int installedCount;
  final ValueChanged<int> onTabChanged;

  @override
  State<PluginsBottomBar> createState() => _PluginsBottomBarState();
}

class _PluginsBottomBarState extends State<PluginsBottomBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _slideController;
  late final CurvedAnimation _slideAnimation;

  /// Track wing slot: 0 = left (Installed), 1 = right (Status).
  double _fromWing = 0.0;
  double _toWing = 0.0;
  bool _centerPressed = false;

  static const double _barHeight = 52.0;
  static const double _barCornerRadius = 20.0;
  static const double _centerDiameter = 56.0;
  static const double _cutoutGap = 7.0;
  static const double _cutoutRadius = (_centerDiameter / 2) + _cutoutGap; // 35.0
  static const double _wingHighlightInset = 4.0;

  @override
  void initState() {
    super.initState();
    _fromWing = widget.activeTab == 2 ? 1.0 : 0.0;
    _toWing = _fromWing;
    _slideController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      value: 1.0,
    );
    _slideAnimation = CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didUpdateWidget(covariant PluginsBottomBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeTab != widget.activeTab) {
      if (widget.activeTab == 0 || widget.activeTab == 2) {
        final double nextWing = widget.activeTab == 2 ? 1.0 : 0.0;
        if (oldWidget.activeTab == 1) {
          // Returning from center Explore button: snap position cleanly.
          _fromWing = nextWing;
          _toWing = nextWing;
          _slideController.value = 1.0;
        } else {
          // Sliding between left & right wings.
          _fromWing = _toWing;
          _toWing = nextWing;
          if (ProExperienceScope.shouldAnimate(context)) {
            _slideController.forward(from: 0.0);
          } else {
            _slideController.value = 1.0;
          }
        }
      }
    }
  }

  @override
  void dispose() {
    _slideAnimation.dispose();
    _slideController.dispose();
    super.dispose();
  }

  void _selectTab(int tab) {
    if (tab == 1) {
      HapticService.instance.play(Haptic.press);
    } else {
      HapticService.instance.play(Haptic.select);
    }
    if (tab != widget.activeTab) {
      widget.onTabChanged(tab);
    }
  }

  @override
  Widget build(BuildContext context) {
    final PluginThemeSnapshot t = PluginThemeBridge.fromContext(context);
    final ProTokens? pro = context.maybePro;
    final bool isPocket = pro?.isPocket == true;
    final bool isDark = t.isDark;
    final bool exploreActive = widget.activeTab == 1;
    final double bottomSafe =
        math.max(12.0, MediaQuery.paddingOf(context).bottom + 6.0);

    final Color dockColor = pro != null
        ? (isPocket
            ? (isDark ? const Color(0xEE181620) : const Color(0xF0F7F3F5))
            : (isDark ? const Color(0xF80D0D10) : const Color(0xFAFFFFFF)))
        : (isDark ? const Color(0xF6141418) : const Color(0xFAFFFFFF));

    final Color borderColor =
        isPocket ? (pro?.glassBorder ?? t.borderSubtle) : t.borderSubtle;

    final Color pillColor = isPocket
        ? (isDark ? const Color(0x2EFFFFFF) : const Color(0xFFFFFFFF))
        : (pro != null
            ? (isDark ? const Color(0x22D6FF3F) : const Color(0x14000000))
            : t.pillBg);

    final Color pillBorderColor = isPocket
        ? (pro?.glassBorder ?? t.borderSubtle)
        : (pro != null
            ? (isDark ? const Color(0x45D6FF3F) : const Color(0x22000000))
            : Colors.transparent);

    final Color activeWingText = isPocket
        ? t.textPrimary
        : (pro != null ? (isDark ? pro.brandLime : t.textPrimary) : t.pillFg);
    final Color inactiveWingText = t.textSecondary;

    final Color centerBg = exploreActive
        ? t.pillBg
        : (pro != null
            ? (isPocket
                ? (isDark ? const Color(0xF21E1C26) : const Color(0xF7FFFFFF))
                : (isDark ? const Color(0xFF18181D) : const Color(0xFFFFFFFF)))
            : t.surface);
    final Color centerFg = exploreActive ? t.pillFg : t.textPrimary;
    final Color centerBorder = exploreActive
        ? Colors.transparent
        : (isPocket ? (pro?.glassBorder ?? t.borderStrong) : t.borderStrong);

    final double totalHeight = math.max(_barHeight, _centerDiameter);
    const double dy = _barHeight / 2;
    final double dx = math.sqrt(_cutoutRadius * _cutoutRadius - dy * dy);

    final String installedLabel = widget.installedCount > 0
        ? '${'plugins.installed'.tr()} (${widget.installedCount})'
        : 'plugins.installed'.tr();

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottomSafe),
      child: SizedBox(
        height: totalHeight,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double totalWidth = constraints.maxWidth;
            final double centerX = totalWidth / 2;
            final double leftWingWidth = math.max(0.0, centerX - dx);
            final double rightWingStart = centerX + dx;
            final double rightWingWidth = math.max(0.0, totalWidth - rightWingStart);

            final double leftWingInsetEnd = _cutoutRadius - dx + 6.0;
            final double leftUsableW =
                math.max(40.0, leftWingWidth - leftWingInsetEnd);
            final double rightUsableStart = rightWingStart + leftWingInsetEnd;
            final double rightUsableW =
                math.max(40.0, rightWingWidth - leftWingInsetEnd);

            final _DualWingPathBuilder pathBuilder = _DualWingPathBuilder(
              totalWidth: totalWidth,
              barHeight: _barHeight,
              cornerRadius: _barCornerRadius,
              cutoutRadius: _cutoutRadius,
              cutoutDx: dx,
            );

            return Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                // 1. Subtle drop shadow for both wings
                SizedBox(
                  width: totalWidth,
                  height: _barHeight,
                  child: CustomPaint(
                    painter: _DualWingSurfacePainter(
                      pathBuilder: pathBuilder,
                      fillColor: dockColor,
                      borderColor: borderColor,
                      shadowColor: isDark
                          ? Colors.black.withOpacity(0.45)
                          : Colors.black.withOpacity(0.10),
                    ),
                  ),
                ),

                // 2. Wing backdrop blur (Pocket Glass only) + Sliding highlight pill clipped to wings
                SizedBox(
                  width: totalWidth,
                  height: _barHeight,
                  child: ClipPath(
                    clipper: _DualWingClipper(pathBuilder: pathBuilder),
                    child: _WingBlurWrapper(
                      enableBlur: isPocket && allowProBackdropBlur(),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: IgnorePointer(
                              child: AnimatedOpacity(
                                opacity: exploreActive ? 0.0 : 1.0,
                                duration: const Duration(milliseconds: 180),
                                curve: Curves.easeOut,
                                child: AnimatedBuilder(
                                  animation: _slideAnimation,
                                  builder: (context, _) {
                                    final double p = _slideAnimation.value;
                                    final double wingPos =
                                        lerpDouble(_fromWing, _toWing, p)!;
                                    final double pillLeft = lerpDouble(
                                      _wingHighlightInset,
                                      rightUsableStart,
                                      wingPos,
                                    )!;
                                    final double pillWidth = lerpDouble(
                                      leftUsableW - _wingHighlightInset,
                                      rightUsableW - _wingHighlightInset,
                                      wingPos,
                                    )!;
                                    return Stack(
                                      children: [
                                        Positioned(
                                          left: pillLeft,
                                          top: _wingHighlightInset,
                                          width: math.max(0.0, pillWidth),
                                          height:
                                              _barHeight - _wingHighlightInset * 2,
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              color: pillColor,
                                              borderRadius: BorderRadius.circular(
                                                _barCornerRadius -
                                                    _wingHighlightInset,
                                              ),
                                              border: pillBorderColor ==
                                                      Colors.transparent
                                                  ? null
                                                  : Border.all(
                                                      color: pillBorderColor,
                                                      width: 0.75,
                                                    ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // 3. Left & Right text-only hit targets
                SizedBox(
                  width: totalWidth,
                  height: _barHeight,
                  child: Row(
                    children: [
                      SizedBox(
                        width: leftWingWidth,
                        height: _barHeight,
                        child: Padding(
                          padding: EdgeInsets.only(right: leftWingInsetEnd * 0.72),
                          child: _WingTabButton(
                            key: const ValueKey('plugins_tab_installed'),
                            label: installedLabel,
                            selected: widget.activeTab == 0,
                            activeColor: activeWingText,
                            inactiveColor: inactiveWingText,
                            onTap: () => _selectTab(0),
                          ),
                        ),
                      ),
                      const Spacer(),
                      SizedBox(
                        width: rightWingWidth,
                        height: _barHeight,
                        child: Padding(
                          padding: EdgeInsets.only(left: leftWingInsetEnd * 0.72),
                          child: _WingTabButton(
                            key: const ValueKey('plugins_tab_status'),
                            label: 'plugins.status'.tr(),
                            selected: widget.activeTab == 2,
                            activeColor: activeWingText,
                            inactiveColor: inactiveWingText,
                            onTap: () => _selectTab(2),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 4. Detached circular Explore button inside full-height center cutout
                Positioned(
                  child: Semantics(
                    button: true,
                    selected: exploreActive,
                    label: 'plugins.explore'.tr(),
                    child: Tooltip(
                      message: 'plugins.explore'.tr(),
                      child: GestureDetector(
                        key: const ValueKey('plugins_tab_explore'),
                        onTapDown: (_) => setState(() => _centerPressed = true),
                        onTapCancel: () => setState(() => _centerPressed = false),
                        onTapUp: (_) {
                          setState(() => _centerPressed = false);
                          _selectTab(1);
                        },
                        child: AnimatedScale(
                          scale: _centerPressed ? 0.92 : (exploreActive ? 1.03 : 1.0),
                          duration: const Duration(milliseconds: 140),
                          curve: Curves.easeOutCubic,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 220),
                            curve: Curves.easeOutCubic,
                            width: _centerDiameter,
                            height: _centerDiameter,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: centerBg,
                              border: centerBorder == Colors.transparent
                                  ? null
                                  : Border.all(
                                      color: centerBorder,
                                      width: 0.9,
                                    ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(
                                    isDark
                                        ? (exploreActive ? 0.42 : 0.34)
                                        : (exploreActive ? 0.18 : 0.10),
                                  ),
                                  blurRadius: exploreActive ? 14 : 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              EzLucide.compass,
                              size: 25,
                              color: centerFg,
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

class _WingTabButton extends StatelessWidget {
  const _WingTabButton({
    super.key,
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.inactiveColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color activeColor;
  final Color inactiveColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
            color: selected ? activeColor : inactiveColor,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }
}

/// Temporarily replaces [PluginsBottomBar] when Select mode is active.
class PluginsBatchActionBar extends StatelessWidget {
  const PluginsBatchActionBar({
    super.key,
    required this.activeTab,
    required this.selectedCount,
    required this.allSelected,
    required this.hasEligibleItems,
    required this.updatableSelectedCount,
    required this.busy,
    required this.onToggleSelectAll,
    required this.onCancel,
    this.onDeleteSelected,
    this.onUpdateSelected,
    this.onInstallSelected,
  });

  final int activeTab;
  final int selectedCount;
  final bool allSelected;
  final bool hasEligibleItems;
  final int updatableSelectedCount;
  final bool busy;
  final VoidCallback onToggleSelectAll;
  final VoidCallback onCancel;
  final VoidCallback? onDeleteSelected;
  final VoidCallback? onUpdateSelected;
  final VoidCallback? onInstallSelected;

  @override
  Widget build(BuildContext context) {
    final PluginThemeSnapshot t = PluginThemeBridge.fromContext(context);
    final ProTokens? pro = context.maybePro;
    final bool isPocket = pro?.isPocket == true;
    final bool isDark = t.isDark;
    final double bottomSafe =
        math.max(12.0, MediaQuery.paddingOf(context).bottom + 6.0);

    final Color dockColor = pro != null
        ? (isPocket
            ? (isDark ? const Color(0xF2181620) : const Color(0xF4F7F3F5))
            : (isDark ? const Color(0xFA0D0D10) : const Color(0xFAFFFFFF)))
        : (isDark ? const Color(0xF8141418) : const Color(0xFAFFFFFF));

    final Color borderColor =
        isPocket ? (pro?.glassBorder ?? t.borderSubtle) : t.borderStrong;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottomSafe),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: _WingBlurWrapper(
          enableBlur: isPocket && allowProBackdropBlur(),
          child: Container(
            height: 56,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              color: dockColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: borderColor, width: 0.85),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(isDark ? 0.42 : 0.10),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              children: [
                // Select all / deselect all
                TextButton.icon(
                  key: const ValueKey('plugins_batch_select_all'),
                  onPressed: (busy || !hasEligibleItems)
                      ? null
                      : () {
                          HapticService.instance.play(Haptic.select);
                          onToggleSelectAll();
                        },
                  style: TextButton.styleFrom(
                    foregroundColor: t.textPrimary,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(0, 40),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: Icon(
                    allSelected ? EzLucide.circleCheck : Icons.circle_outlined,
                    size: 18,
                    color: allSelected ? t.accent : t.textSecondary,
                  ),
                  label: Text(
                    allSelected
                        ? 'plugins.deselect_all'.tr()
                        : 'plugins.select_all'.tr(),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),

                const Spacer(),

                if (activeTab == 0) ...[
                  // Delete button
                  TextButton.icon(
                    key: const ValueKey('plugins_batch_delete'),
                    onPressed:
                        (busy || selectedCount == 0 || onDeleteSelected == null)
                            ? null
                            : () {
                                HapticService.instance.play(Haptic.press);
                                onDeleteSelected!();
                              },
                    style: TextButton.styleFrom(
                      foregroundColor: t.expense,
                      disabledForegroundColor: t.textTertiary.withOpacity(0.5),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 40),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(EzLucide.trash2, size: 17),
                    label: Text(
                      selectedCount > 0
                          ? '${'plugins.delete'.tr()} ($selectedCount)'
                          : 'plugins.delete'.tr(),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  // Update button
                  TextButton.icon(
                    key: const ValueKey('plugins_batch_update'),
                    onPressed: (busy ||
                            updatableSelectedCount == 0 ||
                            onUpdateSelected == null)
                        ? null
                        : () {
                            HapticService.instance.play(Haptic.press);
                            onUpdateSelected!();
                          },
                    style: TextButton.styleFrom(
                      foregroundColor: t.income,
                      disabledForegroundColor: t.textTertiary.withOpacity(0.5),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 40),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(EzLucide.refreshCw, size: 16),
                    label: Text(
                      updatableSelectedCount > 0
                          ? '${'plugins.update'.tr()} ($updatableSelectedCount)'
                          : 'plugins.update'.tr(),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ] else if (activeTab == 1) ...[
                  // Install / download selected button
                  SizedBox(
                    height: 38,
                    child: ElevatedButton.icon(
                      key: const ValueKey('plugins_batch_install'),
                      onPressed: (busy ||
                              selectedCount == 0 ||
                              onInstallSelected == null)
                          ? null
                          : () {
                              HapticService.instance.play(Haptic.press);
                              onInstallSelected!();
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: t.pillBg,
                        foregroundColor: t.pillFg,
                        disabledBackgroundColor: t.bgElevated,
                        disabledForegroundColor: t.textTertiary,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: const StadiumBorder(),
                      ),
                      icon: const Icon(EzLucide.download, size: 16),
                      label: Text(
                        selectedCount > 0
                            ? '${'plugins.download'.tr()} ($selectedCount)'
                            : 'plugins.download'.tr(),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ],

                const SizedBox(width: 2),
                // Cancel button
                IconButton(
                  key: const ValueKey('plugins_batch_cancel'),
                  tooltip: 'plugins.cancel'.tr(),
                  onPressed: busy
                      ? null
                      : () {
                          HapticService.instance.play(Haptic.tap);
                          onCancel();
                        },
                  visualDensity: VisualDensity.compact,
                  icon: Icon(EzLucide.x, size: 19, color: t.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DualWingPathBuilder {
  const _DualWingPathBuilder({
    required this.totalWidth,
    required this.barHeight,
    required this.cornerRadius,
    required this.cutoutRadius,
    required this.cutoutDx,
  });

  final double totalWidth;
  final double barHeight;
  final double cornerRadius;
  final double cutoutRadius;
  final double cutoutDx;

  Path build() {
    final double w = totalWidth;
    final double h = barHeight;
    final double r = math.min(cornerRadius, h / 2);
    final double cx = w / 2;
    final double innerLeftX = cx - cutoutDx;
    final double innerRightX = cx + cutoutDx;

    final Path path = Path();

    // Left wing (concave circular cutout on right side, full top-to-bottom)
    if (innerLeftX > r) {
      path.moveTo(r, 0);
      path.lineTo(innerLeftX, 0);
      path.arcToPoint(
        Offset(innerLeftX, h),
        radius: Radius.circular(cutoutRadius),
        clockwise: false,
      );
      path.lineTo(r, h);
      path.arcToPoint(
        Offset(0, h - r),
        radius: Radius.circular(r),
      );
      path.lineTo(0, r);
      path.arcToPoint(
        Offset(r, 0),
        radius: Radius.circular(r),
      );
      path.close();
    }

    // Right wing (concave circular cutout on left side, full top-to-bottom)
    if (w - innerRightX > r) {
      path.moveTo(innerRightX, 0);
      path.lineTo(w - r, 0);
      path.arcToPoint(
        Offset(w, r),
        radius: Radius.circular(r),
      );
      path.lineTo(w, h - r);
      path.arcToPoint(
        Offset(w - r, h),
        radius: Radius.circular(r),
      );
      path.lineTo(innerRightX, h);
      path.arcToPoint(
        Offset(innerRightX, 0),
        radius: Radius.circular(cutoutRadius),
        clockwise: false,
      );
      path.close();
    }

    return path;
  }
}

class _DualWingClipper extends CustomClipper<Path> {
  const _DualWingClipper({required this.pathBuilder});

  final _DualWingPathBuilder pathBuilder;

  @override
  Path getClip(Size size) => pathBuilder.build();

  @override
  bool shouldReclip(covariant _DualWingClipper oldClipper) {
    return oldClipper.pathBuilder.totalWidth != pathBuilder.totalWidth ||
        oldClipper.pathBuilder.barHeight != pathBuilder.barHeight;
  }
}

class _DualWingSurfacePainter extends CustomPainter {
  const _DualWingSurfacePainter({
    required this.pathBuilder,
    required this.fillColor,
    required this.borderColor,
    required this.shadowColor,
  });

  final _DualWingPathBuilder pathBuilder;
  final Color fillColor;
  final Color borderColor;
  final Color shadowColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = pathBuilder.build();
    final Paint shadowPaint = Paint()
      ..color = shadowColor
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.save();
    canvas.translate(0, 4);
    canvas.drawPath(path, shadowPaint);
    canvas.restore();

    final Paint fillPaint = Paint()..color = fillColor;
    canvas.drawPath(path, fillPaint);

    final Paint borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.85;
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _DualWingSurfacePainter oldDelegate) {
    return oldDelegate.fillColor != fillColor ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.shadowColor != shadowColor ||
        oldDelegate.pathBuilder.totalWidth != pathBuilder.totalWidth;
  }
}

class _WingBlurWrapper extends StatelessWidget {
  const _WingBlurWrapper({
    required this.enableBlur,
    required this.child,
  });

  final bool enableBlur;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enableBlur) return child;
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
      child: child,
    );
  }
}
