import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import 'splash_config.dart';

/// Shared geometry paths built strictly from `splash.config.json` viewBox 256.
class WalletVectorGeometry {
  final SplashConfig config;
  final RRect iconBgRRect;
  final RRect walletRRect;
  final RRect cavityRRect;
  final List<RRect> cardRRects;
  final List<RRect> cardInnerStrokeRRects;
  final SpringSimulation cardSpringSimulation;
  final Path frontPocketPath;
  final Path frontPocketTopStrokePath;
  final Path frontPocketBottomHighlightPath;
  final Path cardsBottomClipBasePath;

  WalletVectorGeometry._({
    required this.config,
    required this.iconBgRRect,
    required this.walletRRect,
    required this.cavityRRect,
    required this.cardRRects,
    required this.cardInnerStrokeRRects,
    required this.cardSpringSimulation,
    required this.frontPocketPath,
    required this.frontPocketTopStrokePath,
    required this.frontPocketBottomHighlightPath,
    required this.cardsBottomClipBasePath,
  });

  factory WalletVectorGeometry.fromConfig(SplashConfig config) {
    final g = config.geometry;
    final fp = g.frontPocket;
    final w = g.wallet;
    final r = fp.rx;

    final cardRRects = config.cardLayers
        .map(
          (card) => RRect.fromRectAndRadius(
            Rect.fromLTWH(g.card.x, card.restY, g.card.width, g.card.height),
            Radius.circular(g.card.rx),
          ),
        )
        .toList(growable: false);

    final cardInnerStrokeRRects = config.cardLayers
        .map(
          (card) => RRect.fromRectAndRadius(
            Rect.fromLTWH(
              g.card.x + 0.5,
              card.restY + 0.4,
              g.card.width - 1.0,
              g.card.height - 1.0,
            ),
            Radius.circular(g.card.rx - 0.5),
          ),
        )
        .toList(growable: false);

    final springCfg = config.timings.cards.spring;
    final cardSpringSimulation = SpringSimulation(
      SpringDescription(
        mass: springCfg.mass,
        stiffness: springCfg.stiffness,
        damping: springCfg.damping,
      ),
      0.0,
      1.0,
      0.0,
    );

    final pocketPath = Path()
      ..moveTo(fp.leftX, fp.topY)
      ..lineTo(96, fp.topY)
      ..cubicTo(106, fp.topY, 113, fp.topY + 9, 121, fp.topY + 15.5)
      ..cubicTo(125, fp.topY + 19.2, 131, fp.topY + 19.2, 135, fp.topY + 15.5)
      ..cubicTo(143, fp.topY + 9, 150, fp.topY, 160, fp.topY)
      ..lineTo(fp.rightX, fp.topY)
      ..lineTo(fp.rightX, fp.bottomY - r)
      ..arcToPoint(
        Offset(fp.rightX - r, fp.bottomY),
        radius: Radius.circular(r),
        clockwise: true,
      )
      ..lineTo(fp.leftX + r, fp.bottomY)
      ..arcToPoint(
        Offset(fp.leftX, fp.bottomY - r),
        radius: Radius.circular(r),
        clockwise: true,
      )
      ..close();

    final topStroke = Path()
      ..moveTo(fp.leftX, fp.topY)
      ..lineTo(96, fp.topY)
      ..cubicTo(106, fp.topY, 113, fp.topY + 9, 121, fp.topY + 15.5)
      ..cubicTo(125, fp.topY + 19.2, 131, fp.topY + 19.2, 135, fp.topY + 15.5)
      ..cubicTo(143, fp.topY + 9, 150, fp.topY, 160, fp.topY)
      ..lineTo(fp.rightX, fp.topY);

    final bottomHighlight = Path()
      ..moveTo(fp.leftX + 1.5, fp.bottomY - r + 2)
      ..arcToPoint(
        Offset(fp.leftX + r, fp.bottomY - 0.8),
        radius: Radius.circular(r - 1.5),
        clockwise: false,
      )
      ..lineTo(fp.rightX - r, fp.bottomY - 0.8)
      ..arcToPoint(
        Offset(fp.rightX - 1.5, fp.bottomY - r + 2),
        radius: Radius.circular(r - 1.5),
        clockwise: false,
      );

    final bottomClip = Path()
      ..moveTo(-200, -300)
      ..lineTo(456, -300)
      ..lineTo(456, 165)
      ..lineTo(w.x + w.width, 165)
      ..arcToPoint(
        Offset(w.x + w.width - w.rx, w.y + w.height - 0.5),
        radius: Radius.circular(w.rx),
        clockwise: true,
      )
      ..lineTo(w.x + w.rx, w.y + w.height - 0.5)
      ..arcToPoint(
        Offset(w.x, 165),
        radius: Radius.circular(w.rx),
        clockwise: true,
      )
      ..lineTo(-200, 165)
      ..close();

    return WalletVectorGeometry._(
      config: config,
      iconBgRRect: g.iconBg.toRRect(),
      walletRRect: g.wallet.toRRect(),
      cavityRRect: g.cavity.toRRect(),
      cardRRects: cardRRects,
      cardInnerStrokeRRects: cardInnerStrokeRRects,
      cardSpringSimulation: cardSpringSimulation,
      frontPocketPath: pocketPath,
      frontPocketTopStrokePath: topStroke,
      frontPocketBottomHighlightPath: bottomHighlight,
      cardsBottomClipBasePath: bottomClip,
    );
  }
}

