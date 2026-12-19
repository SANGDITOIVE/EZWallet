// Path: lib/core/motion/motion_navigation.dart
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../haptics/haptic_service.dart';
import '../theme/pro_tokens.dart';
import 'motion_tokens.dart';

enum ProRouteTransitionType {
  fadeThrough,
  sharedAxisHorizontal,
  sharedAxisVertical,
}

/// 1) Chuyển màn hình Fade-Through / Shared-Axis (220–300ms).
/// Tự hạ về chuyển tức thì khi Reduce Motion bật.
/// Parallax `secondaryAnimation` chỉ kích hoạt khi route phía trên là
/// `PageRoute` đặc (`opaque == true`) — tránh đẩy lệch trang khi mở
/// bottom sheet / popup / dialog.
class ProPageRoute<T> extends PageRouteBuilder<T> {
  ProPageRoute({
    required WidgetBuilder builder,
    this.type = ProRouteTransitionType.sharedAxisHorizontal,
    super.settings,
  }) : super(
          opaque: true,
          transitionDuration: Motion.route,
          reverseTransitionDuration: Motion.base,
          pageBuilder: (
            BuildContext context,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
          ) =>
              builder(context),
          transitionsBuilder: (
            BuildContext context,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
            Widget child,
          ) {
            if (!ProExperienceScope.shouldAnimate(context)) return child;
            final ModalRoute<dynamic>? route = ModalRoute.of(context);
            final ValueListenable<bool>? allowParallax =
                route is ProPageRoute<T> ? route._allowSecondaryParallax : null;
            return _ProRouteTransition(
              animation: animation,
              secondaryAnimation: secondaryAnimation,
              allowSecondaryParallax: allowParallax,
              type: type,
              child: child,
            );
          },
        );

  final ProRouteTransitionType type;
  final ValueNotifier<bool> _allowSecondaryParallax = ValueNotifier<bool>(false);

  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    _allowSecondaryParallax.value =
        nextRoute is PageRoute && nextRoute.opaque;
    super.didChangeNext(nextRoute);
  }

  @override
  void dispose() {
    _allowSecondaryParallax.dispose();
    super.dispose();
  }
}

class _ProRouteTransition extends StatefulWidget {
  const _ProRouteTransition({
    required this.animation,
    required this.secondaryAnimation,
    required this.type,
    required this.child,
    this.allowSecondaryParallax,
  });

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final ValueListenable<bool>? allowSecondaryParallax;
  final ProRouteTransitionType type;
  final Widget child;

  @override
  State<_ProRouteTransition> createState() => _ProRouteTransitionState();
}

class _ProRouteTransitionState extends State<_ProRouteTransition> {
  late CurvedAnimation _curved;
  late CurvedAnimation _secondaryCurved;

  @override
  void initState() {
    super.initState();
    _curved = CurvedAnimation(
      parent: widget.animation,
      curve: Motion.easeOut,
      reverseCurve: Curves.easeInCubic,
    );
    _secondaryCurved = CurvedAnimation(
      parent: widget.secondaryAnimation,
      curve: Motion.easeOut,
      reverseCurve: Curves.easeInCubic,
    );
  }

