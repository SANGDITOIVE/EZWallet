import { Easing } from "remotion";

/**
 * Main screen background color that the splash fades into at the end.
 * Easily customizable from this single constant.
 */
export const APP_BG = "#F4F7FD";

/**
 * Pure JSON-serializable single source of truth exported to `splash.config.json`
 * so the Flutter app reads exact colors, timings (ms), easings, and geometry.
 */
export const SPLASH_CONFIG_DATA = {
  version: 2,
  video: {
    id: "Splash",
    width: 2160,
    height: 2160,
    fps: 60,
    durationInFrames: 90,
    durationMs: 1500,
    centerX: 1080,
    centerY: 1080,
    safeZoneSize: 900,
  },
  app: {
    iconSizeRatio: 0.42,
    iconMinPx: 160,
    iconMaxPx: 320,
    skipFadeMs: 150,
    reducedMotionDurationMs: 400,
  },
  colors: {
    APP_BG,
    bgBase: "#2F66BE",
    bgGlow: "#5B93E6",
    bgAfterglow: "#FFFFFF",
    dropShadow: "#0F2F66",
    iconBg: "#96BEF4",
    walletBody: "#BFD8FA",
    walletCavity: "#5683C0",
    layerShadow: "#5D88C2",
    walletBottomHighlight: "#DAE9FD",
    frontPocket: "#BFD8FA",
    frontPocketTopRim: "#DAE9FD",
    cards: ["#68A4F4", "#68A4F4", "#96BEF4", "#BFD8FA"],
    rainbow: [
      "#7B61FF",
      "#3D8BFF",
      "#3DDCFF",
      "#5CF2B0",
      "#FFE27A",
      "#FF9F6B",
      "#FF6FA8",
    ],
    beamLeadingHighlight: "#FFFFFF",
  },
  geometry: {
    viewBoxSize: 256,
    // Outer rounded icon square (206x206 inside 256x256 viewBox) renders at 360px wide in 2160x2160 sample
    targetIconWidthPx: 360,
    iconBg: {
      x: 25,
      y: 25,
      width: 206,
      height: 206,
      rx: 46,
    },
    wallet: {
      x: 59,
      y: 76,
      width: 138,
      height: 104,
      rx: 15,
    },
    cavity: {
      x: 65,
      y: 82,
      width: 126,
      height: 92,
      rx: 9,
    },
    card: {
      x: 65,
      width: 126,
      height: 70,
      rx: 9,
      pivotX: 128,
      pivotY: 170,
    },
    frontPocket: {
      leftX: 59,
      rightX: 197,
      topY: 128,
      bottomY: 180,
      rx: 15,
      notchStartX: 102,
      notchBottomX: 128,
      notchBottomY: 147,
      notchEndX: 154,
    },
  },
  cardLayers: [
    {
      index: 0,
      restY: 82,
      popHeight: 46,
      fanAngleDeg: -2.8,
      color: "#68A4F4",
      startFrame: 18,
      startMs: 300,
      zoomDepthFactor: 0.06,
      zoomLiftY: -4,
    },
    {
      index: 1,
      restY: 93,
      popHeight: 34,
      fanAngleDeg: -0.9,
      color: "#68A4F4",
      startFrame: 22,
      startMs: 360,
      zoomDepthFactor: 0.14,
      zoomLiftY: -8,
    },
    {
      index: 2,
      restY: 105,
      popHeight: 22,
      fanAngleDeg: 0.9,
      color: "#96BEF4",
      startFrame: 26,
      startMs: 420,
      zoomDepthFactor: 0.24,
      zoomLiftY: -12,
    },
    {
      index: 3,
      restY: 115,
      popHeight: 10,
      fanAngleDeg: 2.8,
      color: "#BFD8FA",
      startFrame: 30,
      startMs: 480,
      zoomDepthFactor: 0.36,
      zoomLiftY: -16,
    },
  ],
  timings: {
    staticBg: {
      startFrame: 0,
      endFrame: 9,
      startMs: 0,
      endMs: 150,
    },
    entrance: {
      startFrame: 7,
      endFrame: 23,
      startMs: 120,
      endMs: 380,
      initialScale: 0.86,
      targetScale: 1,
      initialOffsetY: 24,
    },
    rainbow: {
      startFrame: 9,
      endFrame: 36,
      startMs: 150,
      endMs: 600,
      angleDeg: 45,
      widthDiagonalRatio: 0.45,
      maxOpacity: 0.55,
      leadingHighlightOpacity: 0.7,
      walletClipMaxOpacity: 0.35,
      easingBezier: [0.65, 0, 0.35, 1] as const,
      afterglowPeakFrame: 27,
      afterglowPeakMs: 450,
      afterglowEndFrame: 54,
      afterglowEndMs: 900,
      afterglowBrightenRatio: 0.06,
    },
    cards: {
      startFrame: 18,
      endFrame: 37,
      staggerFrames: 4,
      startMs: 300,
      endMs: 620,
      staggerMs: 60,
      spring: {
        damping: 15,
        stiffness: 140,
        mass: 0.8,
      },
    },
    anticipation: {
      startFrame: 37,
      endFrame: 42,
      startMs: 620,
      endMs: 700,
      targetScale: 0.96,
    },
    zoomOut: {
      startFrame: 42,
      endFrame: 67,
      startMs: 700,
      endMs: 1120,
      startScale: 0.96,
      endScale: 7,
      easingBezier: [0.7, 0, 0.2, 1] as const,
      fadeStartFrame: 52,
      fadeEndFrame: 67,
      fadeStartMs: 870,
      fadeEndMs: 1120,
      blurStartFrame: 55,
      blurStartMs: 920,
      maxBlurPx: 10,
      frontPocketDepthFactor: 0.42,
    },
    bgTransition: {
      startFrame: 54,
      endFrame: 84,
      startMs: 900,
      endMs: 1400,
      easingBezier: [0.42, 0, 0.58, 1] as const,
    },
    holdEnd: {
      startFrame: 84,
      endFrame: 90,
      startMs: 1400,
      endMs: 1500,
    },
  },
} as const;

export const VIDEO_CONFIG = SPLASH_CONFIG_DATA.video;
export const COLORS = SPLASH_CONFIG_DATA.colors;
export const ICON_GEOMETRY = SPLASH_CONFIG_DATA.geometry;
export const CARD_LAYERS = SPLASH_CONFIG_DATA.cardLayers;

export const VIEWBOX_TO_PX =
  ICON_GEOMETRY.targetIconWidthPx / ICON_GEOMETRY.iconBg.width;

export type CardLayerConfig = (typeof CARD_LAYERS)[number];

export const TIMINGS = {
  ...SPLASH_CONFIG_DATA.timings,
  rainbow: {
    ...SPLASH_CONFIG_DATA.timings.rainbow,
    easing: Easing.bezier(...SPLASH_CONFIG_DATA.timings.rainbow.easingBezier),
  },
  zoomOut: {
    ...SPLASH_CONFIG_DATA.timings.zoomOut,
    easing: Easing.bezier(...SPLASH_CONFIG_DATA.timings.zoomOut.easingBezier),
  },
  bgTransition: {
    ...SPLASH_CONFIG_DATA.timings.bgTransition,
    easing: Easing.bezier(
      ...SPLASH_CONFIG_DATA.timings.bgTransition.easingBezier
    ),
  },
} as const;
