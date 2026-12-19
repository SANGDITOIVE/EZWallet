import React from "react";
import { AbsoluteFill, interpolate, useCurrentFrame } from "remotion";
import { COLORS, TIMINGS, VIDEO_CONFIG } from "../config/splashConfig";

/**
 * Computes the shared diagonal rainbow sweep geometry in canvas coordinates.
 */
export const computeRainbowBeamState = (
  frame: number,
  width: number,
  height: number
) => {
  const {
    startFrame,
    endFrame,
    widthDiagonalRatio,
    maxOpacity,
    easing,
  } = TIMINGS.rainbow;

  const diagonal = Math.hypot(width, height);
  const beamWidth = diagonal * widthDiagonalRatio;
  const beamLength = diagonal * 2.4;

  const rawProgress = interpolate(frame, [startFrame, endFrame], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing,
  });

  // Travel from completely outside bottom-left (-D/2 - 0.55*W) to outside top-right (+D/2 + 0.55*W)
  const travelHalfSpan = diagonal / 2 + beamWidth * 0.55;
  const shiftAlongSweep = interpolate(
    rawProgress,
    [0, 1],
    [-travelHalfSpan, travelHalfSpan],
    {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
    }
  );

  // Bell envelope peaking at maxOpacity (0.55) in the middle of the sweep
  const opacity = interpolate(
    frame,
    [startFrame, startFrame + 5, endFrame - 6, endFrame],
    [0, maxOpacity, maxOpacity, 0],
    {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
    }
  );

  const active = frame >= startFrame && frame <= endFrame && opacity > 0.001;

  return {
    active,
    rawProgress,
    diagonal,
    beamWidth,
    beamLength,
    shiftAlongSweep,
    opacity,
  };
};

export const RainbowBeam: React.FC = () => {
  const frame = useCurrentFrame();
  const { width, height, centerX, centerY } = VIDEO_CONFIG;
  const state = computeRainbowBeamState(frame, width, height);

  if (!state.active) {
    return null;
  }

  const angleDeg = -TIMINGS.rainbow.angleDeg; // -45deg in SVG (+x up-right)
  const colors = COLORS.rainbow;
  const leadingOpacity = TIMINGS.rainbow.leadingHighlightOpacity;

  return (
    <AbsoluteFill style={{ mixBlendMode: "screen", pointerEvents: "none" }}>
      <svg
        width={width}
        height={height}
        viewBox={`0 0 ${width} ${height}`}
        style={{ position: "absolute", inset: 0 }}
      >
        <defs>
          <linearGradient
            id="rainbow-sweep-grad"
            x1="0%"
            y1="0%"
            x2="100%"
            y2="0%"
          >
            <stop offset="0%" stopColor={colors[0]} stopOpacity={0} />
            <stop offset="14%" stopColor={colors[0]} stopOpacity={0.92} />
            <stop offset="26%" stopColor={colors[1]} stopOpacity={1} />
            <stop offset="38%" stopColor={colors[2]} stopOpacity={1} />
            <stop offset="50%" stopColor={colors[3]} stopOpacity={1} />
            <stop offset="62%" stopColor={colors[4]} stopOpacity={1} />
            <stop offset="74%" stopColor={colors[5]} stopOpacity={1} />
            <stop offset="86%" stopColor={colors[6]} stopOpacity={0.96} />
            <stop
              offset="93.5%"
              stopColor={COLORS.beamLeadingHighlight}
              stopOpacity={leadingOpacity}
            />
            <stop
              offset="95%"
              stopColor={COLORS.beamLeadingHighlight}
              stopOpacity={leadingOpacity}
            />
            <stop
              offset="97%"
              stopColor={COLORS.beamLeadingHighlight}
              stopOpacity={0.14}
            />
            <stop
              offset="100%"
              stopColor={COLORS.beamLeadingHighlight}
              stopOpacity={0}
            />
          </linearGradient>
        </defs>

        <g
          opacity={state.opacity}
          transform={`translate(${centerX}, ${centerY}) rotate(${angleDeg}) translate(${state.shiftAlongSweep}, 0)`}
        >
          <rect
            x={-state.beamWidth / 2}
            y={-state.beamLength / 2}
            width={state.beamWidth}
            height={state.beamLength}
            fill="url(#rainbow-sweep-grad)"
          />
        </g>
      </svg>
    </AbsoluteFill>
  );
};
