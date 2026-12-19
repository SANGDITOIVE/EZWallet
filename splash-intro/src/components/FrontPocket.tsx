import React from "react";
import { COLORS, ICON_GEOMETRY, TIMINGS } from "../config/splashConfig";

type FrontPocketProps = {
  readonly zoomProgress: number;
};

/**
 * Builds the front pocket path with a softly rounded V-notch:
 * top y=128, notch starts x=102, bottom (128, 147), ends x=154,
 * outer bottom corners rx=15 down to y=180.
 */
export const buildFrontPocketPath = (): string => {
  const { leftX, rightX, topY, bottomY, rx } = ICON_GEOMETRY.frontPocket;
  const r = rx;

  return [
    `M ${leftX} ${topY}`,
    `L 96 ${topY}`,
    `C 106 ${topY}, 113 ${topY + 9}, 121 ${topY + 15.5}`,
    `C 125 ${topY + 19.2}, 131 ${topY + 19.2}, 135 ${topY + 15.5}`,
    `C 143 ${topY + 9}, 150 ${topY}, 160 ${topY}`,
    `L ${rightX} ${topY}`,
    `L ${rightX} ${bottomY - r}`,
    `A ${r} ${r} 0 0 1 ${rightX - r} ${bottomY}`,
    `L ${leftX + r} ${bottomY}`,
    `A ${r} ${r} 0 0 1 ${leftX} ${bottomY - r}`,
    "Z",
  ].join(" ");
};

const buildTopNotchStrokePath = (): string => {
  const { leftX, rightX, topY } = ICON_GEOMETRY.frontPocket;
  return [
    `M ${leftX} ${topY}`,
    `L 96 ${topY}`,
    `C 106 ${topY}, 113 ${topY + 9}, 121 ${topY + 15.5}`,
    `C 125 ${topY + 19.2}, 131 ${topY + 19.2}, 135 ${topY + 15.5}`,
    `C 143 ${topY + 9}, 150 ${topY}, 160 ${topY}`,
    `L ${rightX} ${topY}`,
  ].join(" ");
};

const buildBottomHighlightPath = (): string => {
  const { leftX, rightX, bottomY, rx } = ICON_GEOMETRY.frontPocket;
  const r = rx;
  return [
    `M ${leftX + 1.5} ${bottomY - r + 2}`,
    `A ${r - 1.5} ${r - 1.5} 0 0 0 ${leftX + r} ${bottomY - 0.8}`,
    `L ${rightX - r} ${bottomY - 0.8}`,
    `A ${r - 1.5} ${r - 1.5} 0 0 0 ${rightX - 1.5} ${bottomY - r + 2}`,
  ].join(" ");
};

export const FrontPocket: React.FC<FrontPocketProps> = ({ zoomProgress }) => {
  const center = ICON_GEOMETRY.viewBoxSize / 2;
  const depthScale =
    1 + zoomProgress * TIMINGS.zoomOut.frontPocketDepthFactor;
  const pocketPath = buildFrontPocketPath();
  const topStrokePath = buildTopNotchStrokePath();
  const bottomHighlightPath = buildBottomHighlightPath();

  return (
    <g
      transform={`translate(${center}, ${center}) scale(${depthScale}) translate(${-center}, ${-center})`}
    >
      {/* Subtle shadow cast onto the front-most card behind the pocket */}
      <path
        d={topStrokePath}
        fill="none"
        stroke={COLORS.layerShadow}
        strokeWidth={3.2}
        strokeLinecap="round"
        strokeLinejoin="round"
        opacity={0.32}
        transform="translate(0, -1.2)"
      />

      {/* Main front pocket */}
      <path d={pocketPath} fill={COLORS.frontPocket} />

      {/* Subtle bright top rim highlight along V-notch */}
      <path
        d={topStrokePath}
        fill="none"
        stroke={COLORS.walletBottomHighlight}
        strokeWidth={1.1}
        strokeLinecap="round"
        strokeLinejoin="round"
        opacity={0.85}
        transform="translate(0, 0.7)"
      />

      {/* Highlight rim along bottom edge of wallet (#DAE9FD) */}
      <path
        d={bottomHighlightPath}
        fill="none"
        stroke={COLORS.walletBottomHighlight}
        strokeWidth={1.5}
        strokeLinecap="round"
      />
    </g>
  );
};
