#version 460 core

#include <flutter/runtime_effect.glsl>

// Dither Gradient — ported directly from SenUI (https://senui.app/components/dither-gradient/)
uniform vec2 R;
uniform vec2 K;
uniform vec2 P;
uniform float T;
uniform float S;
uniform float A;
uniform float M;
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

float fb(vec2 p) {
  return 0.55 * n(p) + 0.3 * n(p * 2.03 + 7.1) + 0.15 * n(p * 4.1 + 3.3);
}

float bayer8(vec2 q) {
  vec2 m = mod(q, 8.0);
  float b = 0.0;

  float x0 = mod(floor(m.x), 2.0);
  float y0 = mod(floor(m.y), 2.0);
  b += (2.0 * abs(x0 - y0) + y0) * 16.0;

  float x1 = mod(floor(m.x * 0.5), 2.0);
  float y1 = mod(floor(m.y * 0.5), 2.0);
  b += (2.0 * abs(x1 - y1) + y1) * 4.0;

  float x2 = mod(floor(m.x * 0.25), 2.0);
  float y2 = mod(floor(m.y * 0.25), 2.0);
  b += (2.0 * abs(x2 - y2) + y2) * 1.0;

  return (b + 0.5) / 64.0;
}

vec3 pickColor(float idx) {
  if (idx < 0.5) return C0;
  if (idx < 1.5) return C1;
  if (idx < 2.5) return C2;
  return C3;
}

void main() {
  vec2 raw = FlutterFragCoord().xy;
  vec2 fc = vec2(raw.x, R.y - raw.y);
  vec2 q = floor(fc / S);
  vec2 c = (q + 0.5) * S;
  float a = R.x / R.y;
  vec2 u = c / R;
  vec2 p = vec2((u.x - 0.5) * a, u.y - 0.5);
  vec2 w = vec2(cos(T), sin(T));

  float f = (fb(p * 1.6 + w * 0.6 + K) + fb(p * 2.2 - w.yx * 0.5 + K.yx)) * 0.5;
  float g;
  if (M > 0.5 && M < 1.5) {
    vec2 m = vec2(0.22 * a * cos(T + K.x), 0.12 * sin(2.0 * T));
    g = 1.15 - length(p - m) * 1.9 + 0.35 * (f - 0.5);
  } else if (M >= 1.5) {
    g = smoothstep(0.25, 0.75, f) * 1.1 - 0.05 + 0.15 * (u.y - 0.5);
  } else {
    g = 0.5 + 0.32 * sin(p.x * 2.4 + p.y * 1.2 + (f - 0.5) * 7.0 + T) + 0.55 * (u.y - 0.5);
  }

  vec2 d = (c - P) / R.y;
  g += A * 0.55 * exp(-dot(d, d) * 14.0);

  float v = clamp(g, 0.0, 1.0) * 3.0 + bayer8(q) - 0.5;
  float idx = clamp(floor(v + 0.5), 0.0, 3.0);
  fragColor = vec4(pickColor(idx), 1.0);
}
