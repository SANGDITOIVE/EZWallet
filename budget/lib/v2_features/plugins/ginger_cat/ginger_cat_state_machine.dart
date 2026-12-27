import 'dart:math' as math;

import 'package:budget/v2_features/plugins/ginger_cat/ginger_cat_config.dart';
import 'package:flutter/foundation.dart';

enum GingerCatPhase {
  peek,
  jumpIn,
  look,
  approach,
  sniff,
  play,
  hopOver,
  push,
  fall,
  exit,
  teleport,
  rest,
}

extension GingerCatPhaseLabel on GingerCatPhase {
  String get shortLabel {
    switch (this) {
      case GingerCatPhase.peek:
        return 'PEEK';
      case GingerCatPhase.jumpIn:
        return 'JUMP_IN';
      case GingerCatPhase.look:
        return 'LOOK';
      case GingerCatPhase.approach:
        return 'APPROACH';
      case GingerCatPhase.sniff:
        return 'SNIFF';
      case GingerCatPhase.play:
        return 'PLAY';
      case GingerCatPhase.hopOver:
        return 'HOP_OVER';
      case GingerCatPhase.push:
        return 'PUSH';
      case GingerCatPhase.fall:
        return 'FALL';
      case GingerCatPhase.exit:
        return 'EXIT';
      case GingerCatPhase.teleport:
        return 'TELEPORT';
      case GingerCatPhase.rest:
        return 'REST';
    }
  }
}

enum GingerCatPose {
  sitFront,
  walkA,
  push,
  sniff,
  pawPlay,
  jump,
}

extension GingerCatPoseAsset on GingerCatPose {
  String get stem {
    switch (this) {
      case GingerCatPose.sitFront:
        return 'sit_front';
      case GingerCatPose.walkA:
        return 'walk_a';
      case GingerCatPose.push:
        return 'push';
      case GingerCatPose.sniff:
        return 'sniff';
      case GingerCatPose.pawPlay:
        return 'paw_play';
      case GingerCatPose.jump:
        return 'jump';
    }
  }

  String get fileName => '$stem.png';
}

@immutable
class GingerCatStageMetrics {
  const GingerCatStageMetrics({
    required this.availableWidth,
    required this.stageHeight,
    required this.textWidth,
    required this.textHeight,
    required this.textOriginX,
    required this.baselineY,
    required this.catHeight,
    required this.catBodyWidth,
    required this.catRenderWidth,
    required this.hasFestiveHat,
    required this.isTablet,
  });

  final double availableWidth;
  final double stageHeight;
  final double textWidth;
  final double textHeight;
  final double textOriginX;
  final double baselineY;
  final double catHeight;
  final double catBodyWidth;
  final double catRenderWidth;
  final bool hasFestiveHat;
  final bool isTablet;

  /// Mandatory Phase 2 geometry invariant:
  /// Full 12-state script ONLY runs when `textWidth + 2 * catBodyWidth + margins <= availableWidth`.
  bool canRunFullScript(GingerCatConfig config) {
    return textWidth + (2.0 * catBodyWidth) + config.horizontalMargins <=
        availableWidth;
  }

  double get maxSafeRightShift =>
      math.max(0.0, availableWidth - textOriginX - textWidth - 8.0);
}

@immutable
class GingerCatDustPuff {
  const GingerCatDustPuff({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.age,
    required this.lifetime,
    required this.baseRadius,
  });

  final double x;
  final double y;
  final double vx;
  final double vy;
  final double age;
  final double lifetime;
  final double baseRadius;

  double get progress => (age / lifetime).clamp(0.0, 1.0);
  double get radius => baseRadius * (0.7 + progress * 1.15);
  double get opacity => (1.0 - progress) * 0.42;
}

@immutable
class GingerCatFrameSnapshot {
  const GingerCatFrameSnapshot({
    required this.phase,
    required this.pose,
    required this.isFullScript,
    required this.phaseProgress,
    required this.catVisible,
    required this.catCenterX,
    required this.catGroundOffsetY,
    required this.catFacingRight,
    required this.catAngle,
    required this.catScaleX,
    required this.catScaleY,
    required this.catOpacity,
    required this.clipBelowBaseline,
    required this.textOffsetX,
    required this.textOffsetY,
    required this.textAngle,
    required this.textScale,
    required this.textOpacity,
    required this.textPivotRight,
    required this.hatDetached,
    required this.hatX,
    required this.hatY,
    required this.hatAngle,
    required this.hatOpacity,
    required this.hatScale,
    required this.dustPuffs,
    required this.teleportShimmerProgress,
    required this.completedLoops,
    required this.playTapCount,
  });

  final GingerCatPhase phase;
  final GingerCatPose pose;
  final bool isFullScript;
  final double phaseProgress;

  // Cat transforms (bottom-center paws anchored at `(catCenterX, baselineY + catGroundOffsetY)`)
  final bool catVisible;
  final double catCenterX;
  final double catGroundOffsetY; // <= 0 in air, > 0 while peeking below baseline
  final bool catFacingRight;
  final double catAngle;
  final double catScaleX;
  final double catScaleY;
  final double catOpacity;
  final bool clipBelowBaseline;

  // Greeting transforms
  final double textOffsetX;
  final double textOffsetY;
  final double textAngle;
  final double textScale;
  final double textOpacity;
  final bool textPivotRight;

  // Festive Hat transforms (when detached, positioned in stage coordinates)
  final bool hatDetached;
  final double hatX;
  final double hatY;
  final double hatAngle;
  final double hatOpacity;
  final double hatScale;

