import 'dart:convert';
import 'dart:ui';

import 'package:flutter/animation.dart';
import 'package:flutter/services.dart';

class SplashVisualAccent {
  final List<List<Color>>? cardGradients;
  final List<Color>? cardRimColors;
  final double cardRimWidth;
  final Color? frontCardGlowColor;
  final int? frontCardGlowIndex;
  final List<Color>? pocketGradient;
  final List<Color>? iconBgGradient;
  final bool lightSystemIcons;
  final BlendMode rainbowBlendMode;
  final double? rainbowMaxOpacity;

  const SplashVisualAccent({
    this.cardGradients,
    this.cardRimColors,
    this.cardRimWidth = 1.6,
    this.frontCardGlowColor,
    this.frontCardGlowIndex,
    this.pocketGradient,
    this.iconBgGradient,
    this.lightSystemIcons = false,
    this.rainbowBlendMode = BlendMode.screen,
    this.rainbowMaxOpacity,
  });
}

class SplashConfig {
  static const String assetPath = 'assets/config/splash.config.json';

  final int version;
  final int durationMs;
  final int fps;
  final int totalFrames;
  final double iconSizeRatio;
  final double iconMinPx;
  final double iconMaxPx;
  final int skipFadeMs;
  final int reducedMotionDurationMs;
  final SplashColorsConfig colors;
  final SplashGeometryConfig geometry;
  final List<SplashCardLayerConfig> cardLayers;
  final SplashTimingsConfig timings;
  final SplashVisualAccent? visualAccent;

  const SplashConfig({
    required this.version,
    required this.durationMs,
    required this.fps,
    required this.totalFrames,
    required this.iconSizeRatio,
    required this.iconMinPx,
    required this.iconMaxPx,
    required this.skipFadeMs,
    required this.reducedMotionDurationMs,
    required this.colors,
    required this.geometry,
    required this.cardLayers,
    required this.timings,
    this.visualAccent,
  });

  SplashConfig copyWith({
    SplashColorsConfig? colors,
    List<SplashCardLayerConfig>? cardLayers,
    SplashVisualAccent? visualAccent,
  }) {
    return SplashConfig(
      version: version,
      durationMs: durationMs,
      fps: fps,
      totalFrames: totalFrames,
      iconSizeRatio: iconSizeRatio,
      iconMinPx: iconMinPx,
      iconMaxPx: iconMaxPx,
      skipFadeMs: skipFadeMs,
      reducedMotionDurationMs: reducedMotionDurationMs,
      colors: colors ?? this.colors,
      geometry: geometry,
      cardLayers: cardLayers ?? this.cardLayers,
      timings: timings,
      visualAccent: visualAccent ?? this.visualAccent,
    );
  }

  static Future<SplashConfig> load({AssetBundle? bundle}) async {
    final source = await (bundle ?? rootBundle).loadString(assetPath);
    return SplashConfig.fromJsonString(source);
  }

  factory SplashConfig.fromJsonString(String source) {
    final decoded = jsonDecode(source);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('splash.config.json phải là JSON object.');
    }
    return SplashConfig.fromJson(decoded);
  }

  factory SplashConfig.fromJson(Map<String, dynamic> json) {
    final video = json['video'] as Map<String, dynamic>;
    final app = json['app'] as Map<String, dynamic>;
    final rawLayers = json['cardLayers'] as List<dynamic>;

    return SplashConfig(
      version: (json['version'] as num).toInt(),
      durationMs: (video['durationMs'] as num).toInt(),
      fps: (video['fps'] as num).toInt(),
      totalFrames: (video['durationInFrames'] as num).toInt(),
      iconSizeRatio: (app['iconSizeRatio'] as num).toDouble(),
      iconMinPx: (app['iconMinPx'] as num).toDouble(),
      iconMaxPx: (app['iconMaxPx'] as num).toDouble(),
      skipFadeMs: (app['skipFadeMs'] as num).toInt(),
      reducedMotionDurationMs:
          (app['reducedMotionDurationMs'] as num).toInt(),
      colors: SplashColorsConfig.fromJson(
        json['colors'] as Map<String, dynamic>,
      ),
      geometry: SplashGeometryConfig.fromJson(
        json['geometry'] as Map<String, dynamic>,
      ),
      cardLayers: rawLayers
          .map(
            (item) =>
                SplashCardLayerConfig.fromJson(item as Map<String, dynamic>),
          )
          .toList(growable: false),
      timings: SplashTimingsConfig.fromJson(
        json['timings'] as Map<String, dynamic>,
      ),
    );
  }

  static Color parseHexColor(String hex) {
    var clean = hex.trim().replaceFirst('#', '');
    if (clean.length == 6) {
      clean = 'FF$clean';
    }
    return Color(int.parse(clean, radix: 16));
  }

  static Cubic parseCubic(List<dynamic> tuple) {
    return Cubic(
      (tuple[0] as num).toDouble(),
      (tuple[1] as num).toDouble(),
      (tuple[2] as num).toDouble(),
      (tuple[3] as num).toDouble(),
    );
  }
}