/// Evaluates all 8 splash timeline values cleanly at a single timestamp `elapsedMs`.
class SplashFrameSnapshot {
  final Color backgroundColor;
  final double overlayOpacity;
  final double afterglowOpacity;
  final double glowOpacity;
  final double shadowOpacity;
  final double shadowScaleX;
  final double shadowOffsetY;
  final double entranceOffsetY;
  final double combinedScale;
  final double zoomProgress;
  final double totalIconOpacity;
  final double blurSigma;
  final bool rainbowActive;
  final double rainbowProgress;
  final double rainbowOpacity;
  final List<double> cardPopProgress;

  const SplashFrameSnapshot({
    required this.backgroundColor,
    this.overlayOpacity = 1.0,
    required this.afterglowOpacity,
    required this.glowOpacity,
    required this.shadowOpacity,
    required this.shadowScaleX,
    required this.shadowOffsetY,
    required this.entranceOffsetY,
    required this.combinedScale,
    required this.zoomProgress,
    required this.totalIconOpacity,
    required this.blurSigma,
    required this.rainbowActive,
    required this.rainbowProgress,
    required this.rainbowOpacity,
    required this.cardPopProgress,
  });

  static double _clamp01(double v) => v.clamp(0.0, 1.0);

  static double _segment(double tMs, int startMs, int endMs) {
    if (endMs <= startMs) return tMs >= endMs ? 1.0 : 0.0;
    return _clamp01((tMs - startMs) / (endMs - startMs));
  }