  // Micro-effects
  final List<GingerCatDustPuff> dustPuffs;
  final double teleportShimmerProgress; // 0 = hidden, (0..1] = active

  // Diagnostics for tests / debug overlay
  final int completedLoops;
  final int playTapCount;
}

class _PlayTapEvent {
  _PlayTapEvent({
    required this.time,
    required this.deltaTargetX,
    required this.angleImpulse,
    required this.tiltedHeadAfter,
  });

  final double time;
  final double deltaTargetX;
  final double angleImpulse;
  final bool tiltedHeadAfter;
  bool fired = false;
}

/// Pure-Dart deterministic physics & 12-state animation engine for Mèo GINGER.
class GingerCatStateMachine {
  GingerCatStateMachine({
    required GingerCatStageMetrics metrics,
    this.config = const GingerCatConfig(),
    math.Random? random,
  })  : _metrics = metrics,
        _rng = random ?? math.Random() {
    reset();
  }

  final GingerCatConfig config;
  final math.Random _rng;
  GingerCatStageMetrics _metrics;

  GingerCatStageMetrics get metrics => _metrics;
  bool get isFullScript => _metrics.canRunFullScript(config);

  // Core state
  GingerCatPhase _phase = GingerCatPhase.peek;
  double _phaseTime = 0.0;
  double _phaseDuration = 1.5;
  int _completedLoops = 0;

  // Cat kinematics
  bool _catVisible = true;
  double _catX = 0.0;
  double _catY = 0.0;
  double _catStartX = 0.0;
  double _catEndX = 0.0;
  bool _catFacingRight = false;
  double _catAngle = 0.0;
  double _catScaleX = 1.0;
  double _catScaleY = 1.0;
  double _catOpacity = 1.0;
  bool _clipBelowBaseline = true;
  GingerCatPose _pose = GingerCatPose.sitFront;
  double _walkClock = 0.0;

  // Greeting spring-mass physics
  double _textOffsetX = 0.0;
  double _textVx = 0.0;
  double _textTargetX = 0.0;
  double _textOffsetY = 0.0;
  double _textVy = 0.0;
  double _textAngle = 0.0;
  double _textAngularVel = 0.0;
  double _textScale = 1.0;
  double _textOpacity = 1.0;
  bool _textPivotRight = false;

  // Festive Hat physics
  bool _hatDetached = false;
  double _hatX = 0.0;
  double _hatY = 0.0;
  double _hatVx = 0.0;
  double _hatVy = 0.0;
  double _hatAngle = -0.24;
  double _hatAngularVel = 0.0;
  double _hatOpacity = 1.0;
  double _hatScale = 1.0;
  bool _hatOnGround = false;

  // PLAY schedule
  List<_PlayTapEvent> _playEvents = <_PlayTapEvent>[];
  int _playTapsFired = 0;
  double _playTapAnimTimer = 0.0;
  double _playHeadTiltTimer = 0.0;
  bool _playIsTiltingRight = true;

  // PUSH impact tracking
  final List<bool> _pushImpactsFired = <bool>[false, false, false];
  bool _pushHatContacted = false;
  double _pushRecoilImpulse = 0.0;

  // Micro-effects
  final List<GingerCatDustPuff> _dustPuffs = <GingerCatDustPuff>[];
  double _shimmerAge = -1.0;
  bool _landDustSpawned = false;

  void updateMetrics(GingerCatStageMetrics nextMetrics, {bool resetState = false}) {
    _metrics = nextMetrics;
    if (resetState) {
      reset();
    }
  }

  GingerCatPhase get currentPhase => _phase;
  int get completedLoops => _completedLoops;

  void reset({GingerCatPhase startPhase = GingerCatPhase.peek}) {
    _completedLoops = 0;
    _dustPuffs.clear();
    _shimmerAge = -1.0;
    _resetGreetingAndHat();
    _enterPhase(startPhase, setupEntryState: true);
  }

  void jumpToPhase(GingerCatPhase phase) {
    _dustPuffs.clear();
    _shimmerAge = -1.0;
    if (!isFullScript &&
        (phase == GingerCatPhase.hopOver ||
            phase == GingerCatPhase.push ||
            phase == GingerCatPhase.fall ||
            phase == GingerCatPhase.teleport)) {
      _enterPhase(GingerCatPhase.exit, setupEntryState: true);
      return;
    }
    _enterPhase(phase, setupEntryState: true);
  }

  /// Returns a completely calm sitting-cat frame for OS Reduce Motion mode.
  GingerCatFrameSnapshot staticSnapshot() {
    final double rightStandX = _defaultRightStandX();
    return GingerCatFrameSnapshot(
      phase: GingerCatPhase.look,
      pose: GingerCatPose.sitFront,
      isFullScript: isFullScript,
      phaseProgress: 0.0,
      catVisible: true,
      catCenterX: rightStandX,
      catGroundOffsetY: 0.0,
      catFacingRight: true,
      catAngle: 0.0,
      catScaleX: 1.0,
      catScaleY: 1.0,
      catOpacity: 1.0,
      clipBelowBaseline: false,
      textOffsetX: 0.0,
      textOffsetY: 0.0,
      textAngle: 0.0,
      textScale: 1.0,
      textOpacity: 1.0,
      textPivotRight: false,
      hatDetached: false,
      hatX: 0.0,
      hatY: 0.0,
      hatAngle: -0.24,
      hatOpacity: 1.0,
      hatScale: 1.0,
      dustPuffs: const <GingerCatDustPuff>[],
      teleportShimmerProgress: 0.0,
      completedLoops: _completedLoops,
      playTapCount: 0,
    );
  }