class SplashColorsConfig {
  final Color appBg;
  final Color bgBase;
  final Color bgGlow;
  final Color bgAfterglow;
  final Color dropShadow;
  final Color iconBg;
  final Color walletBody;
  final Color walletCavity;
  final Color layerShadow;
  final Color walletBottomHighlight;
  final Color frontPocket;
  final Color frontPocketTopRim;
  final List<Color> cards;
  final List<Color> rainbow;
  final Color beamLeadingHighlight;

  const SplashColorsConfig({
    required this.appBg,
    required this.bgBase,
    required this.bgGlow,
    required this.bgAfterglow,
    required this.dropShadow,
    required this.iconBg,
    required this.walletBody,
    required this.walletCavity,
    required this.layerShadow,
    required this.walletBottomHighlight,
    required this.frontPocket,
    required this.frontPocketTopRim,
    required this.cards,
    required this.rainbow,
    required this.beamLeadingHighlight,
  });

  factory SplashColorsConfig.fromJson(Map<String, dynamic> json) {
    return SplashColorsConfig(
      appBg: SplashConfig.parseHexColor(json['APP_BG'] as String),
      bgBase: SplashConfig.parseHexColor(json['bgBase'] as String),
      bgGlow: SplashConfig.parseHexColor(json['bgGlow'] as String),
      bgAfterglow: SplashConfig.parseHexColor(json['bgAfterglow'] as String),
      dropShadow: SplashConfig.parseHexColor(json['dropShadow'] as String),
      iconBg: SplashConfig.parseHexColor(json['iconBg'] as String),
      walletBody: SplashConfig.parseHexColor(json['walletBody'] as String),
      walletCavity: SplashConfig.parseHexColor(json['walletCavity'] as String),
      layerShadow: SplashConfig.parseHexColor(json['layerShadow'] as String),
      walletBottomHighlight:
          SplashConfig.parseHexColor(json['walletBottomHighlight'] as String),
      frontPocket: SplashConfig.parseHexColor(json['frontPocket'] as String),
      frontPocketTopRim:
          SplashConfig.parseHexColor(json['frontPocketTopRim'] as String),
      cards: (json['cards'] as List<dynamic>)
          .map((c) => SplashConfig.parseHexColor(c as String))
          .toList(growable: false),
      rainbow: (json['rainbow'] as List<dynamic>)
          .map((c) => SplashConfig.parseHexColor(c as String))
          .toList(growable: false),
      beamLeadingHighlight:
          SplashConfig.parseHexColor(json['beamLeadingHighlight'] as String),
    );
  }
}

class SplashRectGeometry {
  final double x;
  final double y;
  final double width;
  final double height;
  final double rx;

  const SplashRectGeometry({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.rx,
  });

  factory SplashRectGeometry.fromJson(Map<String, dynamic> json) {
    return SplashRectGeometry(
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
      width: (json['width'] as num).toDouble(),
      height: (json['height'] as num).toDouble(),
      rx: (json['rx'] as num).toDouble(),
    );
  }

  RRect toRRect() =>
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, width, height), Radius.circular(rx));
}

class SplashCardSpec {
  final double x;
  final double width;
  final double height;
  final double rx;
  final double pivotX;
  final double pivotY;

  const SplashCardSpec({
    required this.x,
    required this.width,
    required this.height,
    required this.rx,
    required this.pivotX,
    required this.pivotY,
  });