  static SplashFrameSnapshot evaluate({
    required SplashConfig config,
    required double elapsedMs,
    required bool reducedMotion,
    double? skipFadeProgress,
    SpringSimulation? cachedCardSpring,
  }) {
    final t = config.timings;
    final c = config.colors;

    if (reducedMotion) {
      final totalMs = config.reducedMotionDurationMs.toDouble();
      final p = _clamp01(elapsedMs / totalMs);
      final bgT = Curves.easeInOut.transform(_clamp01((p - 0.35) / 0.65));
      final bgColor = Color.lerp(c.bgBase, c.appBg, bgT) ?? c.appBg;
      final iconOpacity = p < 0.25
          ? Curves.easeOut.transform(p / 0.25)
          : (1.0 - Curves.easeIn.transform(_clamp01((p - 0.55) / 0.40)));
      final overlayFadeOut =
          1.0 - Curves.easeOut.transform(_clamp01((p - 0.72) / 0.28));
      return SplashFrameSnapshot(
        backgroundColor: bgColor,
        overlayOpacity: overlayFadeOut,
        afterglowOpacity: 0.0,
        glowOpacity: iconOpacity * 0.65,
        shadowOpacity: iconOpacity,
        shadowScaleX: 1.0,
        shadowOffsetY: 0.0,
        entranceOffsetY: 0.0,
        combinedScale: 1.0,
        zoomProgress: 0.0,
        totalIconOpacity: iconOpacity,
        blurSigma: 0.0,
        rainbowActive: false,
        rainbowProgress: 0.0,
        rainbowOpacity: 0.0,
        cardPopProgress: List<double>.filled(config.cardLayers.length, 0.0),
      );
    }

    if (skipFadeProgress != null) {
      final p = Curves.easeOut.transform(_clamp01(skipFadeProgress));
      final bgColor = Color.lerp(c.bgBase, c.appBg, p) ?? c.appBg;
      return SplashFrameSnapshot(
        backgroundColor: bgColor,
        overlayOpacity: 1.0 - p,
        afterglowOpacity: 0.0,
        glowOpacity: 0.0,
        shadowOpacity: 0.0,
        shadowScaleX: 1.0,
        shadowOffsetY: 0.0,
        entranceOffsetY: 0.0,
        combinedScale: 1.0,
        zoomProgress: 0.0,
        totalIconOpacity: 0.0,
        blurSigma: 0.0,
        rainbowActive: false,
        rainbowProgress: 0.0,
        rainbowOpacity: 0.0,
        cardPopProgress: List<double>.filled(config.cardLayers.length, 0.0),
      );
    }

    // 7-8) Background #2F66BE -> APP_BG (#F4F7FD)
    final bgRaw = _segment(elapsedMs, t.bgTransition.startMs, t.bgTransition.endMs);
    final bgT = t.bgTransition.easing.transform(bgRaw);
    final backgroundColor = Color.lerp(c.bgBase, c.appBg, bgT) ?? c.appBg;

    // 2) Entrance 120-380ms
    final entRaw = _segment(elapsedMs, t.entrance.startMs, t.entrance.endMs);
    final entEase = Curves.easeOutCubic.transform(entRaw);
    final entranceScale =
        ui.lerpDouble(t.entrance.initialScale, t.entrance.targetScale, entEase)!;
    final entranceOffsetY =
        ui.lerpDouble(t.entrance.initialOffsetY, 0.0, entEase)!;
    final entFadeRaw = _segment(
      elapsedMs,
      t.entrance.startMs,
      t.entrance.endMs - 65,
    );
    final entranceOpacity = Curves.easeOut.transform(entFadeRaw);

    // 3) Rainbow 150-600ms + afterglow fading out before 900ms
    final rStart = t.rainbow.startMs;
    final rEnd = t.rainbow.endMs;
    final rRaw = _segment(elapsedMs, rStart, rEnd);
    final rainbowProgress = t.rainbow.easing.transform(rRaw);
    final envIn = _segment(elapsedMs, rStart, rStart + 85);
    final envOut = 1.0 - _segment(elapsedMs, rEnd - 100, rEnd);
    final rainbowOpacity =
        t.rainbow.maxOpacity * math.min(envIn, envOut);
    final rainbowActive =
        elapsedMs >= rStart && elapsedMs <= rEnd && rainbowOpacity > 0.001;

    final afterglowInStart = rStart + 100;
    final afterglowOpacity = elapsedMs < afterglowInStart ||
            elapsedMs > t.rainbow.afterglowEndMs
        ? 0.0
        : (elapsedMs <= t.rainbow.afterglowPeakMs
            ? t.rainbow.afterglowBrightenRatio *
                Curves.easeInOut.transform(
                  _segment(
                    elapsedMs,
                    afterglowInStart,
                    t.rainbow.afterglowPeakMs,
                  ),
                )
            : t.rainbow.afterglowBrightenRatio *
                (1.0 -
                    Curves.easeInOut.transform(
                      _segment(
                        elapsedMs,
                        t.rainbow.afterglowPeakMs,
                        t.rainbow.afterglowEndMs,
                      ),
                    )));

    // 4) Cards spring physics (mass 0.8, stiffness 140, damping 15)
    final springSim = cachedCardSpring ??
        SpringSimulation(
          SpringDescription(
            mass: t.cards.spring.mass,
            stiffness: t.cards.spring.stiffness,
            damping: t.cards.spring.damping,
          ),
          0.0,
          1.0,
          0.0,
        );
    final cardPopProgress = List<double>.generate(
      config.cardLayers.length,
      (i) {
        final card = config.cardLayers[i];
        if (elapsedMs < card.startMs) return 0.0;
        final tSec = (elapsedMs - card.startMs) / 1000.0;
        return springSim.x(tSec).clamp(0.0, 1.25);
      },
      growable: false,
    );

    // 5) Anticipation 620-700ms
    final antRaw = _segment(
      elapsedMs,
      t.anticipation.startMs,
      t.anticipation.endMs,
    );
    final anticipationMultiplier = ui.lerpDouble(
      1.0,
      t.anticipation.targetScale,
      Curves.easeInOutSine.transform(antRaw),
    )!;

    // 6) Zoom out 700-1120ms + fade 870-1120ms + blur in last 200ms (920-1120ms)
    final zoomRaw = _segment(elapsedMs, t.zoomOut.startMs, t.zoomOut.endMs);
    final zoomProgress = t.zoomOut.easing.transform(zoomRaw);
    final zoomMultiplier = 1.0 +
        zoomProgress *
            (t.zoomOut.endScale / t.anticipation.targetScale - 1.0);

    final fadeOutRaw = _segment(
      elapsedMs,
      t.zoomOut.fadeStartMs,
      t.zoomOut.fadeEndMs,
    );
    final exitOpacity = 1.0 - Curves.easeOutQuad.transform(fadeOutRaw);

    final blurRaw = _segment(
      elapsedMs,
      t.zoomOut.blurStartMs,
      t.zoomOut.fadeEndMs,
    );
    final blurSigma = t.zoomOut.maxBlurPx * Curves.easeInOutQuad.transform(blurRaw);

    final totalIconOpacity = entranceOpacity * exitOpacity;

    // Background glow & drop shadow
    final glowOpacity = entEase * exitOpacity;
    final shadowOutRaw = _segment(
      elapsedMs,
      t.zoomOut.startMs,
      t.zoomOut.fadeStartMs + 65,
    );
    final shadowOpacity = entEase * (1.0 - Curves.easeOutQuad.transform(shadowOutRaw));
    final shadowScaleX = entranceScale * anticipationMultiplier;
    final shadowOffsetY = ui.lerpDouble(10.0, 0.0, entEase)!;

    // Smoothly dissolve the final APP_BG veil into the live home screen
    // instead of freezing opaque and hard-cutting at durationMs.
    final veilFadeStartMs = math.max(t.zoomOut.fadeEndMs, t.bgTransition.endMs - 180);
    final veilFadeRaw = _segment(elapsedMs, veilFadeStartMs, config.durationMs);
    final overlayOpacity = 1.0 - Curves.easeOutCubic.transform(veilFadeRaw);

    return SplashFrameSnapshot(
      backgroundColor: backgroundColor,
      overlayOpacity: overlayOpacity,
      afterglowOpacity: afterglowOpacity,
      glowOpacity: glowOpacity,
      shadowOpacity: shadowOpacity,
      shadowScaleX: shadowScaleX,
      shadowOffsetY: shadowOffsetY,
      entranceOffsetY: entranceOffsetY,
      combinedScale: entranceScale * anticipationMultiplier * zoomMultiplier,
      zoomProgress: zoomProgress,
      totalIconOpacity: totalIconOpacity,
      blurSigma: blurSigma,
      rainbowActive: rainbowActive,
      rainbowProgress: rainbowProgress,
      rainbowOpacity: rainbowOpacity,
      cardPopProgress: cardPopProgress,
    );
  }
}

