import React from "react";
import {
  AbsoluteFill,
  Easing,
  interpolate,
  interpolateColors,
  useCurrentFrame,
} from "remotion";
import {
  COLORS,
  ICON_GEOMETRY,
  TIMINGS,
  VIDEO_CONFIG,
} from "../config/splashConfig";

export const Background: React.FC = () => {
  const frame = useCurrentFrame();

  // 7) 54-84: Smooth transition from #2F66BE to APP_BG (#F4F7FD), held clean 84-90
  const bgProgress = interpolate(
    frame,
    [TIMINGS.bgTransition.startFrame, TIMINGS.bgTransition.endFrame],
    [0, 1],
    {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
      easing: TIMINGS.bgTransition.easing,
    }
  );
  const backgroundColor = interpolateColors(
    bgProgress,
    [0, 1],
    [COLORS.bgBase, COLORS.APP_BG]
  );

  // Subtle ~6% brighter blue afterglow left behind by the rainbow beam, fading out before frame 54
  const afterglowOpacity = interpolate(
    frame,
    [
      TIMINGS.rainbow.startFrame + 6,
      TIMINGS.rainbow.afterglowPeakFrame,
      TIMINGS.rainbow.afterglowEndFrame,
    ],
    [0, TIMINGS.rainbow.afterglowBrightenRatio, 0],
    {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
      easing: Easing.inOut(Easing.quad),
    }
  );

  // Circular glow #5B93E6 behind icon: 0 before frame 7, fades in 7->23, fades out 52->67
  const glowIn = interpolate(
    frame,
    [TIMINGS.entrance.startFrame, TIMINGS.entrance.endFrame],
    [0, 1],
    {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
      easing: Easing.out(Easing.cubic),
    }
  );
  const glowOut = interpolate(
    frame,
    [TIMINGS.zoomOut.fadeStartFrame, TIMINGS.zoomOut.fadeEndFrame],
    [1, 0],
    {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
      easing: Easing.inOut(Easing.quad),
    }
  );
  const glowOpacity = glowIn * glowOut;

  // Soft shadow #0F2F66 (35% max opacity) under the icon
  const shadowIn = interpolate(
    frame,
    [TIMINGS.entrance.startFrame, TIMINGS.entrance.endFrame],
    [0, 1],
    {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
      easing: Easing.out(Easing.cubic),
    }
  );
  const shadowOut = interpolate(
    frame,
    [TIMINGS.zoomOut.startFrame, TIMINGS.zoomOut.fadeStartFrame + 4],
    [1, 0],
    {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
      easing: Easing.out(Easing.quad),
    }
  );
  const shadowOpacity = shadowIn * shadowOut;

  const shadowScaleX = interpolate(
    frame,
    [
      TIMINGS.entrance.startFrame,
      TIMINGS.entrance.endFrame,
      TIMINGS.anticipation.startFrame,
      TIMINGS.anticipation.endFrame,
    ],
    [TIMINGS.entrance.initialScale, 1, 1, TIMINGS.anticipation.targetScale],
    {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
    }
  );

  const shadowOffsetY = interpolate(
    frame,
    [TIMINGS.entrance.startFrame, TIMINGS.entrance.endFrame],
    [10, 0],
    {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
      easing: Easing.out(Easing.cubic),
    }
  );

  const { width, height, centerX, centerY } = VIDEO_CONFIG;
  const iconRatio = ICON_GEOMETRY.targetIconWidthPx / 460;
  const glowRadius = Math.round(440 * iconRatio);
  const shadowOffsetFromCenter = Math.round(266 * iconRatio);
  const shadowRx = Math.round(210 * iconRatio);
  const shadowRy = Math.round(44 * iconRatio);

  return (
    <AbsoluteFill style={{ backgroundColor }}>
      {afterglowOpacity > 0.001 && (
        <AbsoluteFill
          style={{
            backgroundColor: COLORS.bgAfterglow,
            opacity: afterglowOpacity,
            mixBlendMode: "screen",
            pointerEvents: "none",
          }}
        />
      )}

      {(glowOpacity > 0.001 || shadowOpacity > 0.001) && (
        <svg
          width={width}
          height={height}
          viewBox={`0 0 ${width} ${height}`}
          style={{ position: "absolute", inset: 0, pointerEvents: "none" }}
        >
          <defs>
            <radialGradient
              id="splash-center-glow"
              cx="50%"
              cy="50%"
              r="50%"
              gradientUnits="objectBoundingBox"
            >
              <stop offset="0%" stopColor={COLORS.bgGlow} stopOpacity={0.9} />
              <stop offset="28%" stopColor={COLORS.bgGlow} stopOpacity={0.62} />
              <stop offset="56%" stopColor={COLORS.bgGlow} stopOpacity={0.26} />
              <stop offset="80%" stopColor={COLORS.bgGlow} stopOpacity={0.07} />
              <stop offset="100%" stopColor={COLORS.bgGlow} stopOpacity={0} />
            </radialGradient>

            <radialGradient
              id="splash-icon-shadow"
              cx="50%"
              cy="50%"
              r="50%"
              gradientUnits="objectBoundingBox"
            >
              <stop
                offset="0%"
                stopColor={COLORS.dropShadow}
                stopOpacity={0.35}
              />
              <stop
                offset="45%"
                stopColor={COLORS.dropShadow}
                stopOpacity={0.22}
              />
              <stop
                offset="75%"
                stopColor={COLORS.dropShadow}
                stopOpacity={0.06}
              />
              <stop
                offset="100%"
                stopColor={COLORS.dropShadow}
                stopOpacity={0}
              />
            </radialGradient>
          </defs>

          {glowOpacity > 0.001 && (
            <circle
              cx={centerX}
              cy={centerY}
              r={glowRadius}
              fill="url(#splash-center-glow)"
              opacity={glowOpacity}
            />
          )}

          {shadowOpacity > 0.001 && (
            <ellipse
              cx={centerX}
              cy={centerY + shadowOffsetFromCenter + shadowOffsetY}
              rx={shadowRx * shadowScaleX}
              ry={shadowRy}
              fill="url(#splash-icon-shadow)"
              opacity={shadowOpacity}
            />
          )}
        </svg>
      )}
    </AbsoluteFill>
  );
};
