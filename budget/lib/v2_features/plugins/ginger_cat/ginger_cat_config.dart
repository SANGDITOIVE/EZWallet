import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// Centralized configuration for Mèo GINGER animation timings, geometry,
/// spring/gravity physics, and micro-effects.
@immutable
class GingerCatConfig {
  const GingerCatConfig({
    // State durations (seconds)
    this.peekDuration = 1.5,
    this.jumpInDuration = 0.8,
    this.lookDuration = 2.0,
    this.approachDuration = 2.0,
    this.sniffDuration = 1.5,
    this.playMinDuration = 6.0,
    this.playMaxDuration = 8.0,
    this.hopOverDuration = 0.9,
    this.pushDuration = 2.5,
    this.fallDuration = 0.8,
    this.exitDuration = 1.0,
    this.teleportDuration = 0.6,
    this.restMinDuration = 20.0,
    this.restMaxDuration = 40.0,
    // Geometry & sizing
    this.minCatHeight = 80.0,
    this.maxCatHeight = 110.0,
    this.screenWidthRatio = 0.23,
    this.catAspectRatio = 444.0 / 256.0,
    this.catBodyWidthRatio = 1.05,
    this.horizontalMargins = 24.0,
    // Jump / walk / squash-stretch physics
    this.jumpInHeight = 46.0,
    this.hopOverClearance = 26.0,
    this.exitJumpHeight = 42.0,
    this.walkCycleHz = 6.0,
    this.walkBobAmplitude = 3.5,
    this.walkForwardLeanRad = 0.045,
    this.crouchScaleX = 1.12,
    this.crouchScaleY = 0.86,
    this.airStretchScaleX = 1.08,
    this.airStretchScaleY = 0.93,
    this.landSquashScaleX = 1.15,
    this.landSquashScaleY = 0.84,
    // Greeting spring physics
    this.springStiffness = 180.0,
    this.springDamping = 14.0,
    this.angleSpringStiffness = 140.0,
    this.angleSpringDamping = 11.0,
    // Fall physics
    this.fallGravity = 1400.0,
    this.fallAngularAccel = 7.5,
    // Festive hat physics
    this.hatPopVx = 135.0,
    this.hatPopVy = -210.0,
    this.hatGravity = 920.0,
    this.hatSpinRadPerSec = 6.2,
    this.hatBounceRestitution = 0.34,
    // Micro-effects
    this.maxDustPuffs = 16,
    this.dustLifetime = 0.38,
    this.teleportShimmerLifetime = 0.55,
    this.maxStepDt = 0.05,
    // Hit timing fractions (overrideable from pack.json in Phase 3)
    this.playTapFraction = 0.48,
    this.pushImpactFractions = const <double>[0.22, 0.52, 0.78],
  });

  final double peekDuration;
  final double jumpInDuration;
  final double lookDuration;
  final double approachDuration;
  final double sniffDuration;
  final double playMinDuration;
  final double playMaxDuration;
  final double hopOverDuration;
  final double pushDuration;
  final double fallDuration;
  final double exitDuration;
  final double teleportDuration;
  final double restMinDuration;
  final double restMaxDuration;

  final double minCatHeight;
  final double maxCatHeight;
  final double screenWidthRatio;
  final double catAspectRatio;
  final double catBodyWidthRatio;
  final double horizontalMargins;

  final double jumpInHeight;
  final double hopOverClearance;
  final double exitJumpHeight;
  final double walkCycleHz;
  final double walkBobAmplitude;
  final double walkForwardLeanRad;
  final double crouchScaleX;
  final double crouchScaleY;
  final double airStretchScaleX;
  final double airStretchScaleY;
  final double landSquashScaleX;
  final double landSquashScaleY;

  final double springStiffness;
  final double springDamping;
  final double angleSpringStiffness;
  final double angleSpringDamping;

  final double fallGravity;
  final double fallAngularAccel;

  final double hatPopVx;
  final double hatPopVy;
  final double hatGravity;
  final double hatSpinRadPerSec;
  final double hatBounceRestitution;

  final int maxDustPuffs;
  final double dustLifetime;
  final double teleportShimmerLifetime;
  final double maxStepDt;

  final double playTapFraction;
  final List<double> pushImpactFractions;

  double computeCatHeight(double screenWidth) {
    final raw = screenWidth * screenWidthRatio;
    return math.max(minCatHeight, math.min(maxCatHeight, raw));
  }

  double computeCatRenderWidth(double catHeight) => catHeight * catAspectRatio;

  double computeCatBodyWidth(double catHeight) => catHeight * catBodyWidthRatio;

  GingerCatConfig copyWithHitTimings({
    double? playTapFraction,
    List<double>? pushImpactFractions,
  }) {
    return GingerCatConfig(
      peekDuration: peekDuration,
      jumpInDuration: jumpInDuration,
      lookDuration: lookDuration,
      approachDuration: approachDuration,
      sniffDuration: sniffDuration,
      playMinDuration: playMinDuration,
      playMaxDuration: playMaxDuration,
      hopOverDuration: hopOverDuration,
      pushDuration: pushDuration,
      fallDuration: fallDuration,
      exitDuration: exitDuration,
      teleportDuration: teleportDuration,
      restMinDuration: restMinDuration,
      restMaxDuration: restMaxDuration,
      minCatHeight: minCatHeight,
      maxCatHeight: maxCatHeight,
      screenWidthRatio: screenWidthRatio,
      catAspectRatio: catAspectRatio,
      catBodyWidthRatio: catBodyWidthRatio,
      horizontalMargins: horizontalMargins,
      jumpInHeight: jumpInHeight,
      hopOverClearance: hopOverClearance,
      exitJumpHeight: exitJumpHeight,
      walkCycleHz: walkCycleHz,
      walkBobAmplitude: walkBobAmplitude,
      walkForwardLeanRad: walkForwardLeanRad,
      crouchScaleX: crouchScaleX,
      crouchScaleY: crouchScaleY,
      airStretchScaleX: airStretchScaleX,
      airStretchScaleY: airStretchScaleY,
      landSquashScaleX: landSquashScaleX,
      landSquashScaleY: landSquashScaleY,
      springStiffness: springStiffness,
      springDamping: springDamping,
      angleSpringStiffness: angleSpringStiffness,
      angleSpringDamping: angleSpringDamping,
      fallGravity: fallGravity,
      fallAngularAccel: fallAngularAccel,
      hatPopVx: hatPopVx,
      hatPopVy: hatPopVy,
      hatGravity: hatGravity,
      hatSpinRadPerSec: hatSpinRadPerSec,
      hatBounceRestitution: hatBounceRestitution,
      maxDustPuffs: maxDustPuffs,
      dustLifetime: dustLifetime,
      teleportShimmerLifetime: teleportShimmerLifetime,
      maxStepDt: maxStepDt,
      playTapFraction: playTapFraction ?? this.playTapFraction,
      pushImpactFractions: pushImpactFractions ?? this.pushImpactFractions,
    );
  }
}