  @override
  void didUpdateWidget(covariant _ProRouteTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      _curved.dispose();
      _curved = CurvedAnimation(
        parent: widget.animation,
        curve: Motion.easeOut,
        reverseCurve: Curves.easeInCubic,
      );
    }
    if (oldWidget.secondaryAnimation != widget.secondaryAnimation) {
      _secondaryCurved.dispose();
      _secondaryCurved = CurvedAnimation(
        parent: widget.secondaryAnimation,
        curve: Motion.easeOut,
        reverseCurve: Curves.easeInCubic,
      );
    }
  }

  @override
  void dispose() {
    _curved.dispose();
    _secondaryCurved.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ProTokens? pro = context.maybePro;
    final Color backdropColor =
        pro?.bgBase ?? Theme.of(context).colorScheme.background;
    final bool isDark = pro?.isDark ??
        Theme.of(context).brightness == Brightness.dark;

    Widget content = ColoredBox(
      color: backdropColor,
      child: widget.child,
    );

    // Subtle parallax shift + dark scrim ONLY when an opaque PageRoute covers this one
    // (never when a bottom sheet, modal, or dialog opens on top).
    if (widget.type == ProRouteTransitionType.sharedAxisHorizontal) {
      content = AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[
          _secondaryCurved,
          if (widget.allowSecondaryParallax != null)
            widget.allowSecondaryParallax!,
        ]),
        child: content,
        builder: (BuildContext context, Widget? child) {
          final bool allowParallax =
              widget.allowSecondaryParallax?.value ?? false;
          final double sec = allowParallax ? _secondaryCurved.value : 0.0;
          if (sec <= 0.0) return child!;
          return FractionalTranslation(
            translation: Offset(-0.12 * sec, 0),
            child: Stack(
              fit: StackFit.passthrough,
              children: <Widget>[
                child!,
                IgnorePointer(
                  child: ColoredBox(
                    color: Colors.black.withOpacity((isDark ? 0.36 : 0.16) * sec),
                  ),
                ),
              ],
            ),
          );
        },
      );
    }

    switch (widget.type) {
      case ProRouteTransitionType.fadeThrough:
        // Opaque backdrop fades in first [0..0.35], then content reveals [0.25..1.0]
        // to eliminate 50/50 ghosting across pages.
        return AnimatedBuilder(
          animation: _curved,
          child: widget.child,
          builder: (BuildContext context, Widget? child) {
            final double v = _curved.value;
            final double bgAlpha = (v / 0.25).clamp(0.0, 1.0);
            final double childAlpha = ((v - 0.25) / 0.75).clamp(0.0, 1.0);
            final double scale = 0.96 + 0.04 * v;
            return ColoredBox(
              color: backdropColor.withOpacity(bgAlpha),
              child: Opacity(
                opacity: childAlpha,
                child: Transform.scale(
                  scale: scale,
                  child: child,
                ),
              ),
            );
          },
        );

      case ProRouteTransitionType.sharedAxisHorizontal:
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1.0, 0),
            end: Offset.zero,
          ).animate(_curved),
          child: DecoratedBox(
            decoration: BoxDecoration(
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withAlpha(isDark ? 100 : 32),
                  blurRadius: 18,
                  offset: const Offset(-4, 0),
                ),
              ],
            ),
            child: content,
          ),
        );

      case ProRouteTransitionType.sharedAxisVertical:
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 1.0),
            end: Offset.zero,
          ).animate(_curved),
          child: content,
        );
    }
  }
}

/// 2) Bottom Sheet có điểm dừng (snap detents) kèm `Haptic.snap` khi chạm mốc,
/// bo góc trên + viền sáng mảnh theo `ProTokens`.
Future<T?> showProModalBottomSheet<T>({
  required BuildContext context,
  required ScrollableWidgetBuilder builder,
  double initialChildSize = 0.55,
  double minChildSize = 0.35,
  double maxChildSize = 0.92,
  List<double> snapSizes = const <double>[0.55, 0.92],
  bool isDismissible = true,
}) {
  final ProTokens t = context.pro;
  final HapticService haptics = ProExperienceScope.hapticsOf(context);
  final bool animate = ProExperienceScope.shouldAnimate(context);

  assert(debugCheckHasMediaQuery(context));
  assert(debugCheckHasMaterialLocalizations(context));

  final NavigatorState navigator = Navigator.of(context);
  final MaterialLocalizations localizations = MaterialLocalizations.of(context);

  return navigator.push(
    _ProModalBottomSheetRoute<T>(
      enterDuration: animate ? Motion.slow : Duration.zero,
      exitDuration: animate ? Motion.base : Duration.zero,
      capturedThemes:
          InheritedTheme.capture(from: context, to: navigator.context),
      isScrollControlled: true,
      isDismissible: isDismissible,
      backgroundColor: Colors.transparent,
      modalBarrierColor: Colors.black.withAlpha(t.isDark ? 160 : 100),
      barrierLabel: localizations.scrimLabel,
      barrierOnTapHint:
          localizations.scrimOnTapHint(localizations.bottomSheetLabel),
      builder: (BuildContext sheetContext) {
        return _ProSnappingSheetHost(
          haptics: haptics,
          initialChildSize: initialChildSize,
          minChildSize: minChildSize,
          maxChildSize: maxChildSize,
          snapSizes: snapSizes,
          builder: builder,
        );
      },
    ),
  );
}