  GingerCatFrameSnapshot get snapshot {
    final double progress = _phaseDuration <= 0
        ? 1.0
        : (_phaseTime / _phaseDuration).clamp(0.0, 1.0);
    final double shimmerProgress = _shimmerAge < 0
        ? 0.0
        : (_shimmerAge / config.teleportShimmerLifetime).clamp(0.0, 1.0);
    return GingerCatFrameSnapshot(
      phase: _phase,
      pose: _pose,
      isFullScript: isFullScript,
      phaseProgress: progress,
      catVisible: _catVisible,
      catCenterX: _catX,
      catGroundOffsetY: _catY,
      catFacingRight: _catFacingRight,
      catAngle: _catAngle,
      catScaleX: _catScaleX,
      catScaleY: _catScaleY,
      catOpacity: _catOpacity,
      clipBelowBaseline: _clipBelowBaseline,
      textOffsetX: _textOffsetX,
      textOffsetY: _textOffsetY,
      textAngle: _textAngle,
      textScale: _textScale,
      textOpacity: _textOpacity,
      textPivotRight: _textPivotRight,
      hatDetached: _hatDetached,
      hatX: _hatX,
      hatY: _hatY,
      hatAngle: _hatAngle,
      hatOpacity: _hatOpacity,
      hatScale: _hatScale,
      dustPuffs: List<GingerCatDustPuff>.unmodifiable(_dustPuffs),
      teleportShimmerProgress: shimmerProgress,
      completedLoops: _completedLoops,
      playTapCount: _playTapsFired,
    );
  }

  void _resetGreetingAndHat() {
    _textOffsetX = 0.0;
    _textVx = 0.0;
    _textTargetX = 0.0;
    _textOffsetY = 0.0;
    _textVy = 0.0;
    _textAngle = 0.0;
    _textAngularVel = 0.0;
    _textScale = 1.0;
    _textOpacity = 1.0;
    _textPivotRight = false;

    _hatDetached = false;
    _hatX = _metrics.textOriginX - 7.0;
    _hatY = _metrics.baselineY - _metrics.textHeight - 16.6;
    _hatVx = 0.0;
    _hatVy = 0.0;
    _hatAngle = -0.24;
    _hatAngularVel = 0.0;
    _hatOpacity = 1.0;
    _hatScale = 1.0;
    _hatOnGround = false;
  }

  double _defaultPeekX() {
    final double preferred = _metrics.availableWidth - _metrics.catBodyWidth * 0.56;
    final double minRight = _metrics.textOriginX + _metrics.textWidth + _metrics.catBodyWidth * 0.48;
    return math.max(minRight, preferred).clamp(
      _metrics.catBodyWidth * 0.4,
      math.max(_metrics.catBodyWidth * 0.4, _metrics.availableWidth - _metrics.catBodyWidth * 0.35),
    );
  }

  double _defaultRightStandX() {
    final double ideal = _metrics.availableWidth - _metrics.catBodyWidth * 0.72;
    final double afterText = _metrics.textOriginX + _metrics.textWidth + _metrics.catBodyWidth * 0.55;
    final double maxCenter = math.max(
      _metrics.catBodyWidth * 0.5,
      _metrics.availableWidth - _metrics.catBodyWidth * 0.42,
    );
    return math.min(maxCenter, math.max(ideal, afterText));
  }

  double _sniffStandX() {
    final double edgeRight = _metrics.textOriginX + _textTargetX + _metrics.textWidth;
    final double desired = edgeRight + _metrics.catBodyWidth * 0.50;
    return desired.clamp(
      _metrics.catBodyWidth * 0.38,
      math.max(_metrics.catBodyWidth * 0.38, _metrics.availableWidth - _metrics.catBodyWidth * 0.28),
    );
  }

  double _leftPushStandX() {
    final double leftEdge = _metrics.textOriginX + _textOffsetX;
    return math.max(
      _metrics.catBodyWidth * 0.38,
      leftEdge - _metrics.catBodyWidth * 0.48,
    );
  }

  double _requiredRightShiftForFullScript() {
    final double desiredLeftGap = _metrics.catBodyWidth + 10.0;
    final double needed = desiredLeftGap - _metrics.textOriginX;
    final double maxShift = _metrics.maxSafeRightShift;
    return math.max(0.0, math.min(maxShift, needed));
  }

  void _spawnDustBurst(double x, double y, {int count = 4, double dirBias = 0.0}) {
    for (int i = 0; i < count; i++) {
      if (_dustPuffs.length >= config.maxDustPuffs) {
        _dustPuffs.removeAt(0);
      }
      final double spread = (_rng.nextDouble() - 0.5) * 46.0 + dirBias;
      final double lift = -14.0 - _rng.nextDouble() * 24.0;
      _dustPuffs.add(
        GingerCatDustPuff(
          x: x + (_rng.nextDouble() - 0.5) * 18.0,
          y: y - 2.0,
          vx: spread,
          vy: lift,
          age: 0.0,
          lifetime: config.dustLifetime * (0.8 + _rng.nextDouble() * 0.35),
          baseRadius: 2.0 + _rng.nextDouble() * 2.4,
        ),
      );
    }
  }

