import 'package:budget/core/haptics/haptic_service.dart';
import 'package:budget/core/theme/ez_lucide.dart';
import 'package:budget/v2_features/finamap/widgets/finamap_theme_helper.dart';
import 'package:budget/v2_features/plugins/services/plugin_theme_bridge.dart';
import 'package:flutter/material.dart';

/// Signature FinaMap top floating chrome:
/// - Outer feathered halo backdrop that fades softly outward over the map
/// - Floating 4-tab segmented pill bar (`Bản đồ`, `Địa điểm`, `Cần duyệt`, `Khám phá`)
/// - Minimalist 3D-tilted trapezoid `"FinaMap"` signboard hanging directly below
///   the pill on the Map tab (wider top edge, sides angling subtly inward downward).
class FinaMapTopChrome extends StatelessWidget {
  final PluginThemeSnapshot theme;
  final int activeIndex;
  final int reviewBadgeCount;
  final bool showBackButton;
  final bool showSignboard;
  final VoidCallback? onBack;
  final ValueChanged<int> onTabSelected;

  const FinaMapTopChrome({
    super.key,
    required this.theme,
    required this.activeIndex,
    required this.reviewBadgeCount,
    required this.onTabSelected,
    this.showBackButton = false,
    this.showSignboard = true,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final t = theme;
    final topInset = MediaQuery.paddingOf(context).top;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Feathered outer backdrop block fading smoothly outward into the map.
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: topInset + (showSignboard ? 106 : 70),
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    t.bgBase.withOpacity(t.isDark ? 0.88 : 0.90),
                    t.bgBase.withOpacity(t.isDark ? 0.56 : 0.62),
                    t.bgBase.withOpacity(0.0),
                  ],
                  stops: const <double>[0.0, 0.58, 1.0],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(12, topInset + 8, 12, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Soft radial-feeling feathered frame around the floating pill.
              Container(
                padding: const EdgeInsets.all(3.5),
                decoration: BoxDecoration(
                  color: t.surface.withOpacity(t.isDark ? 0.90 : 0.94),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: t.borderSubtle, width: 0.75),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: t.bgBase.withOpacity(t.isDark ? 0.45 : 0.14),
                      blurRadius: 18,
                      spreadRadius: 4,
                      offset: const Offset(0, 4),
                    ),
                    BoxShadow(
                      color: Colors.black.withOpacity(t.isDark ? 0.28 : 0.06),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    if (showBackButton) ...[
                      InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () {
                          HapticService.instance.play(Haptic.tap);
                          (onBack ?? () => Navigator.of(context).maybePop())();
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Icon(
                            EzLucide.arrowLeft,
                            size: 16,
                            color: t.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                    ],
                    _pillSegment(t, 0, 'Bản đồ'),
                    _pillSegment(t, 1, 'Địa điểm'),
                    _pillSegment(t, 2, 'Khám phá'),
                  ],
                ),
              ),
              if (showSignboard)
                Transform(
                  alignment: Alignment.topCenter,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0028)
                    ..rotateX(0.32),
                  child: _TiltedSignboard(theme: t),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _pillSegment(PluginThemeSnapshot t, int index, String label) {
    final active = activeIndex == index;
    return Expanded(
      child: Material(
        color: active ? t.pillBg : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () {
            HapticService.instance.play(Haptic.select);
            onTabSelected(index);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.8,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? t.pillFg : t.textSecondary,
                fontFeatures: FinaMapThemeHelper.tabularNums,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Minimalist hanging trapezoid signboard with sides tapering gently inward
/// toward the bottom edge, echoing a tilted street/shop sign.
class _TiltedSignboard extends StatelessWidget {
  final PluginThemeSnapshot theme;

  const _TiltedSignboard({required this.theme});

  @override
  Widget build(BuildContext context) {
    final t = theme;
    return IgnorePointer(
      child: CustomPaint(
        painter: _TrapezoidSignPainter(
          fillColor: t.surface.withOpacity(t.isDark ? 0.94 : 0.96),
          borderColor: t.borderStrong,
          shadowColor: Colors.black.withOpacity(t.isDark ? 0.34 : 0.12),
        ),
        child: Container(
          width: 122,
          height: 25,
          alignment: Alignment.center,
          padding: const EdgeInsets.only(bottom: 1),
          child: Text(
            'FinaMap',
            maxLines: 1,
            style: TextStyle(
              fontSize: 12.2,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.45,
              color: t.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _TrapezoidSignPainter extends CustomPainter {
  final Color fillColor;
  final Color borderColor;
  final Color shadowColor;

  const _TrapezoidSignPainter({
    required this.fillColor,
    required this.borderColor,
    required this.shadowColor,
  });

  Path _buildPath(Size size) {
    const inset = 11.0; // Left & right taper inward downward.
    const br = 7.0;
    final w = size.width;
    final h = size.height;
    return Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w - inset, h - br)
      ..quadraticBezierTo(w - inset - 1.5, h, w - inset - br, h)
      ..lineTo(inset + br, h)
      ..quadraticBezierTo(inset + 1.5, h, inset, h - br)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildPath(size);
    canvas.drawPath(
      path.shift(const Offset(0, 2.5)),
      Paint()
        ..color = shadowColor
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.75,
    );
  }

  @override
  bool shouldRepaint(covariant _TrapezoidSignPainter oldDelegate) {
    return oldDelegate.fillColor != fillColor ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.shadowColor != shadowColor;
  }
}