class SplashBackgroundPainter extends CustomPainter {
  final SplashConfig config;
  final SplashFrameSnapshot snapshot;
  final Offset safeCenter;
  final double iconPx;

  const SplashBackgroundPainter({
    required this.config,
    required this.snapshot,
    required this.safeCenter,
    required this.iconPx,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final masterAlpha = snapshot.overlayOpacity;
    if (masterAlpha <= 0.001) return;

    final fullRect = Offset.zero & size;
    canvas.drawRect(
      fullRect,
      Paint()..color = snapshot.backgroundColor.withOpacity(masterAlpha),
    );

    if (snapshot.afterglowOpacity > 0.001) {
      final isLightIntro = config.visualAccent?.lightSystemIcons == true;
      canvas.drawRect(
        fullRect,
        Paint()
          ..color = config.colors.bgAfterglow
              .withOpacity(snapshot.afterglowOpacity * masterAlpha)
          ..blendMode = isLightIntro ? BlendMode.srcOver : BlendMode.screen,
      );
    }

    final ratioToDesign = iconPx / 460.0;
    final glowScale = iconPx / config.geometry.targetIconWidthPx;
    final scaledRatio = ratioToDesign * (config.geometry.targetIconWidthPx / 360.0);

    if (snapshot.glowOpacity > 0.001) {
      final glowRadius = 440.0 * ratioToDesign * glowScale / ratioToDesign;
      final effectiveGlowRadius = 440.0 * (iconPx / 460.0);
      final glowCenter = safeCenter;
      final glowColor = config.colors.bgGlow;
      final glowPaint = Paint()
        ..shader = ui.Gradient.radial(
          glowCenter,
          effectiveGlowRadius > 0 ? effectiveGlowRadius : glowRadius,
          [
            glowColor.withOpacity(0.90 * snapshot.glowOpacity),
            glowColor.withOpacity(0.62 * snapshot.glowOpacity),
            glowColor.withOpacity(0.26 * snapshot.glowOpacity),
            glowColor.withOpacity(0.07 * snapshot.glowOpacity),
            glowColor.withOpacity(0.0),
          ],
          const [0.0, 0.28, 0.56, 0.80, 1.0],
        );
      canvas.drawCircle(glowCenter, effectiveGlowRadius, glowPaint);
    }

    if (snapshot.shadowOpacity > 0.001) {
      final shadowY = safeCenter.dy +
          266.0 * (iconPx / 460.0) +
          snapshot.shadowOffsetY * (iconPx / config.geometry.targetIconWidthPx);
      final rx = 210.0 * (iconPx / 460.0) * snapshot.shadowScaleX;
      final ry = 44.0 * (iconPx / 460.0);
      if (rx > 0.5 && ry > 0.5) {
        final shadowColor = config.colors.dropShadow;
        canvas.save();
        canvas.translate(safeCenter.dx, shadowY);
        canvas.scale(1.0, ry / rx);
        final shadowPaint = Paint()
          ..shader = ui.Gradient.radial(
            Offset.zero,
            rx,
            [
              shadowColor.withOpacity(0.35 * snapshot.shadowOpacity),
              shadowColor.withOpacity(0.22 * snapshot.shadowOpacity),
              shadowColor.withOpacity(0.06 * snapshot.shadowOpacity),
              shadowColor.withOpacity(0.0),
            ],
            const [0.0, 0.45, 0.75, 1.0],
          );
        canvas.drawCircle(Offset.zero, rx, shadowPaint);
        canvas.restore();
      }
    }
    // Keep analyzer clean on helper local
    assert(scaledRatio >= 0);
  }

  @override
  bool shouldRepaint(covariant SplashBackgroundPainter oldDelegate) {
    return oldDelegate.snapshot != snapshot ||
        oldDelegate.safeCenter != safeCenter ||
        oldDelegate.iconPx != iconPx;
  }
}

/// Diagonal rainbow beam sweeping from bottom-left to top-right across any viewport aspect ratio.
class RainbowBeamPainter extends CustomPainter {
  final SplashConfig config;
  final SplashFrameSnapshot snapshot;