  void _buildPlaySchedule() {
    _playEvents = <_PlayTapEvent>[];
    _playTapsFired = 0;
    _playTapAnimTimer = 0.0;
    _playHeadTiltTimer = 0.0;

    final int tapCount = 3 + _rng.nextInt(3); // 3..5 taps
    final double span = _phaseDuration * 0.80;
    final double startOffset = _phaseDuration * 0.10;
    final double stepGap = span / tapCount;

    final double totalGoalShift = isFullScript
        ? _requiredRightShiftForFullScript()
        : math.min(18.0, _metrics.maxSafeRightShift * 0.55);

    double accumulated = 0.0;
    for (int i = 0; i < tapCount; i++) {
      final double jitter = (_rng.nextDouble() - 0.5) * (stepGap * 0.28);
      final double t = (startOffset + i * stepGap + jitter)
          .clamp(0.35, _phaseDuration - 0.45);
      double delta;
      if (isFullScript) {
        if (i == tapCount - 1) {
          delta = totalGoalShift - accumulated;
        } else {
          // Occasional tiny pullback on middle taps for playful personality,
          // net rightward drift always hits totalGoalShift by the last tap.
          final bool playfulBack = i == 1 && tapCount >= 4 && _rng.nextDouble() < 0.45;
          if (playfulBack) {
            delta = -math.min(12.0, accumulated * 0.35);
          } else {
            final double remaining = totalGoalShift - accumulated;
            final int slotsLeft = tapCount - i;
            delta = (remaining / slotsLeft) * (0.85 + _rng.nextDouble() * 0.45);
          }
        }
        accumulated += delta;
      } else {
        // Shortened script: playful in-place nudges that stay safely on screen.
        delta = (i.isEven ? 1.0 : -1.0) * (6.0 + _rng.nextDouble() * 8.0);
        if (i == tapCount - 1) {
          delta = -accumulated; // settle back near home spot
        }
        accumulated += delta;
      }

      final double angleDir = i.isEven ? 1.0 : -0.65;
      _playEvents.add(
        _PlayTapEvent(
          time: t,
          deltaTargetX: delta,
          angleImpulse: angleDir * (1.2 + _rng.nextDouble() * 1.4),
          tiltedHeadAfter: i == 1 || _rng.nextDouble() < 0.4,
        ),
      );
    }
    _playEvents.sort((a, b) => a.time.compareTo(b.time));
  }

  void _enterPhase(GingerCatPhase next, {bool setupEntryState = false}) {
    _phase = next;
    _phaseTime = 0.0;
    _landDustSpawned = false;
    _catAngle = 0.0;
    _catScaleX = 1.0;
    _catScaleY = 1.0;
    _catOpacity = 1.0;
    _clipBelowBaseline = false;

    switch (next) {
      case GingerCatPhase.peek:
        _resetGreetingAndHat();
        _phaseDuration = config.peekDuration;
        _catVisible = true;
        _catX = _defaultPeekX();
        _catY = _metrics.catHeight * 0.92;
        _catFacingRight = true;
        _clipBelowBaseline = true;
        _pose = GingerCatPose.sitFront;
        break;

      case GingerCatPhase.jumpIn:
        if (setupEntryState) _resetGreetingAndHat();
        _phaseDuration = config.jumpInDuration;
        _catVisible = true;
        _catStartX = _defaultPeekX();
        _catEndX = _defaultRightStandX();
        _catX = _catStartX;
        _catY = 0.0;
        _catFacingRight = _catEndX >= _catStartX;
        _pose = GingerCatPose.jump;
        break;

      case GingerCatPhase.look:
        if (setupEntryState) _resetGreetingAndHat();
        _phaseDuration = config.lookDuration;
        _catVisible = true;
        _catX = _defaultRightStandX();
        _catY = 0.0;
        _catFacingRight = true;
        _pose = GingerCatPose.sitFront;
        break;

      case GingerCatPhase.approach:
        if (setupEntryState) _resetGreetingAndHat();
        _phaseDuration = config.approachDuration;
        _catVisible = true;
        _catStartX = setupEntryState ? _defaultRightStandX() : _catX;
        _catEndX = _sniffStandX();
        _catFacingRight = _catEndX >= _catStartX;
        _walkClock = 0.0;
        _pose = GingerCatPose.walkA;
        break;

      case GingerCatPhase.sniff:
        if (setupEntryState) _resetGreetingAndHat();
        _phaseDuration = config.sniffDuration;
        _catVisible = true;
        _catX = _sniffStandX();
        _catY = 0.0;
        _catFacingRight = false; // face LEFT toward greeting
        _pose = GingerCatPose.sniff;
        break;

      case GingerCatPhase.play:
        if (setupEntryState) {
          _resetGreetingAndHat();
          _catX = _sniffStandX();
        }
        _phaseDuration = config.playMinDuration +
            _rng.nextDouble() * (config.playMaxDuration - config.playMinDuration);
        _catVisible = true;
        _catY = 0.0;
        _catFacingRight = false; // paw left toward greeting
        _pose = GingerCatPose.pawPlay;
        _buildPlaySchedule();
        break;

      case GingerCatPhase.hopOver:
        if (setupEntryState) {
          _resetGreetingAndHat();
          final shift = _requiredRightShiftForFullScript();
          _textOffsetX = shift;
          _textTargetX = shift;
          _catX = _sniffStandX();
          if (_metrics.hasFestiveHat) {
            _detachHatOnGround();
          }
        }
        _phaseDuration = config.hopOverDuration;
        _catVisible = true;
        _catStartX = _catX;
        _catEndX = _leftPushStandX();
        _catY = 0.0;
        _catFacingRight = false; // jumping LEFT over greeting
        _pose = GingerCatPose.jump;
        break;

      case GingerCatPhase.push:
        if (setupEntryState) {
          _resetGreetingAndHat();
          final shift = _requiredRightShiftForFullScript();
          _textOffsetX = shift;
          _textTargetX = shift;
          if (_metrics.hasFestiveHat) {
            _detachHatOnGround();
          }
        }
        _phaseDuration = config.pushDuration;
        _catVisible = true;
        _catX = _leftPushStandX();
        _catY = 0.0;
        _catFacingRight = true; // push RIGHT
        _pose = GingerCatPose.push;
        for (int i = 0; i < _pushImpactsFired.length; i++) {
          _pushImpactsFired[i] = false;
        }
        _pushHatContacted = false;
        _pushRecoilImpulse = 0.0;
        break;

      case GingerCatPhase.fall:
        if (setupEntryState) {
          _resetGreetingAndHat();
          final cliffX = _metrics.availableWidth - _metrics.textOriginX - _metrics.textWidth * 0.36;
          _textOffsetX = cliffX;
          _textTargetX = cliffX;
          _catX = _leftPushStandX();
          if (_metrics.hasFestiveHat) {
            _detachHatOnGround();
            _hatX = _metrics.availableWidth - 16.0;
          }
        }
        _phaseDuration = config.fallDuration;
        _catVisible = true;
        _catY = 0.0;
        _catFacingRight = true;
        _textPivotRight = true;
        _textVy = 40.0;
        _textAngularVel = 0.9;
        _pose = GingerCatPose.sitFront;
        if (_hatDetached) {
          _hatVx = 120.0;
          _hatVy = -45.0;
          _hatAngularVel = 5.4;
          _hatOnGround = false;
        }
        break;

      case GingerCatPhase.exit:
        if (setupEntryState) {
          _catX = _defaultRightStandX();
          if (isFullScript) {
            _textOpacity = 0.0;
          } else {
            _resetGreetingAndHat();
          }
        }
        _phaseDuration = config.exitDuration;
        _catVisible = true;
        _catStartX = _catX;
        _catEndX = _metrics.availableWidth + _metrics.catRenderWidth * 0.65;
        _catY = 0.0;
        _catFacingRight = true;
        _pose = GingerCatPose.jump;
        break;

      case GingerCatPhase.teleport:
        _phaseDuration = config.teleportDuration;
        _catVisible = false;
        _textOffsetX = 0.0;
        _textVx = 0.0;
        _textTargetX = 0.0;
        _textOffsetY = 0.0;
        _textVy = 0.0;
        _textAngle = 0.0;
        _textAngularVel = 0.0;
        _textPivotRight = false;
        _textScale = 0.72;
        _textOpacity = 0.0;
        _hatDetached = false;
        _hatOnGround = false;
        _hatAngle = -0.24;
        _hatOpacity = 0.0;
        _hatScale = 0.72;
        _shimmerAge = 0.0;
        break;

      case GingerCatPhase.rest:
        _resetGreetingAndHat();
        _catVisible = false;
        _phaseDuration = config.restMinDuration +
            _rng.nextDouble() * (config.restMaxDuration - config.restMinDuration);
        break;
    }
  }

