// Path: lib/widgets/adaptive_nav/dock/dock_layout.dart
import 'dart:math' as math;

import 'package:budget/widgets/adaptive_nav/dock/dock_models.dart';
import 'package:budget/widgets/adaptive_nav/dock/dock_tokens.dart';
import 'package:flutter/widgets.dart';

/// Calculated placement for one bubble item (and its attached label chip).
@immutable
class BubblePlacement {
  const BubblePlacement({
    required this.center,
    required this.diameter,
    required this.labelOnLeft,
    required this.isVerticalFallback,
    required this.labelMaxWidth,
  });

  /// Center coordinate of the circular bubble inside the window coordinate space.
  final Offset center;

  /// Circle diameter (`56dp` primary, `48dp` secondary).
  final double diameter;

  /// True when the label chip should extend to the left of the bubble.
  final bool labelOnLeft;

  /// True when space was too constrained for an arc and the layout fell back
  /// to a clamped vertical column.
  final bool isVerticalFallback;

  /// Clamped max width for the label chip so text never clips off-screen.
  final double labelMaxWidth;

  Rect get bubbleRect =>
      Rect.fromCenter(center: center, width: diameter, height: diameter);
}

/// Computes safe window rectangle minus system insets and an edge margin.
Rect safeDockBounds(
  Size windowSize,
  EdgeInsets safeInsets, {
  double margin = DockTokens.safeAreaEdgeMin,
}) {
  final double left = safeInsets.left + margin;
  final double top = safeInsets.top + margin;
  final double right = math.max(left + 64.0, windowSize.width - safeInsets.right - margin);
  final double bottom = math.max(top + 64.0, windowSize.height - safeInsets.bottom - margin);
  return Rect.fromLTRB(left, top, right, bottom);
}