  const RainbowBeamPainter({
    required this.config,
    required this.snapshot,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (!snapshot.rainbowActive) return;

    final diagonal = math.sqrt(size.width * size.width + size.height * size.height);
    if (diagonal <= 0) return;

    final beamWidth = diagonal * config.timings.rainbow.widthDiagonalRatio;
    final beamLength = diagonal * 2.4;
    final travelHalfSpan = diagonal / 2 + beamWidth * 0.55;
    final shift = ui.lerpDouble(
      -travelHalfSpan,
      travelHalfSpan,
      snapshot.rainbowProgress,
    )!;

    // Direction from bottom-left (0, H) toward top-right (W, 0)
    final angleRad = -math.atan2(size.height, size.width);
    final colors = config.colors.rainbow;
    final leadWhite = config.colors.beamLeadingHighlight;
    final leadAlpha = config.timings.rainbow.leadingHighlightOpacity;
    final accent = config.visualAccent;
    final maxOp = accent?.rainbowMaxOpacity ?? config.timings.rainbow.maxOpacity;
    final masterOpacity = config.timings.rainbow.maxOpacity > 0
        ? snapshot.rainbowOpacity * (maxOp / config.timings.rainbow.maxOpacity)
        : snapshot.rainbowOpacity;

    final gradColors = <Color>[
      colors[0].withOpacity(0.0),
      colors[0].withOpacity(0.92 * masterOpacity),
      colors[1].withOpacity(masterOpacity),
      colors[2].withOpacity(masterOpacity),
      colors[3].withOpacity(masterOpacity),
      colors[4].withOpacity(masterOpacity),
      colors[5].withOpacity(masterOpacity),
      colors[6].withOpacity(0.96 * masterOpacity),
      leadWhite.withOpacity(leadAlpha * masterOpacity),
      leadWhite.withOpacity(leadAlpha * masterOpacity),
      leadWhite.withOpacity(0.14 * masterOpacity),
      leadWhite.withOpacity(0.0),
    ];
    const gradStops = <double>[
      0.0,
      0.14,
      0.26,
      0.38,
      0.50,
      0.62,
      0.74,
      0.86,
      0.935,
      0.95,
      0.97,
      1.0,
    ];

    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: beamWidth,
      height: beamLength,
    );

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(angleRad);
    canvas.translate(shift, 0);

    final paint = Paint()
      ..blendMode = accent?.rainbowBlendMode ?? BlendMode.screen
      ..shader = ui.Gradient.linear(
        Offset(-beamWidth / 2, 0),
        Offset(beamWidth / 2, 0),
        gradColors,
        gradStops,
      );
    canvas.drawRect(rect, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant RainbowBeamPainter oldDelegate) {
    return oldDelegate.snapshot != snapshot;
  }
}

/// Vector wallet icon + 4 cards + front pocket + wallet-clipped beam sheen.
class WalletIconPainter extends CustomPainter {
  final SplashConfig config;
  final WalletVectorGeometry geometry;
  final SplashFrameSnapshot snapshot;
  final Offset safeCenter;
  final double iconPx;