  void _detachHatOnGround() {
    _hatDetached = true;
    _hatOnGround = true;
    final double groundY = _metrics.baselineY - 11.0;
    final double textRight = _metrics.textOriginX + _textTargetX + _metrics.textWidth;
    _hatX = (textRight + 16.0).clamp(
      _metrics.textOriginX + 20.0,
      math.max(_metrics.textOriginX + 20.0, _metrics.availableWidth - 18.0),
    );
    _hatY = groundY;
    _hatAngle = 0.35;
    _hatVx = 0.0;
    _hatVy = 0.0;
    _hatAngularVel = 0.0;
    _hatOpacity = 1.0;
    _hatScale = 1.0;
  }

  void _triggerHatPop() {
    if (!_metrics.hasFestiveHat || _hatDetached) return;
    _hatDetached = true;
    _hatOnGround = false;
    _hatX = _metrics.textOriginX + _textOffsetX - 7.0;
    _hatY = _metrics.baselineY - _metrics.textHeight - 16.6;
    _hatVx = config.hatPopVx;
    _hatVy = config.hatPopVy;
    _hatAngularVel = config.hatSpinRadPerSec;
    _hatOpacity = 1.0;
    _hatScale = 1.0;
  }

  void step(double rawDtSeconds) {
    if (rawDtSeconds <= 0) return;
    final double dt = rawDtSeconds.clamp(0.0, config.maxStepDt);
    _phaseTime += dt;

    // Update dust puffs (always bounded & short-lived)
    for (int i = _dustPuffs.length - 1; i >= 0; i--) {
      final p = _dustPuffs[i];
      final nextAge = p.age + dt;
      if (nextAge >= p.lifetime) {
        _dustPuffs.removeAt(i);
      } else {
        _dustPuffs[i] = GingerCatDustPuff(
          x: p.x + p.vx * dt,
          y: p.y + p.vy * dt,
          vx: p.vx * (1.0 - 2.5 * dt),
          vy: p.vy + 42.0 * dt,
          age: nextAge,
          lifetime: p.lifetime,
          baseRadius: p.baseRadius,
        );
      }
    }

    if (_shimmerAge >= 0.0) {
      _shimmerAge += dt;
      if (_shimmerAge >= config.teleportShimmerLifetime) {
        _shimmerAge = -1.0;
      }
    }

    // Update detached hat physics independently of cat pose
    _stepDetachedHat(dt);

    // Update greeting spring physics unless in FALL/TELEPORT/REST
    if (_phase != GingerCatPhase.fall &&
        _phase != GingerCatPhase.teleport &&
        _phase != GingerCatPhase.rest) {
      final double ax =
          (config.springStiffness * (_textTargetX - _textOffsetX)) -
              (config.springDamping * _textVx);
      _textVx += ax * dt;
      _textOffsetX += _textVx * dt;

      final double aa =
          (config.angleSpringStiffness * (0.0 - _textAngle)) -
              (config.angleSpringDamping * _textAngularVel);
      _textAngularVel += aa * dt;
      _textAngle += _textAngularVel * dt;
    }

    // Phase-specific motion
    final double t = _phaseDuration <= 0
        ? 1.0
        : (_phaseTime / _phaseDuration).clamp(0.0, 1.0);

    switch (_phase) {
      case GingerCatPhase.peek:
        final eased = _easeOutBack(t);
        _catY = _metrics.catHeight * (0.92 * (1.0 - eased) + 0.14 * eased);
        _catScaleX = 1.0 + math.sin(t * math.pi) * 0.04;
        _catScaleY = 1.0 - math.sin(t * math.pi) * 0.04;
        _catAngle = math.sin(t * math.pi * 2.0) * 0.03;
        _pose = GingerCatPose.sitFront;
        if (_phaseTime >= _phaseDuration) _enterPhase(GingerCatPhase.jumpIn);
        break;

      case GingerCatPhase.jumpIn:
        _stepParabolicJump(
          t: t,
          peakHeight: config.jumpInHeight,
          anticipateFrac: 0.18,
          landFrac: 0.80,
          startY: _metrics.catHeight * 0.18,
        );
        if (_phaseTime >= _phaseDuration) _enterPhase(GingerCatPhase.look);
        break;

      case GingerCatPhase.look:
        _pose = GingerCatPose.sitFront;
        _catY = 0.0;
        // Subtle attentive breathing & tiny head tilt look-left/look-right
        final double breath = math.sin(t * math.pi * 2.0);
        _catScaleX = 1.0 + breath * 0.018;
        _catScaleY = 1.0 - breath * 0.018;
        _catAngle = math.sin(t * math.pi * 2.0) * 0.045;
        if (_phaseTime >= _phaseDuration) _enterPhase(GingerCatPhase.approach);
        break;

      case GingerCatPhase.approach:
        _walkClock += dt;
        final double eased = _easeInOutCubic(t);
        _catX = _lerp(_catStartX, _catEndX, eased);
        _catFacingRight = _catEndX >= _catStartX;
        final double stepWave = math.sin(_walkClock * config.walkCycleHz * math.pi);
        _catY = -stepWave.abs() * config.walkBobAmplitude;
        _catAngle = (_catFacingRight ? 1.0 : -1.0) *
            (config.walkForwardLeanRad + stepWave * 0.02);
        _catScaleX = 1.0 + stepWave.abs() * 0.025;
        _catScaleY = 1.0 - stepWave.abs() * 0.025;
        _pose = (((_walkClock * config.walkCycleHz).floor()) % 2 == 0)
            ? GingerCatPose.walkA
            : GingerCatPose.push;
        if (_phaseTime >= _phaseDuration) _enterPhase(GingerCatPhase.sniff);
        break;

      case GingerCatPhase.sniff:
        _pose = GingerCatPose.sniff;
        _catFacingRight = false;
        final double sniffBob = math.sin(t * math.pi * 6.0);
        _catY = 0.0;
        _catScaleX = 1.0 + sniffBob * 0.032;
        _catScaleY = 1.0 - sniffBob * 0.028;
        _catAngle = -0.025 + sniffBob * 0.028;
        if (_phaseTime >= _phaseDuration) _enterPhase(GingerCatPhase.play);
        break;

      case GingerCatPhase.play:
        _stepPlay(dt);
        if (_phaseTime >= _phaseDuration) {
          _enterPhase(
            isFullScript ? GingerCatPhase.hopOver : GingerCatPhase.exit,
          );
        }
        break;

      case GingerCatPhase.hopOver:
        final double clearance = _metrics.textHeight + config.hopOverClearance;
        _stepParabolicJump(
          t: t,
          peakHeight: math.max(config.jumpInHeight, clearance),
          anticipateFrac: 0.16,
          landFrac: 0.84,
          startY: 0.0,
        );
        if (_phaseTime >= _phaseDuration) {
          _catFacingRight = true;
          _enterPhase(GingerCatPhase.push);
        }
        break;

      case GingerCatPhase.push:
        _stepPush(dt, t);
        if (_phaseTime >= _phaseDuration) _enterPhase(GingerCatPhase.fall);
        break;

      case GingerCatPhase.fall:
        _stepFall(dt, t);
        if (_phaseTime >= _phaseDuration) _enterPhase(GingerCatPhase.exit);
        break;

      case GingerCatPhase.exit:
        _stepExit(t);
        if (_phaseTime >= _phaseDuration) {
          if (isFullScript) {
            _enterPhase(GingerCatPhase.teleport);
          } else {
            _completedLoops++;
            _enterPhase(GingerCatPhase.rest);
          }
        }
        break;

      case GingerCatPhase.teleport:
        final double pop = _easeOutBack(t);
        _textScale = _lerp(0.72, 1.0, pop);
        _textOpacity = (t * 1.45).clamp(0.0, 1.0);
        if (_metrics.hasFestiveHat) {
          _hatScale = _textScale;
          _hatOpacity = _textOpacity;
        }
        if (_phaseTime >= _phaseDuration) {
          _completedLoops++;
          _enterPhase(GingerCatPhase.rest);
        }
        break;

      case GingerCatPhase.rest:
        if (_phaseTime >= _phaseDuration) {
          _enterPhase(GingerCatPhase.peek);
        }
        break;
    }
  }