/// Pure arc layout solver guaranteeing every bubble and its label stay strictly
/// inside `bounds` minus `safeInsets`.
///
/// Strategy:
/// 1. Fan inward from `anchor` (`left` fans toward +X / 0°, `right` fans toward -X / 180°).
/// 2. Compute ideal radius (`112..144dp`) and angular span (`100..140°` expanding
///    slightly for 6–8 items so bubbles never collide).
/// 3. If the arc overflows top/bottom, **rotate** the center angle toward vertical
///    space, then **shrink** the radius down to `arcRadiusMin` (`104dp`).
/// 4. If bubbles still cannot fit cleanly without clipping or overlapping,
///    **fall back to a clamped vertical column** aligned inward from `anchor`.
List<BubblePlacement> layoutArc({
  required Offset anchor,
  required DockSide side,
  required int itemCount,
  required Rect bounds,
  EdgeInsets safeInsets = EdgeInsets.zero,
  double bubbleDiameter = DockTokens.bubbleDiameter,
  double preferredRadius = DockTokens.arcRadiusDefault,
  double minRadius = DockTokens.arcRadiusMin,
  double maxRadius = DockTokens.arcRadiusMax,
  double minGap = DockTokens.bubbleMinGap,
  double labelAllowance = 84.0,
}) {
  if (itemCount <= 0) return const <BubblePlacement>[];

  final Rect safe = Rect.fromLTRB(
    bounds.left + safeInsets.left,
    bounds.top + safeInsets.top,
    math.max(bounds.left + safeInsets.left + bubbleDiameter,
        bounds.right - safeInsets.right),
    math.max(bounds.top + safeInsets.top + bubbleDiameter,
        bounds.bottom - safeInsets.bottom),
  );

  final double half = bubbleDiameter / 2.0;
  final bool labelOnLeft = side == DockSide.right;
  final double minX = safe.left + half + (labelOnLeft ? labelAllowance : 0.0);
  final double maxX = safe.right - half - (!labelOnLeft ? labelAllowance : 0.0);
  final double clampedMinX = math.min(safe.left + half, safe.center.dx);
  final double clampedMaxX = math.max(safe.right - half, safe.center.dx);
  final double minY = safe.top + half;
  final double maxY = safe.bottom - half;

  double computeLabelMaxWidth(Offset center) {
    final double avail = labelOnLeft
        ? (center.dx - half - DockTokens.labelChipGap - safe.left)
        : (safe.right - (center.dx + half + DockTokens.labelChipGap));
    return avail.clamp(48.0, DockTokens.labelChipMaxWidth);
  }

  List<BubblePlacement> buildVerticalColumn() {
    final double step = bubbleDiameter + minGap;
    final double availableHeight = math.max(bubbleDiameter, safe.height);
    final double effectiveStep = itemCount <= 1
        ? 0.0
        : math.min(step, (availableHeight - bubbleDiameter) / (itemCount - 1));
    final double totalHeight =
        itemCount <= 1 ? bubbleDiameter : effectiveStep * (itemCount - 1) + bubbleDiameter;

    double startY = anchor.dy - totalHeight / 2.0 + half;
    final double maxStartY = math.max(minY, maxY - (itemCount - 1) * effectiveStep);
    startY = startY.clamp(minY, maxStartY);

    final double colX = side == DockSide.right
        ? (anchor.dx - (DockTokens.orbDiameter / 2.0 + minGap + half))
            .clamp(clampedMinX, clampedMaxX)
        : (anchor.dx + (DockTokens.orbDiameter / 2.0 + minGap + half))
            .clamp(clampedMinX, clampedMaxX);

    return List<BubblePlacement>.generate(itemCount, (int i) {
      final Offset c = Offset(colX, (startY + i * effectiveStep).clamp(minY, maxY));
      return BubblePlacement(
        center: c,
        diameter: bubbleDiameter,
        labelOnLeft: labelOnLeft,
        isVerticalFallback: true,
        labelMaxWidth: computeLabelMaxWidth(c),
      );
    });
  }

  if (itemCount == 1) {
    final double dx = side == DockSide.right ? -preferredRadius : preferredRadius;
    final Offset c = Offset(
      (anchor.dx + dx).clamp(safe.left + half, safe.right - half),
      anchor.dy.clamp(minY, maxY),
    );
    return <BubblePlacement>[
      BubblePlacement(
        center: c,
        diameter: bubbleDiameter,
        labelOnLeft: labelOnLeft,
        isVerticalFallback: false,
        labelMaxWidth: computeLabelMaxWidth(c),
      ),
    ];
  }

  // Required arc span so neighboring bubbles maintain `minGap` center spacing.
  final double baseCenterAngle = side == DockSide.right ? math.pi : 0.0;
  final double minSpanForCountDeg =
      (itemCount <= 3 ? 100.0 : itemCount <= 5 ? 128.0 : 148.0);
  const double maxSpanRad =
      (DockTokens.arcMaxSpanDeg * math.pi) / 180.0;
  final double idealSpanRad =
      ((minSpanForCountDeg.clamp(DockTokens.arcMinSpanDeg, DockTokens.arcMaxSpanDeg)) *
              math.pi) /
          180.0;

  final double requiredCenterDist = bubbleDiameter + minGap;

  // Try candidate radii from preferred down to minRadius.
  final List<double> radii = <double>[
    preferredRadius.clamp(minRadius, maxRadius),
    (preferredRadius - 12.0).clamp(minRadius, maxRadius),
    minRadius,
  ];

  // Try subtle vertical angle rotations when orb sits near top or bottom edge.
  final double topSpace = math.max(0.0, anchor.dy - safe.top);
  final double botSpace = math.max(0.0, safe.bottom - anchor.dy);
  final double bias = (botSpace - topSpace) / math.max(1.0, safe.height);
  // Positive bias = more room below anchor.
  final List<double> angleOffsets = <double>[
    // When orb is on right (base = π), rotating down is decreasing angle (-Δ);
    // when orb is on left (base = 0), rotating down is increasing angle (+Δ).
    0.0,
    (side == DockSide.right ? -1.0 : 1.0) * bias * 0.65,
    (side == DockSide.right ? -1.0 : 1.0) * bias * 1.05,
    (side == DockSide.right ? -1.0 : 1.0) * 0.55,
    (side == DockSide.right ? 1.0 : -1.0) * 0.55,
    (side == DockSide.right ? -1.0 : 1.0) * 0.90,
    (side == DockSide.right ? 1.0 : -1.0) * 0.90,
  ];

  for (final double r in radii) {
    // Ensure arc chord distance between neighbors >= requiredCenterDist.
    final double minStepAngle =
        2.0 * math.asin((requiredCenterDist / (2.0 * r)).clamp(0.0, 1.0));
    final double spanRad = math.max(
      idealSpanRad,
      minStepAngle * (itemCount - 1),
    );
    if (spanRad > maxSpanRad + 0.35) continue;

    final double effectiveSpan = math.min(spanRad, maxSpanRad + 0.25);

    for (final double rot in angleOffsets) {
      final double midAngle = baseCenterAngle + rot;
      final List<Offset> centers = <Offset>[];
      bool allInside = true;
      bool hasOverlap = false;

      for (int i = 0; i < itemCount; i++) {
        final double t = i / (itemCount - 1);
        // Sweep top -> bottom consistently.
        final double rawOffset = -effectiveSpan / 2.0 + effectiveSpan * t;
        final double angle =
            side == DockSide.right ? (midAngle - rawOffset) : (midAngle + rawOffset);
        final Offset pt = Offset(
          anchor.dx + math.cos(angle) * r,
          anchor.dy + math.sin(angle) * r,
        );

        // Hard bubble bounds check (labelAllowance is soft so narrow widths can still arc).
        if (pt.dx < safe.left + half ||
            pt.dx > safe.right - half ||
            pt.dy < minY ||
            pt.dy > maxY) {
          allInside = false;
          break;
        }
        // Prefer leaving room for label chip when possible.
        if (pt.dx < minX - 36.0 || pt.dx > maxX + 36.0) {
          allInside = false;
          break;
        }
        for (final Offset prev in centers) {
          if ((pt - prev).distance < requiredCenterDist - 0.5) {
            hasOverlap = true;
            break;
          }
        }
        if (hasOverlap) break;
        centers.add(pt);
      }

      if (allInside && !hasOverlap) {
        return centers
            .map(
              (Offset c) => BubblePlacement(
                center: c,
                diameter: bubbleDiameter,
                labelOnLeft: labelOnLeft,
                isVerticalFallback: false,
                labelMaxWidth: computeLabelMaxWidth(c),
              ),
            )
            .toList(growable: false);
      }
    }
  }

  return buildVerticalColumn();
}

