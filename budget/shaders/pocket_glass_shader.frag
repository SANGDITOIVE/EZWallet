#version 460 core

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;
uniform float uBrightness;

out vec4 fragColor;

void main() {
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 uv = (fragCoord * 2.0 - uSize) / max(min(uSize.x, uSize.y), 1.0);
  float t = uTime * 0.05;
  float lineWidth = 0.002;

  vec3 color = vec3(0.0);
  for (int j = 0; j < 3; j++) {
    for (int i = 0; i < 5; i++) {
      float fi = float(i);
      float fj = float(j);
      float denom = abs(
        fract(t - 0.01 * fj + fi * 0.01) * 5.0 - length(uv) + mod(uv.x + uv.y, 0.2)
      );
      float val = lineWidth * (fi * fi) / max(denom, 0.0001);
      if (j == 0) {
        color.r += val;
      } else if (j == 1) {
        color.g += val;
      } else {
        color.b += val;
      }
    }
  }

  color *= uBrightness;
  fragColor = vec4(clamp(color, 0.0, 1.0), 1.0);
}