  const WalletIconPainter({
    required this.config,
    required this.geometry,
    required this.snapshot,
    required this.safeCenter,
    required this.iconPx,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final iconAlpha = snapshot.totalIconOpacity;
    if (iconAlpha <= 0.001) return;

    final g = config.geometry;
    final c = config.colors;
    final halfViewBox = g.viewBoxSize / 2;
    final baseViewBoxScale = iconPx / g.iconBg.width;
    final totalViewBoxScale = baseViewBoxScale * snapshot.combinedScale;
    final offsetPx =
        snapshot.entranceOffsetY * (iconPx / g.targetIconWidthPx);

    canvas.save();
    canvas.translate(safeCenter.dx, safeCenter.dy + offsetPx);
    canvas.scale(totalViewBoxScale);
    canvas.translate(-halfViewBox, -halfViewBox);

    // 1. Icon rounded square
    final accent = config.visualAccent;
    final iconBgPaint = Paint();
    final iconBgGrad = accent?.iconBgGradient;
    if (iconBgGrad != null && iconBgGrad.length >= 2) {
      iconBgPaint.shader = ui.Gradient.linear(
        Offset(g.iconBg.x, g.iconBg.y),
        Offset(g.iconBg.x + g.iconBg.width, g.iconBg.y + g.iconBg.height),
        iconBgGrad.map((col) => col.withOpacity(col.opacity * iconAlpha)).toList(),
      );
    } else {
      iconBgPaint.color = c.iconBg.withOpacity(c.iconBg.opacity * iconAlpha);
    }
    canvas.drawRRect(geometry.iconBgRRect, iconBgPaint);

    // Subtle outer shadow under wallet body
    canvas.drawRRect(
      geometry.walletRRect.shift(const Offset(0, 1.5)),
      Paint()..color = c.layerShadow.withOpacity(0.22 * iconAlpha),
    );

    // 2. Wallet back body (#BFD8FA)
    canvas.drawRRect(
      geometry.walletRRect,
      Paint()
        ..color = c.walletBody.withOpacity(c.walletBody.opacity * iconAlpha),
    );

    // Inner cavity + top shadow rim
    canvas.drawRRect(
      geometry.cavityRRect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, g.cavity.y),
          Offset(0, g.cavity.y + g.cavity.height),
          [
            c.layerShadow.withOpacity(0.95 * iconAlpha),
            c.walletCavity.withOpacity(c.walletCavity.opacity * iconAlpha),
            c.walletCavity.withOpacity(c.walletCavity.opacity * iconAlpha),
          ],
          const [0.0, 0.35, 1.0],
        ),
    );
    canvas.drawRRect(
      geometry.cavityRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = c.layerShadow.withOpacity(0.45 * iconAlpha),
    );

