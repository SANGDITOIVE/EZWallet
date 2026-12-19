import React from "react";
import {
  Easing,
  interpolate,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import {
  CARD_LAYERS,
  COLORS,
  ICON_GEOMETRY,
  TIMINGS,
  VIDEO_CONFIG,
  VIEWBOX_TO_PX,
} from "../config/splashConfig";
import { Card, getCardClipRects } from "./Card";
import { FrontPocket } from "./FrontPocket";
import { computeRainbowBeamState } from "./RainbowBeam";

export const Wallet: React.FC = () => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  // 2) Entrance 7-23 (120-380ms): scale 0.86 -> 1, opacity 0 -> 1, rise up 24px
  const entranceScale = interpolate(
    frame,
    [TIMINGS.entrance.startFrame, TIMINGS.entrance.endFrame],
    [TIMINGS.entrance.initialScale, TIMINGS.entrance.targetScale],
    {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
      easing: Easing.out(Easing.cubic),
    }
  );

  const entranceOffsetY = interpolate(
    frame,
    [TIMINGS.entrance.startFrame, TIMINGS.entrance.endFrame],
    [TIMINGS.entrance.initialOffsetY, 0],
    {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
      easing: Easing.out(Easing.cubic),
    }
  );

  const entranceOpacity = interpolate(
    frame,
    [TIMINGS.entrance.startFrame, TIMINGS.entrance.endFrame - 4],
    [0, 1],
    {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
      easing: Easing.out(Easing.quad),
    }
  );

  // 5) Anticipation 37-42 (620-700ms): compress scale 1 -> 0.96
  const anticipationMultiplier = interpolate(
    frame,
    [TIMINGS.anticipation.startFrame, TIMINGS.anticipation.endFrame],
    [1, TIMINGS.anticipation.targetScale],
    {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
      easing: Easing.inOut(Easing.sin),
    }
  );

  // 6) Zoom toward viewer 42-67 (700-1120ms): 0.96 -> 7 using Easing.bezier(0.7, 0, 0.2, 1)
  const zoomProgress = interpolate(
    frame,
    [TIMINGS.zoomOut.startFrame, TIMINGS.zoomOut.endFrame],
    [0, 1],
    {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
      easing: TIMINGS.zoomOut.easing,
    }
  );

  const zoomMultiplier =
    1 +
    zoomProgress *
      (TIMINGS.zoomOut.endScale / TIMINGS.anticipation.targetScale - 1);

  const exitOpacity = interpolate(
    frame,
    [TIMINGS.zoomOut.fadeStartFrame, TIMINGS.zoomOut.fadeEndFrame],
    [1, 0],
    {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
      easing: Easing.out(Easing.quad),
    }
  );

  const exitBlurPx = interpolate(
    frame,
    [TIMINGS.zoomOut.blurStartFrame, TIMINGS.zoomOut.fadeEndFrame],
    [0, TIMINGS.zoomOut.maxBlurPx],
    {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
      easing: Easing.inOut(Easing.quad),
    }
  );

  const totalOpacity = entranceOpacity * exitOpacity;
  if (totalOpacity <= 0.001) {
    return null;
  }

  const combinedScale =
    entranceScale * anticipationMultiplier * zoomMultiplier;
  const svgScale = VIEWBOX_TO_PX * combinedScale;

  const { width, height, centerX, centerY } = VIDEO_CONFIG;
  const beamState = computeRainbowBeamState(frame, width, height);
  const viewBoxBeamWidth = Math.min(260, beamState.beamWidth / svgScale);
  const viewBoxBeamShift = beamState.shiftAlongSweep / svgScale;

  // Pad SVG beyond canvas bounds so blur filter never darkens viewport edges
  const blurPad = 80;
  const svgWidth = width + blurPad * 2;
  const svgHeight = height + blurPad * 2;
  const halfViewBox = ICON_GEOMETRY.viewBoxSize / 2;
  const { iconBg, wallet, cavity } = ICON_GEOMETRY;

  const pocketScale =
    1 + zoomProgress * TIMINGS.zoomOut.frontPocketDepthFactor;

  return (
    <svg
      width={svgWidth}
      height={svgHeight}
      viewBox={`0 0 ${svgWidth} ${svgHeight}`}
      style={{
        position: "absolute",
        left: -blurPad,
        top: -blurPad,
        opacity: totalOpacity,
        filter: exitBlurPx > 0.01 ? `blur(${exitBlurPx}px)` : undefined,
        pointerEvents: "none",
      }}
    >
      <defs>
        {/* Keep card bottoms strictly inside the wallet body bottom boundary */}
        <clipPath id="cards-bottom-clip">
          <path
            transform={`translate(${halfViewBox}, ${halfViewBox}) scale(${pocketScale}) translate(${-halfViewBox}, ${-halfViewBox})`}
            d={[
              "M -200 -300",
              "L 456 -300",
              "L 456 165",
              `L ${wallet.x + wallet.width} 165`,
              `A ${wallet.rx} ${wallet.rx} 0 0 1 ${wallet.x + wallet.width - wallet.rx} ${wallet.y + wallet.height - 0.5}`,
              `L ${wallet.x + wallet.rx} ${wallet.y + wallet.height - 0.5}`,
              `A ${wallet.rx} ${wallet.rx} 0 0 1 ${wallet.x} 165`,
              "L -200 165",
              "Z",
            ].join(" ")}
          />
        </clipPath>

        {/* Clip rainbow highlight sheen strictly to wallet + popped cards silhouette */}
        <clipPath id="wallet-and-cards-clip">
          <rect
            x={wallet.x}
            y={wallet.y}
            width={wallet.width}
            height={wallet.height}
            rx={wallet.rx}
            ry={wallet.rx}
          />
          {getCardClipRects(frame, fps, zoomProgress)}
        </clipPath>

        <linearGradient id="wallet-beam-sheen" x1="0%" y1="0%" x2="100%" y2="0%">
          <stop offset="0%" stopColor="#FFFFFF" stopOpacity={0} />
          <stop
            offset="35%"
            stopColor="#3DDCFF"
            stopOpacity={TIMINGS.rainbow.walletClipMaxOpacity * 0.7}
          />
          <stop
            offset="65%"
            stopColor="#FFFFFF"
            stopOpacity={TIMINGS.rainbow.walletClipMaxOpacity}
          />
          <stop offset="100%" stopColor="#FFFFFF" stopOpacity={0} />
        </linearGradient>

        <linearGradient
          id="wallet-cavity-depth"
          x1="0%"
          y1="0%"
          x2="0%"
          y2="100%"
        >
          <stop offset="0%" stopColor={COLORS.layerShadow} stopOpacity={0.95} />
          <stop offset="35%" stopColor={COLORS.walletCavity} stopOpacity={1} />
          <stop offset="100%" stopColor={COLORS.walletCavity} stopOpacity={1} />
        </linearGradient>
      </defs>

      <g
        transform={`translate(${centerX + blurPad}, ${centerY + blurPad + entranceOffsetY}) scale(${svgScale}) translate(${-halfViewBox}, ${-halfViewBox})`}
      >
        {/* 1. Icon rounded square background (#96BEF4) */}
        <rect
          x={iconBg.x}
          y={iconBg.y}
          width={iconBg.width}
          height={iconBg.height}
          rx={iconBg.rx}
          ry={iconBg.rx}
          fill={COLORS.iconBg}
        />

        {/* Subtle outer shadow under wallet body on the icon background */}
        <rect
          x={wallet.x}
          y={wallet.y + 1.5}
          width={wallet.width}
          height={wallet.height}
          rx={wallet.rx}
          ry={wallet.rx}
          fill={COLORS.layerShadow}
          opacity={0.22}
        />

        {/* 2. Wallet back body (#BFD8FA) */}
        <rect
          x={wallet.x}
          y={wallet.y}
          width={wallet.width}
          height={wallet.height}
          rx={wallet.rx}
          ry={wallet.rx}
          fill={COLORS.walletBody}
        />

        {/* Wallet inner cavity (x=65..191, starts y=82) */}
        <rect
          x={cavity.x}
          y={cavity.y}
          width={cavity.width}
          height={cavity.height}
          rx={cavity.rx}
          ry={cavity.rx}
          fill="url(#wallet-cavity-depth)"
        />
        <rect
          x={cavity.x}
          y={cavity.y}
          width={cavity.width}
          height={cavity.height}
          rx={cavity.rx}
          ry={cavity.rx}
          fill="none"
          stroke={COLORS.layerShadow}
          strokeWidth={1.6}
          opacity={0.45}
        />

        {/* 3. Stacked cards (always behind FrontPocket in paint order) */}
        <g clipPath="url(#cards-bottom-clip)">
          {CARD_LAYERS.map((card) => (
            <Card key={card.index} config={card} zoomProgress={zoomProgress} />
          ))}
        </g>

        {/* 4. Front pocket with V-notch and bottom highlight */}
        <FrontPocket zoomProgress={zoomProgress} />

        {/* 5. Wallet-clipped portion of the rainbow sweep (35% max opacity) */}
        {beamState.active && (
          <g clipPath="url(#wallet-and-cards-clip)">
            <g
              transform={`translate(${halfViewBox}, ${halfViewBox}) rotate(${-TIMINGS.rainbow.angleDeg}) translate(${viewBoxBeamShift}, 0)`}
            >
              <rect
                x={-viewBoxBeamWidth / 2}
                y={-220}
                width={viewBoxBeamWidth}
                height={440}
                fill="url(#wallet-beam-sheen)"
              />
            </g>
          </g>
        )}
      </g>
    </svg>
  );
};