/// Tương thích Flutter 3.19.x (thay cho `sheetAnimationStyle` có từ Flutter 3.22).
class _ProModalBottomSheetRoute<T> extends ModalBottomSheetRoute<T> {
  _ProModalBottomSheetRoute({
    required super.builder,
    required this.enterDuration,
    required this.exitDuration,
    super.capturedThemes,
    super.barrierLabel,
    super.barrierOnTapHint,
    super.backgroundColor,
    super.modalBarrierColor,
    super.isDismissible = true,
    super.isScrollControlled = false,
  });

  final Duration enterDuration;
  final Duration exitDuration;

  @override
  Duration get transitionDuration => enterDuration;

  @override
  Duration get reverseTransitionDuration => exitDuration;

  @override
  AnimationController createAnimationController() {
    final AnimationController controller = super.createAnimationController();
    controller
      ..duration = enterDuration
      ..reverseDuration = exitDuration;
    return controller;
  }
}

class _ProSnappingSheetHost extends StatefulWidget {
  const _ProSnappingSheetHost({
    required this.haptics,
    required this.initialChildSize,
    required this.minChildSize,
    required this.maxChildSize,
    required this.snapSizes,
    required this.builder,
  });

  final HapticService haptics;
  final double initialChildSize;
  final double minChildSize;
  final double maxChildSize;
  final List<double> snapSizes;
  final ScrollableWidgetBuilder builder;

  @override
  State<_ProSnappingSheetHost> createState() => _ProSnappingSheetHostState();
}

class _ProSnappingSheetHostState extends State<_ProSnappingSheetHost> {
  double? _lastSnappedExtent;

  bool _onNotification(DraggableScrollableNotification notification) {
    for (final double snap in widget.snapSizes) {
      if ((notification.extent - snap).abs() < 0.008) {
        if (_lastSnappedExtent != snap) {
          _lastSnappedExtent = snap;
          widget.haptics.play(Haptic.snap);
        }
        return false;
      }
    }
    _lastSnappedExtent = null;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;

    return NotificationListener<DraggableScrollableNotification>(
      onNotification: _onNotification,
      child: DraggableScrollableSheet(
        expand: false,
        snap: true,
        initialChildSize: widget.initialChildSize,
        minChildSize: widget.minChildSize,
        maxChildSize: widget.maxChildSize,
        snapSizes: widget.snapSizes,
        builder: (BuildContext context, ScrollController scrollController) {
          return RepaintBoundary(
            child: Container(
              decoration: BoxDecoration(
                color: t.bgElevated2,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                border: Border(
                  top: BorderSide(color: t.borderGlow, width: 1.0),
                  left: BorderSide(color: t.borderSubtle, width: 0.75),
                  right: BorderSide(color: t.borderSubtle, width: 0.75),
                ),
                boxShadow: <BoxShadow>[t.shadowKey],
              ),
              child: Column(
                children: <Widget>[
                  const SizedBox(height: 10),
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: t.borderStrong,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: widget.builder(context, scrollController),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 3) Pull-to-refresh theo token màu Pro, chỉ rung `Haptic.select` đúng 1 lần
/// khi kéo vượt ngưỡng kích hoạt (không rung liên tục khi cuộn).
class ProRefreshIndicator extends StatefulWidget {
  const ProRefreshIndicator({
    super.key,
    required this.child,
    required this.onRefresh,
    this.displacement = 44.0,
    this.hapticThreshold = 72.0,
  });

  final Widget child;
  final RefreshCallback onRefresh;
  final double displacement;
  final double hapticThreshold;

  @override
  State<ProRefreshIndicator> createState() => _ProRefreshIndicatorState();
}

class _ProRefreshIndicatorState extends State<ProRefreshIndicator> {
  bool _armed = false;

  bool _handleScroll(ScrollNotification notification) {
    if (notification is ScrollUpdateNotification) {
      final double overscroll = -notification.metrics.pixels;
      if (!_armed && overscroll >= widget.hapticThreshold) {
        _armed = true;
        ProExperienceScope.hapticsOf(context).play(Haptic.select);
      } else if (_armed && overscroll < widget.hapticThreshold * 0.6) {
        _armed = false;
      }
    } else if (notification is ScrollEndNotification) {
      _armed = false;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final ProTokens t = context.pro;

    return NotificationListener<ScrollNotification>(
      onNotification: _handleScroll,
      child: RefreshIndicator(
        onRefresh: widget.onRefresh,
        displacement: widget.displacement,
        backgroundColor: t.surfaceHigh,
        color: t.accent,
        strokeWidth: 2.2,
        child: widget.child,
      ),
    );
  }
}