    // 3. Stacked cards (clipped at wallet bottom & always behind FrontPocket)
    // Use fast axis-aligned Rect clip (front pocket covers rounded bottom corners)
    // to avoid per-frame GPU stencil path tessellation at 7x zoom scale.
    final pocketScale =
        1.0 + snapshot.zoomProgress * config.timings.zoomOut.frontPocketDepthFactor;

    canvas.save();
    if ((pocketScale - 1.0).abs() > 0.0001) {
      canvas.translate(halfViewBox, halfViewBox);
      canvas.scale(pocketScale);
      canvas.translate(-halfViewBox, -halfViewBox);
      canvas.clipRect(const Rect.fromLTRB(-200, -300, 456, 178));
      canvas.translate(halfViewBox, halfViewBox);
      canvas.scale(1.0 / pocketScale);
      canvas.translate(-halfViewBox, -halfViewBox);
    } else {
      canvas.clipRect(const Rect.fromLTRB(-200, -300, 456, 178));
    }

    final cardClipPaths = snapshot.rainbowActive ? <Path>[] : null;
    for (var i = 0; i < config.cardLayers.length; i++) {
      final card = config.cardLayers[i];
      final popProgress = snapshot.cardPopProgress[i];
      final translateY = -popProgress * card.popHeight +
          snapshot.zoomProgress * card.zoomLiftY;
      final rotateRad = popProgress * card.fanAngleDeg * math.pi / 180.0;
      final depthScale = 1.0 + snapshot.zoomProgress * card.zoomDepthFactor;

      final cardRRect = geometry.cardRRects[i];
      final cardInnerRRect = geometry.cardInnerStrokeRRects[i];

      canvas.save();
      if ((depthScale - 1.0).abs() > 0.0001) {
        canvas.translate(halfViewBox, halfViewBox);
        canvas.scale(depthScale);
        canvas.translate(-halfViewBox, -halfViewBox);
      }
      if (rotateRad.abs() > 0.0001) {
        canvas.translate(g.card.pivotX, g.card.pivotY);
        canvas.rotate(rotateRad);
        canvas.translate(-g.card.pivotX, -g.card.pivotY);
      }
      if (translateY.abs() > 0.0001) {
        canvas.translate(0, translateY);
      }

      final cardGrads = accent?.cardGradients;
      final cardRims = accent?.cardRimColors;
      final glowCol = accent?.frontCardGlowColor;
      final glowIdx = accent?.frontCardGlowIndex;

      if (glowCol != null && (glowIdx == null || glowIdx == i)) {
        canvas.drawRRect(
          cardRRect.inflate(2.2),
          Paint()
            ..color = glowCol.withOpacity(0.42 * iconAlpha)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7.0),
        );
      }

      canvas.drawRRect(
        cardRRect.shift(const Offset(0, -1.4)),
        Paint()..color = c.layerShadow.withOpacity(0.34 * iconAlpha),
      );
      if (cardGrads != null && i < cardGrads.length && cardGrads[i].length >= 2) {
        canvas.drawRRect(
          cardRRect,
          Paint()
            ..shader = ui.Gradient.linear(
              Offset(cardRRect.left, cardRRect.top),
              Offset(cardRRect.right, cardRRect.top),
              cardGrads[i]
                  .map((col) => col.withOpacity(col.opacity * iconAlpha))
                  .toList(),
            ),
        );
      } else {
        canvas.drawRRect(
          cardRRect,
          Paint()..color = card.color.withOpacity(card.color.opacity * iconAlpha),
        );
      }
      if (cardRims != null && i < cardRims.length) {
        final rim = cardRims[i];
        // Soft neon outer rim glow
        canvas.drawRRect(
          cardInnerRRect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = (accent?.cardRimWidth ?? 1.6) + 2.2
            ..color = rim.withOpacity(0.48 * iconAlpha)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.2),
        );
        // Crisp bright neon rim line
        canvas.drawRRect(
          cardInnerRRect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = accent?.cardRimWidth ?? 1.6
            ..color = rim.withOpacity(0.96 * iconAlpha),
        );
      } else {
        canvas.drawRRect(
          cardInnerRRect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.75
            ..color = Colors.white
                .withOpacity((card.index == 3 ? 0.45 : 0.24) * iconAlpha),
        );
      }
      canvas.restore();