  void _stepParabolicJump({
    required double t,
    required double peakHeight,
    required double anticipateFrac,
    required double landFrac,
    required double startY,
  }) {
    _catFacingRight = _catEndX >= _catStartX;
    if (t < anticipateFrac) {
      final double p = (t / anticipateFrac).clamp(0.0, 1.0);
      _pose = GingerCatPose.walkA;
      _catX = _catStartX;
      _catY = startY * (1.0 - p);
      _catScaleX = _lerp(1.0, config.crouchScaleX, p);
      _catScaleY = _lerp(1.0, config.crouchScaleY, p);
      _catAngle = (_catFacingRight ? 1.0 : -1.0) * 0.06 * p;
      return;
    }
    if (t < landFrac) {
      final double p = ((t - anticipateFrac) / (landFrac - anticipateFrac)).clamp(0.0, 1.0);
      final double arc = 4.0 * p * (1.0 - p);
      _pose = GingerCatPose.jump;
      _catX = _lerp(_catStartX, _catEndX, _easeInOutSine(p));
      _catY = -arc * peakHeight;
      final double pitch = (0.5 - p) * -0.26 * (_catFacingRight ? 1.0 : -1.0);
      _catAngle = pitch;
      _catScaleX = config.airStretchScaleX;
      _catScaleY = config.airStretchScaleY;
      return;
    }
    // Landing squash & settle + tiny dust burst once
    if (!_landDustSpawned) {
      _landDustSpawned = true;
      _spawnDustBurst(_catEndX, _metrics.baselineY, count: 4);
    }
    final double p = ((t - landFrac) / (1.0 - landFrac)).clamp(0.0, 1.0);
    final double settle = 1.0 - _easeOutCubic(p);
    _pose = GingerCatPose.walkA;
    _catX = _catEndX;
    _catY = 0.0;
    _catScaleX = _lerp(1.0, config.landSquashScaleX, settle);
    _catScaleY = _lerp(1.0, config.landSquashScaleY, settle);
    _catAngle = 0.0;
  }