  factory SplashCardSpec.fromJson(Map<String, dynamic> json) {
    return SplashCardSpec(
      x: (json['x'] as num).toDouble(),
      width: (json['width'] as num).toDouble(),
      height: (json['height'] as num).toDouble(),
      rx: (json['rx'] as num).toDouble(),
      pivotX: (json['pivotX'] as num).toDouble(),
      pivotY: (json['pivotY'] as num).toDouble(),
    );
  }
}

class SplashFrontPocketSpec {
  final double leftX;
  final double rightX;
  final double topY;
  final double bottomY;
  final double rx;
  final double notchStartX;
  final double notchBottomX;
  final double notchBottomY;
  final double notchEndX;

  const SplashFrontPocketSpec({
    required this.leftX,
    required this.rightX,
    required this.topY,
    required this.bottomY,
    required this.rx,
    required this.notchStartX,
    required this.notchBottomX,
    required this.notchBottomY,
    required this.notchEndX,
  });

  factory SplashFrontPocketSpec.fromJson(Map<String, dynamic> json) {
    return SplashFrontPocketSpec(
      leftX: (json['leftX'] as num).toDouble(),
      rightX: (json['rightX'] as num).toDouble(),
      topY: (json['topY'] as num).toDouble(),
      bottomY: (json['bottomY'] as num).toDouble(),
      rx: (json['rx'] as num).toDouble(),
      notchStartX: (json['notchStartX'] as num).toDouble(),
      notchBottomX: (json['notchBottomX'] as num).toDouble(),
      notchBottomY: (json['notchBottomY'] as num).toDouble(),
      notchEndX: (json['notchEndX'] as num).toDouble(),
    );
  }
}

class SplashGeometryConfig {
  final double viewBoxSize;
  final double targetIconWidthPx;
  final SplashRectGeometry iconBg;
  final SplashRectGeometry wallet;
  final SplashRectGeometry cavity;
  final SplashCardSpec card;
  final SplashFrontPocketSpec frontPocket;

  const SplashGeometryConfig({
    required this.viewBoxSize,
    required this.targetIconWidthPx,
    required this.iconBg,
    required this.wallet,
    required this.cavity,
    required this.card,
    required this.frontPocket,
  });

  factory SplashGeometryConfig.fromJson(Map<String, dynamic> json) {
    return SplashGeometryConfig(
      viewBoxSize: (json['viewBoxSize'] as num).toDouble(),
      targetIconWidthPx: (json['targetIconWidthPx'] as num).toDouble(),
      iconBg: SplashRectGeometry.fromJson(json['iconBg'] as Map<String, dynamic>),
      wallet: SplashRectGeometry.fromJson(json['wallet'] as Map<String, dynamic>),
      cavity: SplashRectGeometry.fromJson(json['cavity'] as Map<String, dynamic>),
      card: SplashCardSpec.fromJson(json['card'] as Map<String, dynamic>),
      frontPocket: SplashFrontPocketSpec.fromJson(
        json['frontPocket'] as Map<String, dynamic>,
      ),
    );
  }
}

class SplashCardLayerConfig {
  final int index;
  final double restY;
  final double popHeight;
  final double fanAngleDeg;
  final Color color;
  final int startMs;
  final double zoomDepthFactor;
  final double zoomLiftY;

  const SplashCardLayerConfig({
    required this.index,
    required this.restY,
    required this.popHeight,
    required this.fanAngleDeg,
    required this.color,
    required this.startMs,
    required this.zoomDepthFactor,
    required this.zoomLiftY,
  });

  SplashCardLayerConfig copyWith({Color? color}) {
    return SplashCardLayerConfig(
      index: index,
      restY: restY,
      popHeight: popHeight,
      fanAngleDeg: fanAngleDeg,
      color: color ?? this.color,
      startMs: startMs,
      zoomDepthFactor: zoomDepthFactor,
      zoomLiftY: zoomLiftY,
    );
  }

