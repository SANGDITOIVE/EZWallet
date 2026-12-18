#version 460 core

#include <flutter/runtime_effect.glsl>

// Light Rays — ported directly from SenUI (https://senui.app/components/light-rays/)
uniform vec2 R;
uniform vec2 K;
uniform vec2 O;
uniform float T;
uniform float I;
uniform float Z;
uniform vec3 BG;
uniform vec3 C0;
uniform vec3 C1;
uniform vec3 C2;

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
  float s = 0.0;
  float a = 0.5;
  for (int i = 0; i < 3; i++) {
    s += a * n(p);
    p = p * 2.07 + vec2(3.1, 7.7);
    a *= 0.5;
  }
  return s / 0.875;
}

vec3 pal(float x) {
  float y = clamp(x, 0.0, 1.0) * 2.0;
  if (y < 1.0) return mix(C0, C1, y);
  return mix(C1, C2, y - 1.0);
}

void main() {
  vec2 raw = FlutterFragCoord().xy;
  vec2 fc = vec2(raw.x, R.y - raw.y);
  vec2 u = fc / R;
  vec2 w = vec2(cos(T), sin(T));
  float a = R.x / R.y;

  vec2 d = vec2((u.x - O.x) * a, u.y - O.y);
  vec2 c = vec2((0.5 - O.x) * a, 0.35 - O.y);
  float r = length(d);
  float t = atan(d.x, -d.y);
  float m = atan(c.x, -c.y);

  float s = t + 0.035 * sin(T + K.x) + 0.015 * sin(2.0 * T + r * 3.0);
  float y = pow(
    n(vec2(s * 13.0 + K.y, 0.6 * w.x)) * 0.65 +
    n(vec2(s * 29.0 + K.x, 0.6 * w.y + 3.0)) * 0.35,
    2.5
  ) * 2.4;

  float k = 1.0 - smoothstep(0.45, 1.35, abs(t - m));
  float f = 1.0 / (1.0 + r * r * 1.6);
  float z = fb(u * vec2(a, 1.0) * 2.5 + w * 0.5 + K);

  vec3 L = pal(r * 0.7) * I * k * (f * y * mix(1.0, 0.3 + 1.4 * z, Z) + exp(-r * 2.2) * 0.45 + Z * 0.12 * z * f);
  vec3 v = pow(clamp(L, 0.0, 1.0), vec3(0.4545));
  v = clamp(v + (h(fc + T * 61.0) - 0.5) / 255.0, 0.0, 1.0);
  float alpha = max(v.r, max(v.g, v.b));
  vec3 outRgb = clamp(v + BG * (1.0 - alpha), 0.0, 1.0);
  fragColor = vec4(outRgb, 1.0);
}
