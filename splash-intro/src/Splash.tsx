import React from "react";
import { AbsoluteFill } from "remotion";
import { Background } from "./components/Background";
import { RainbowBeam } from "./components/RainbowBeam";
import { Wallet } from "./components/Wallet";

export const Splash: React.FC = () => {
  return (
    <AbsoluteFill>
      <Background />
      <RainbowBeam />
      <Wallet />
    </AbsoluteFill>
  );
};