  factory SplashCardLayerConfig.fromJson(Map<String, dynamic> json) {
    return SplashCardLayerConfig(
      index: (json['index'] as num).toInt(),
      restY: (json['restY'] as num).toDouble(),
      popHeight: (json['popHeight'] as num).toDouble(),
      fanAngleDeg: (json['fanAngleDeg'] as num).toDouble(),
      color: SplashConfig.parseHexColor(json['color'] as String),
      startMs: (json['startMs'] as num).toInt(),
      zoomDepthFactor: (json['zoomDepthFactor'] as num).toDouble(),
      zoomLiftY: (json['zoomLiftY'] as num).toDouble(),
    );
  }
}

class SplashEntranceTiming {
  final int startMs;
  final int endMs;
  final double initialScale;
  final double targetScale;
  final double initialOffsetY;

  const SplashEntranceTiming({
    required this.startMs,
    required this.endMs,
    required this.initialScale,
    required this.targetScale,
    required this.initialOffsetY,
  });

  factory SplashEntranceTiming.fromJson(Map<String, dynamic> json) {
    return SplashEntranceTiming(
      startMs: (json['startMs'] as num).toInt(),
      endMs: (json['endMs'] as num).toInt(),
      initialScale: (json['initialScale'] as num).toDouble(),
      targetScale: (json['targetScale'] as num).toDouble(),
      initialOffsetY: (json['initialOffsetY'] as num).toDouble(),
    );
  }
}

class SplashRainbowTiming {
  final int startMs;
  final int endMs;
  final double angleDeg;
  final double widthDiagonalRatio;
  final double maxOpacity;
  final double leadingHighlightOpacity;
  final double walletClipMaxOpacity;
  final Cubic easing;
  final int afterglowPeakMs;
  final int afterglowEndMs;
  final double afterglowBrightenRatio;

  const SplashRainbowTiming({
    required this.startMs,
    required this.endMs,
    required this.angleDeg,
    required this.widthDiagonalRatio,
    required this.maxOpacity,
    required this.leadingHighlightOpacity,
    required this.walletClipMaxOpacity,
    required this.easing,
    required this.afterglowPeakMs,
    required this.afterglowEndMs,
    required this.afterglowBrightenRatio,
  });

  factory SplashRainbowTiming.fromJson(Map<String, dynamic> json) {
    return SplashRainbowTiming(
      startMs: (json['startMs'] as num).toInt(),
      endMs: (json['endMs'] as num).toInt(),
      angleDeg: (json['angleDeg'] as num).toDouble(),
      widthDiagonalRatio: (json['widthDiagonalRatio'] as num).toDouble(),
      maxOpacity: (json['maxOpacity'] as num).toDouble(),
      leadingHighlightOpacity:
          (json['leadingHighlightOpacity'] as num).toDouble(),
      walletClipMaxOpacity:
          (json['walletClipMaxOpacity'] as num).toDouble(),
      easing: SplashConfig.parseCubic(json['easingBezier'] as List<dynamic>),
      afterglowPeakMs: (json['afterglowPeakMs'] as num).toInt(),
      afterglowEndMs: (json['afterglowEndMs'] as num).toInt(),
      afterglowBrightenRatio:
          (json['afterglowBrightenRatio'] as num).toDouble(),
    );
  }
}

class SplashSpringConfig {
  final double damping;
  final double stiffness;
  final double mass;

  const SplashSpringConfig({
    required this.damping,
    required this.stiffness,
    required this.mass,
  });

  factory SplashSpringConfig.fromJson(Map<String, dynamic> json) {
    return SplashSpringConfig(
      damping: (json['damping'] as num).toDouble(),
      stiffness: (json['stiffness'] as num).toDouble(),
      mass: (json['mass'] as num).toDouble(),
    );
  }
}

class SplashCardsTiming {
  final int startMs;
  final int endMs;
  final int staggerMs;
  final SplashSpringConfig spring;

  const SplashCardsTiming({
    required this.startMs,
    required this.endMs,
    required this.staggerMs,
    required this.spring,
  });

  factory SplashCardsTiming.fromJson(Map<String, dynamic> json) {
    return SplashCardsTiming(
      startMs: (json['startMs'] as num).toInt(),
      endMs: (json['endMs'] as num).toInt(),
      staggerMs: (json['staggerMs'] as num).toInt(),
      spring: SplashSpringConfig.fromJson(
        json['spring'] as Map<String, dynamic>,
      ),
    );
  }
}