  void _stepPlay(double dt) {
    // Fire scheduled paw taps
    for (final ev in _playEvents) {
      if (!ev.fired && _phaseTime >= ev.time) {
        ev.fired = true;
        _playTapsFired++;
        _playTapAnimTimer = 0.34;
        _textTargetX = (_textTargetX + ev.deltaTargetX)
            .clamp(0.0, _metrics.maxSafeRightShift);
        _textVx += ev.deltaTargetX * 5.8;
        _textAngularVel += ev.angleImpulse;
        if (ev.tiltedHeadAfter) {
          _playHeadTiltTimer = 0.58;
          _playIsTiltingRight = _playTapsFired.isEven;
        }
        // First paw tap knocks Festive Hat off!
        if (_playTapsFired == 1 && _metrics.hasFestiveHat) {
          _triggerHatPop();
        }
        _spawnDustBurst(
          _metrics.textOriginX + _textOffsetX + _metrics.textWidth,
          _metrics.baselineY,
          count: 3,
          dirBias: 18.0,
        );
      }
    }

    // Cat follows the greeting smoothly as it drifts right
    final double targetCatX = _sniffStandX();
    final double dx = targetCatX - _catX;
    if (dx.abs() > 1.0) {
      _catX += dx * (dt * 4.2).clamp(0.0, 1.0);
    }

    if (_playTapAnimTimer > 0.0) {
      _playTapAnimTimer = math.max(0.0, _playTapAnimTimer - dt);
      final double p = 1.0 - (_playTapAnimTimer / 0.34);
      final double lunge = math.sin(p * math.pi);
      _pose = GingerCatPose.pawPlay;
      _catFacingRight = false;
      _catScaleX = 1.0 + lunge * 0.06;
      _catScaleY = 1.0 - lunge * 0.05;
      _catAngle = -0.05 * lunge;
      _catY = 0.0;
    } else if (_playHeadTiltTimer > 0.0) {
      _playHeadTiltTimer = math.max(0.0, _playHeadTiltTimer - dt);
      final double p = 1.0 - (_playHeadTiltTimer / 0.58);
      final double tilt = math.sin(p * math.pi);
      _pose = GingerCatPose.sitFront;
      _catFacingRight = true;
      _catAngle = (_playIsTiltingRight ? 1.0 : -1.0) * 0.14 * tilt;
      _catScaleX = 1.0;
      _catScaleY = 1.0;
      _catY = 0.0;
    } else if (dx.abs() > 3.5) {
      _walkClock += dt;
      final double stepWave = math.sin(_walkClock * config.walkCycleHz * math.pi);
      _pose = GingerCatPose.walkA;
      _catFacingRight = dx >= 0;
      _catY = -stepWave.abs() * 2.0;
      _catAngle = (_catFacingRight ? 1.0 : -1.0) * 0.03;
      _catScaleX = 1.0;
      _catScaleY = 1.0;
    } else {
      _pose = GingerCatPose.pawPlay;
      _catFacingRight = false;
      final double idle = math.sin(_phaseTime * 2.4);
      _catScaleX = 1.0 + idle * 0.015;
      _catScaleY = 1.0 - idle * 0.015;
      _catAngle = idle * 0.015;
      _catY = 0.0;
    }
  }