/// Computes safe positions for a compact secondary row/column of quick-category
/// bubbles placed beside the primary arc without overlapping any primary bubble
/// or overflowing `bounds`.
List<BubblePlacement> layoutSecondaryBubbles({
  required List<BubblePlacement> primaryPlacements,
  required DockSide side,
  required int count,
  required Rect bounds,
  EdgeInsets safeInsets = EdgeInsets.zero,
  double diameter = DockTokens.subBubbleDiameter,
  double gap = 10.0,
}) {
  if (count <= 0 || primaryPlacements.isEmpty) {
    return const <BubblePlacement>[];
  }
  final Rect safe = Rect.fromLTRB(
    bounds.left + safeInsets.left,
    bounds.top + safeInsets.top,
    math.max(bounds.left + safeInsets.left + diameter,
        bounds.right - safeInsets.right),
    math.max(bounds.top + safeInsets.top + diameter,
        bounds.bottom - safeInsets.bottom),
  );
  final double half = diameter / 2.0;
  final bool labelOnLeft = side == DockSide.right;

  // Anchor secondary column slightly inward past the widest primary bubble edge
  // or directly above/below the primary cluster if width is tight.
  double minPrimaryY = double.infinity;
  double maxPrimaryY = double.negativeInfinity;
  double minPrimaryX = double.infinity;
  double maxPrimaryX = double.negativeInfinity;
  for (final BubblePlacement p in primaryPlacements) {
    minPrimaryY = math.min(minPrimaryY, p.bubbleRect.top);
    maxPrimaryY = math.max(maxPrimaryY, p.bubbleRect.bottom);
    minPrimaryX = math.min(minPrimaryX, p.bubbleRect.left);
    maxPrimaryX = math.max(maxPrimaryX, p.bubbleRect.right);
  }

  final double rowStep = diameter + math.max(gap, 16.0);
  final double labelExtra = 18.0; // room for pill label wider than circle
  final double totalRowWidth = count * diameter + (count - 1) * math.max(gap, 16.0);
  final double belowY = maxPrimaryY + gap + half + 6.0;
  final double aboveY = minPrimaryY - gap - half - 6.0;

  double chosenY;
  if (belowY + half + 26.0 <= safe.bottom) {
    chosenY = belowY;
  } else if (aboveY - half - 26.0 >= safe.top) {
    chosenY = aboveY;
  } else {
    chosenY = (safe.bottom - half - 26.0).clamp(safe.top + half, safe.bottom - half);
  }

  // Align horizontal row toward the content side with breathing room so
  // secondary pill labels never touch the window edge or each other.
  final double anchorCenterX = (minPrimaryX + maxPrimaryX) / 2.0;
  final double effectiveMinX = safe.left + half + labelExtra;
  final double effectiveMaxX = math.max(
    effectiveMinX,
    safe.right - half - labelExtra - (count - 1) * rowStep,
  );
  double startX = (anchorCenterX - totalRowWidth / 2.0 + half)
      .clamp(effectiveMinX, effectiveMaxX);

  // If the row overflows horizontally, pack as many as fit evenly.
  final double usableW = math.max(diameter, safe.width - labelExtra * 2.0);
  final double effectiveStep = count <= 1
      ? 0.0
      : math.min(
          rowStep,
          math.max(
            diameter + 8.0,
            (usableW - diameter) / (count - 1),
          ),
        );

  return List<BubblePlacement>.generate(count, (int i) {
    final double cx = (startX + i * effectiveStep)
        .clamp(effectiveMinX, safe.right - half - labelExtra);
    final double avail = labelOnLeft
        ? (cx - half - safe.left)
        : (safe.right - (cx + half));
    return BubblePlacement(
      center: Offset(cx, chosenY),
      diameter: diameter,
      labelOnLeft: labelOnLeft,
      isVerticalFallback: true,
      labelMaxWidth: avail.clamp(48.0, 120.0),
    );
  });
}
