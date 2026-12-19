import React from "react";
import { spring, useCurrentFrame, useVideoConfig } from "remotion";
import {
  CARD_LAYERS,
  COLORS,
  ICON_GEOMETRY,
  TIMINGS,
  type CardLayerConfig,
} from "../config/splashConfig";

type CardProps = {
  readonly config: CardLayerConfig;
  readonly zoomProgress: number;
};

export const useCardTransform = (
  config: CardLayerConfig,
  zoomProgress: number
) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  const localFrame = Math.max(0, frame - config.startFrame);
  const popProgress =
    frame < config.startFrame
      ? 0
      : spring({
          frame: localFrame,
          fps,
          config: TIMINGS.cards.spring,
        });

  const translateY =
    -popProgress * config.popHeight + zoomProgress * config.zoomLiftY;
  const rotateDeg = popProgress * config.fanAngleDeg;
  const depthScale = 1 + zoomProgress * config.zoomDepthFactor;

  return { translateY, rotateDeg, depthScale };
};

export const Card: React.FC<CardProps> = ({ config, zoomProgress }) => {
  const { translateY, rotateDeg, depthScale } = useCardTransform(
    config,
    zoomProgress
  );
  const { x, width, height, rx, pivotX, pivotY } = ICON_GEOMETRY.card;
  const center = ICON_GEOMETRY.viewBoxSize / 2;

  return (
    <g
      transform={`translate(${center}, ${center}) scale(${depthScale}) translate(${-center}, ${-center})`}
    >
      <g transform={`rotate(${rotateDeg}, ${pivotX}, ${pivotY})`}>
        <g transform={`translate(0, ${translateY})`}>
          {/* Soft layer shadow cast upward/outward onto the layer behind */}
          <rect
            x={x}
            y={config.restY - 1.4}
            width={width}
            height={height}
            rx={rx}
            ry={rx}
            fill={COLORS.layerShadow}
            opacity={0.34}
          />
          {/* Card body */}
          <rect
            x={x}
            y={config.restY}
            width={width}
            height={height}
            rx={rx}
            ry={rx}
            fill={config.color}
          />
          {/* Subtle top edge highlight for crisp layer separation */}
          <rect
            x={x + 0.5}
            y={config.restY + 0.4}
            width={width - 1}
            height={height - 1}
            rx={rx - 0.5}
            ry={rx - 0.5}
            fill="none"
            stroke="#FFFFFF"
            strokeWidth={0.75}
            strokeOpacity={config.index === 3 ? 0.45 : 0.24}
          />
        </g>
      </g>
    </g>
  );
};

export const getCardClipRects = (
  frame: number,
  fps: number,
  zoomProgress: number
) => {
  const { x, width, height, rx, pivotX, pivotY } = ICON_GEOMETRY.card;
  const center = ICON_GEOMETRY.viewBoxSize / 2;

  return CARD_LAYERS.map((config) => {
    const localFrame = Math.max(0, frame - config.startFrame);
    const popProgress =
      frame < config.startFrame
        ? 0
        : spring({
            frame: localFrame,
            fps,
            config: TIMINGS.cards.spring,
          });
    const translateY =
      -popProgress * config.popHeight + zoomProgress * config.zoomLiftY;
    const rotateDeg = popProgress * config.fanAngleDeg;
    const depthScale = 1 + zoomProgress * config.zoomDepthFactor;

    return (
      <rect
        key={config.index}
        x={x}
        y={config.restY}
        width={width}
        height={height}
        rx={rx}
        ry={rx}
        transform={`translate(${center}, ${center}) scale(${depthScale}) translate(${-center}, ${-center}) rotate(${rotateDeg}, ${pivotX}, ${pivotY}) translate(0, ${translateY})`}
      />
    );
  });
};