  void _stepPush(double dt, double t) {
    final fractions = config.pushImpactFractions;
    final double cliffTargetX =
        _metrics.availableWidth - _metrics.textOriginX - _metrics.textWidth * 0.36;
    final double startPushX = math.max(_textTargetX, _requiredRightShiftForFullScript());

    _pose = GingerCatPose.push;
    _catFacingRight = true;

    for (int i = 0; i < fractions.length; i++) {
      if (i < _pushImpactsFired.length &&
          !_pushImpactsFired[i] &&
          t >= fractions[i]) {
        _pushImpactsFired[i] = true;
        _pushRecoilImpulse = 1.0;
        final bool isFinalPush = i == fractions.length - 1;
        final double pushDelta = isFinalPush
            ? math.max(18.0, cliffTargetX - _textTargetX)
            : (cliffTargetX - startPushX) * 0.16;
        _textTargetX = math.min(cliffTargetX, _textTargetX + pushDelta);
        _textVx += isFinalPush ? 290.0 : 120.0;
        _textAngularVel += isFinalPush ? 1.55 : 0.72;
        _spawnDustBurst(_catX - 18.0, _metrics.baselineY, count: 4, dirBias: -28.0);
      }
    }

    // Smoothly decay impact lunge & paw scrabble vibration
    _pushRecoilImpulse = math.max(0.0, _pushRecoilImpulse - dt * 4.5);
    final double scrabble = math.sin(_phaseTime * 34.0) * 1.4 * _pushRecoilImpulse;
    final double desiredCatX = _leftPushStandX() + (_pushRecoilImpulse * 8.0);
    _catX = _lerp(_catX, desiredCatX, (dt * 12.0).clamp(0.0, 1.0));
    _catY = -_pushRecoilImpulse.abs() * 2.0 + scrabble * 0.3;
    _catScaleX = 1.0 + _pushRecoilImpulse * 0.08;
    _catScaleY = 1.0 - _pushRecoilImpulse * 0.07;
    _catAngle = 0.065 * (0.4 + 0.6 * _pushRecoilImpulse);

    // If Festive Hat is resting on the ground to the right, greeting pushes it ahead!
    if (_hatDetached && _hatOnGround) {
      final double textRight = _metrics.textOriginX + _textOffsetX + _metrics.textWidth;
      if (textRight >= _hatX - 10.0) {
        _pushHatContacted = true;
      }
      if (_pushHatContacted) {
        _hatX = math.max(_hatX, textRight + 10.0);
        _hatAngle = (_hatAngle + dt * 2.6).clamp(-0.5, 1.1);
      }
    }
  }

  void _stepFall(double dt, double t) {
    _pose = GingerCatPose.sitFront;
    _catFacingRight = true;
    _catY = 0.0;
    _catScaleX = 1.0 + math.sin(t * math.pi) * 0.025;
    _catScaleY = 1.0 - math.sin(t * math.pi) * 0.025;
    _catAngle = 0.0;

    // Gravity + clockwise tip around right-edge pivot
    _textVy += config.fallGravity * dt;
    _textOffsetY += _textVy * dt;
    _textAngularVel += config.fallAngularAccel * dt;
    _textAngle += _textAngularVel * dt;
    _textOpacity = (1.0 - _easeInCubic(t)).clamp(0.0, 1.0);

    if (_hatDetached) {
      _hatOpacity = _textOpacity;
    }
  }

  void _stepExit(double t) {
    _catFacingRight = true;
    if (t < 0.16) {
      final double p = t / 0.16;
      _pose = GingerCatPose.walkA;
      _catX = _catStartX;
      _catY = 0.0;
      _catScaleX = _lerp(1.0, config.crouchScaleX, p);
      _catScaleY = _lerp(1.0, config.crouchScaleY, p);
      _catAngle = 0.07 * p;
      return;
    }
    final double p = ((t - 0.16) / 0.84).clamp(0.0, 1.0);
    _pose = GingerCatPose.jump;
    _catX = _lerp(_catStartX, _catEndX, _easeInCubic(p));
    _catY = -4.0 * p * (1.0 - p) * config.exitJumpHeight;
    _catAngle = (p - 0.35) * 0.32;
    _catScaleX = config.airStretchScaleX;
    _catScaleY = config.airStretchScaleY;
    _catOpacity = (1.0 - math.max(0.0, (p - 0.65) / 0.35)).clamp(0.0, 1.0);
  }

  void _stepDetachedHat(double dt) {
    if (!_hatDetached || _hatOnGround) return;
    _hatVy += config.hatGravity * dt;
    _hatX += _hatVx * dt;
    _hatY += _hatVy * dt;
    _hatAngle += _hatAngularVel * dt;

    final double groundY = _metrics.baselineY - 11.0;
    if (_phase != GingerCatPhase.fall && _hatY >= groundY) {
      _hatY = groundY;
      if (_hatVy.abs() > 75.0) {
        _hatVy = -_hatVy * config.hatBounceRestitution;
        _hatVx *= 0.62;
        _hatAngularVel *= 0.45;
        _spawnDustBurst(_hatX, _metrics.baselineY, count: 2);
      } else {
        _hatVy = 0.0;
        _hatVx = 0.0;
        _hatAngularVel = 0.0;
        _hatOnGround = true;
      }
    }
  }

  static double _lerp(double a, double b, double t) => a + (b - a) * t;
  static double _easeInCubic(double t) => t * t * t;
  static double _easeOutCubic(double t) {
    final inv = 1.0 - t;
    return 1.0 - inv * inv * inv;
  }

  static double _easeInOutCubic(double t) =>
      t < 0.5 ? 4.0 * t * t * t : 1.0 - math.pow(-2.0 * t + 2.0, 3) / 2.0;

  static double _easeInOutSine(double t) => -(math.cos(math.pi * t) - 1.0) / 2.0;

  static double _easeOutBack(double t) {
    const double c1 = 1.70158;
    const double c3 = c1 + 1.0;
    final double u = t - 1.0;
    return 1.0 + c3 * u * u * u + c1 * u * u;
  }
}
