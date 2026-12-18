#version 460 core

#include <flutter/runtime_effect.glsl>

// Leaf Shade Wall — ported directly from SenUI (https://senui.app/components/leaf-shade/)
uniform vec2 R;
uniform vec2 K;
uniform float T;
uniform float D;
uniform float B;
uniform float W;
uniform float Z;
uniform vec3 C0;
uniform vec3 C1;

out vec4 fragColor;

float h(vec2 p) {
  vec3 q = fract(p.xyx * 0.1031);
  q += dot(q, q.yzx + 33.33);
  return fract((q.x + q.y) * q.z);
}

vec3 h3(vec2 p) {
  vec3 q = fract(p.xyx * vec3(0.1031, 0.103, 0.0973));
  q += dot(q, q.yxz + 33.33);
  return fract((q.xxy + q.yzz) * q.zyx);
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

float canopy(vec2 p, float soft, float k) {
  p += W * vec2(0.07 * sin(T + p.y * 0.35 + k), 0.04 * sin(2.0 * T + p.x * 0.3 + k));
  vec2 g = floor(p);
  vec2 f = fract(p);
  float s = 0.0;
  for (int y = -1; y <= 1; y++) {
    for (int x = -1; x <= 1; x++) {
      vec2 e = vec2(float(x), float(y));
      vec2 id = g + e;
      vec3 r = h3(id + K + k * 13.0);
      float m = 0.6 * n(id * 0.21 + K + k * 5.0) + 0.4 * n(id * 0.5 - K);
      if (r.z > smoothstep(0.9 - D, 1.25 - D, m)) continue;
      float a = r.x * 6.2832 + W * 0.45 * sin(T * floor(1.0 + r.y * 3.0) + r.z * 6.2832);
      vec2 c = f - (e + 0.5 + (r.xy - 0.5) * 0.7);
      c = mat2(cos(a), -sin(a), sin(a), cos(a)) * c;
      float L = 0.5 + 0.25 * r.y;
      float w = L * 0.4 * (1.0 + 0.45 * clamp(c.x / L, -1.0, 1.0));
      float d = (length(vec2(c.x / L, c.y / w)) - 1.0) * min(L, w);
      d = min(d, max(abs(c.y) - 0.015, abs(c.x + L + 0.1) - 0.12));
      s = max(s, 1.0 - smoothstep(-soft, soft, d));
    }
  }
  return s;
}

void main() {
  vec2 raw = FlutterFragCoord().xy;
  vec2 fc = vec2(raw.x, R.y - raw.y);
  vec2 u = fc / R;
  vec2 p = (fc - 0.5 * R) / R.y * 6.5 / Z;

  float far = canopy(p * 0.7 + vec2(3.1, 1.7), 0.03 + B * 0.2, 1.0);
  float near = canopy(p, 0.01 + B * 0.1, 0.0);
  float sh = max(near, far * 0.55);

  float wash = 0.5 * n(p * 2.3 + K) + 0.5 * n(p * 9.0 - K);
  vec3 wall = C0 * (0.94 + 0.08 * wash);
  vec3 lit = wall * (1.04 + 0.08 * (u.x + u.y - 1.0));
  vec3 dark = mix(wall * 0.92, C1, 0.78);
  vec3 c = mix(lit, dark, sh * 0.9);
  c += (h(fc) - 0.5) * 0.03;
  fragColor = vec4(clamp(c, 0.0, 1.0), 1.0);
}