class SplashAnticipationTiming {
  final int startMs;
  final int endMs;
  final double targetScale;

  const SplashAnticipationTiming({
    required this.startMs,
    required this.endMs,
    required this.targetScale,
  });

  factory SplashAnticipationTiming.fromJson(Map<String, dynamic> json) {
    return SplashAnticipationTiming(
      startMs: (json['startMs'] as num).toInt(),
      endMs: (json['endMs'] as num).toInt(),
      targetScale: (json['targetScale'] as num).toDouble(),
    );
  }
}

class SplashZoomOutTiming {
  final int startMs;
  final int endMs;
  final double startScale;
  final double endScale;
  final Cubic easing;
  final int fadeStartMs;
  final int fadeEndMs;
  final int blurStartMs;
  final double maxBlurPx;
  final double frontPocketDepthFactor;

  const SplashZoomOutTiming({
    required this.startMs,
    required this.endMs,
    required this.startScale,
    required this.endScale,
    required this.easing,
    required this.fadeStartMs,
    required this.fadeEndMs,
    required this.blurStartMs,
    required this.maxBlurPx,
    required this.frontPocketDepthFactor,
  });

  factory SplashZoomOutTiming.fromJson(Map<String, dynamic> json) {
    return SplashZoomOutTiming(
      startMs: (json['startMs'] as num).toInt(),
      endMs: (json['endMs'] as num).toInt(),
      startScale: (json['startScale'] as num).toDouble(),
      endScale: (json['endScale'] as num).toDouble(),
      easing: SplashConfig.parseCubic(json['easingBezier'] as List<dynamic>),
      fadeStartMs: (json['fadeStartMs'] as num).toInt(),
      fadeEndMs: (json['fadeEndMs'] as num).toInt(),
      blurStartMs: (json['blurStartMs'] as num).toInt(),
      maxBlurPx: (json['maxBlurPx'] as num).toDouble(),
      frontPocketDepthFactor:
          (json['frontPocketDepthFactor'] as num).toDouble(),
    );
  }
}

class SplashBgTransitionTiming {
  final int startMs;
  final int endMs;
  final Cubic easing;

  const SplashBgTransitionTiming({
    required this.startMs,
    required this.endMs,
    required this.easing,
  });

  factory SplashBgTransitionTiming.fromJson(Map<String, dynamic> json) {
    return SplashBgTransitionTiming(
      startMs: (json['startMs'] as num).toInt(),
      endMs: (json['endMs'] as num).toInt(),
      easing: SplashConfig.parseCubic(json['easingBezier'] as List<dynamic>),
    );
  }
}

class SplashTimingsConfig {
  final int staticBgEndMs;
  final SplashEntranceTiming entrance;
  final SplashRainbowTiming rainbow;
  final SplashCardsTiming cards;
  final SplashAnticipationTiming anticipation;
  final SplashZoomOutTiming zoomOut;
  final SplashBgTransitionTiming bgTransition;

  const SplashTimingsConfig({
    required this.staticBgEndMs,
    required this.entrance,
    required this.rainbow,
    required this.cards,
    required this.anticipation,
    required this.zoomOut,
    required this.bgTransition,
  });

  factory SplashTimingsConfig.fromJson(Map<String, dynamic> json) {
    final staticBg = json['staticBg'] as Map<String, dynamic>;
    return SplashTimingsConfig(
      staticBgEndMs: (staticBg['endMs'] as num).toInt(),
      entrance: SplashEntranceTiming.fromJson(
        json['entrance'] as Map<String, dynamic>,
      ),
      rainbow: SplashRainbowTiming.fromJson(
        json['rainbow'] as Map<String, dynamic>,
      ),
      cards: SplashCardsTiming.fromJson(
        json['cards'] as Map<String, dynamic>,
      ),
      anticipation: SplashAnticipationTiming.fromJson(
        json['anticipation'] as Map<String, dynamic>,
      ),
      zoomOut: SplashZoomOutTiming.fromJson(
        json['zoomOut'] as Map<String, dynamic>,
      ),
      bgTransition: SplashBgTransitionTiming.fromJson(
        json['bgTransition'] as Map<String, dynamic>,
      ),
    );
  }
}