      // Record transformed card silhouette for wallet+cards beam clip
      if (cardClipPaths != null) {
        final m = Matrix4.identity()
          ..translate(halfViewBox, halfViewBox)
          ..scale(depthScale)
          ..translate(-halfViewBox, -halfViewBox)
          ..translate(g.card.pivotX, g.card.pivotY)
          ..rotateZ(rotateRad)
          ..translate(-g.card.pivotX, -g.card.pivotY)
          ..translate(0.0, translateY);
        cardClipPaths.add((Path()..addRRect(cardRRect)).transform(m.storage));
      }
    }
    canvas.restore();

    // 4. Front pocket with V-notch and bottom highlight
    canvas.save();
    if ((pocketScale - 1.0).abs() > 0.0001) {
      canvas.translate(halfViewBox, halfViewBox);
      canvas.scale(pocketScale);
      canvas.translate(-halfViewBox, -halfViewBox);
    }

    canvas.save();
    canvas.translate(0, -1.2);
    canvas.drawPath(
      geometry.frontPocketTopStrokePath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = c.layerShadow.withOpacity(0.32 * iconAlpha),
    );
    canvas.restore();

    final pocketGrad = accent?.pocketGradient;
    final pocketPaint = Paint();
    if (pocketGrad != null && pocketGrad.length >= 2) {
      pocketPaint.shader = ui.Gradient.linear(
        Offset(g.frontPocket.leftX, g.frontPocket.topY),
        Offset(g.frontPocket.rightX, g.frontPocket.bottomY),
        pocketGrad.map((col) => col.withOpacity(col.opacity * iconAlpha)).toList(),
      );
    } else {
      pocketPaint.color =
          c.frontPocket.withOpacity(c.frontPocket.opacity * iconAlpha);
    }
    canvas.drawPath(geometry.frontPocketPath, pocketPaint);

    canvas.save();
    canvas.translate(0, 0.7);
    canvas.drawPath(
      geometry.frontPocketTopStrokePath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = c.walletBottomHighlight.withOpacity(0.85 * iconAlpha),
    );
    canvas.restore();

    canvas.drawPath(
      geometry.frontPocketBottomHighlightPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..color = c.walletBottomHighlight
            .withOpacity(c.walletBottomHighlight.opacity * iconAlpha),
    );
    canvas.restore();

    // 5. Wallet-clipped highlight (35% max opacity) matching rainbow beam pass
    if (cardClipPaths != null && totalViewBoxScale > 0) {
      final diagonal = math.sqrt(size.width * size.width + size.height * size.height);
      final beamWidth = diagonal * config.timings.rainbow.widthDiagonalRatio;
      final travelHalfSpan = diagonal / 2 + beamWidth * 0.55;
      final shiftAlongSweep = ui.lerpDouble(
        -travelHalfSpan,
        travelHalfSpan,
        snapshot.rainbowProgress,
      )!;
      final vbBeamWidth = math.min(260.0, beamWidth / totalViewBoxScale);
      final vbShift = shiftAlongSweep / totalViewBoxScale;
      final angleRad = -math.atan2(size.height, size.width);
      final clipOpacity = config.timings.rainbow.walletClipMaxOpacity *
          (snapshot.rainbowOpacity / config.timings.rainbow.maxOpacity);

      final silhouette = Path()..addRRect(geometry.walletRRect);
      for (final cardPath in cardClipPaths) {
        silhouette.addPath(cardPath, Offset.zero);
      }

      canvas.save();
      canvas.clipPath(silhouette);
      canvas.translate(halfViewBox, halfViewBox);
      canvas.rotate(angleRad);
      canvas.translate(vbShift, 0);

      final sheenRect = Rect.fromCenter(
        center: Offset.zero,
        width: vbBeamWidth,
        height: 440,
      );
      canvas.drawRect(
        sheenRect,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(-vbBeamWidth / 2, 0),
            Offset(vbBeamWidth / 2, 0),
            [
              Colors.white.withOpacity(0.0),
              c.rainbow[2].withOpacity(clipOpacity * 0.7),
              Colors.white.withOpacity(clipOpacity),
              Colors.white.withOpacity(0.0),
            ],
            const [0.0, 0.35, 0.65, 1.0],
          ),
      );
      canvas.restore();
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant WalletIconPainter oldDelegate) {
    return oldDelegate.snapshot != snapshot ||
        oldDelegate.safeCenter != safeCenter ||
        oldDelegate.iconPx != iconPx;
  }
}
