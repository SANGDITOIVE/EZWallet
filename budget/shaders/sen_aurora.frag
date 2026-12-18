#version 460 core

#include <flutter/runtime_effect.glsl>

// Aurora Glow — ported directly from SenUI (https://senui.app/components/aurora/)
uniform vec2 R;
uniform vec2 K;
uniform float T;
uniform float B;
uniform float I;
uniform vec3 BG;
uniform vec3 C0;
uniform vec3 C1;
uniform vec3 C2;
uniform vec3 C3;

out vec4 fragColor;

float h(vec2 p) {
  vec3 q = fract(p.xyx * 0.1031);
  q += dot(q, q.yzx + 33.33);
  return fract((q.x + q.y) * q.z);
}

float n(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(
    mix(h(i), h(i + vec2(1.0, 0.0)), f.x),
    mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x),
    f.y
  );
}

vec3 pal(float x) {
  float y = clamp(x, 0.0, 1.0) * 3.0;
  if (y < 1.0) return mix(C0, C1, y);
  if (y < 2.0) return mix(C1, C2, y - 1.0);
  return mix(C2, C3, y - 2.0);
}

void main() {
  vec2 raw = FlutterFragCoord().xy;
  vec2 fc = vec2(raw.x, R.y - raw.y);
  vec2 u = fc / R;
  vec2 w = vec2(cos(T), sin(T));
  float x = u.x * R.x / R.y;
  vec3 L = vec3(0.0);

  for (int k = 0; k < 5; k++) {
    float f = float(k);
    if (f >= B) break;
    float s = f * 1.7 + K.x;
    float t = B > 1.0 ? f / (B - 1.0) : 0.5;
    float c = 0.24 + 0.38 * t
      + 0.09 * sin(x * 1.2 + T + s)
      + 0.05 * sin(x * 2.7 - 2.0 * T + s * 1.9)
      + 0.14 * (n(vec2(x * 0.9 + s, f * 4.0) + w * 0.6) - 0.5);
    float d = u.y - c;
    float e = d < 0.0 ? exp(-d * d * 600.0) : exp(-d * (4.5 + 3.0 * t));
    float r = 0.3 + 0.7 * n(vec2(x * 24.0 + s * 9.0 + 1.3 * w.x, f * 7.0 + 1.3 * w.y));
    float m = smoothstep(0.15, 0.85, n(vec2(x * 0.8 - s, f * 3.0 + K.y) + w * 0.45));
    L += pal(t * 0.75 + max(d, 0.0) * 1.3) * e * r * m * (0.6 + 0.4 * t);
  }

  L *= I * smoothstep(0.0, 0.2, u.y) * (1.0 - smoothstep(0.75, 1.0, u.y));
  vec3 s = pow(clamp(L, 0.0, 1.0), vec3(0.4545));
  s = clamp(s + (h(fc + T * 61.0) - 0.5) / 255.0, 0.0, 1.0);
  float a = max(s.r, max(s.g, s.b));
  vec3 outRgb = clamp(s + BG * (1.0 - a), 0.0, 1.0);
  fragColor = vec4(outRgb, 1.0);
}
