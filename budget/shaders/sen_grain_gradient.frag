#version 460 core

#include <flutter/runtime_effect.glsl>

// Grainy Gradient — ported directly from SenUI (https://senui.app/components/grain-gradient/)
uniform vec2 R;
uniform vec2 K;
uniform float T;
uniform float G;
uniform float F;
uniform float S;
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
  float a = R.x / R.y;
  vec2 p = vec2((u.x - 0.5) * a, u.y - 0.5);

  float x;
  if (S > 0.5 && S < 1.5) {
    vec2 c = vec2(0.22 * a * cos(T + K.x), 0.18 * sin(T + K.y));
    x = length(p - c) / (0.6 * length(vec2(a, 1.0)));
  } else if (S >= 1.5) {
    x = 0.05 + 0.9 * (u.y + 0.1 * sin(p.x * 3.0 + T + K.x) + 0.05 * sin(p.x * 5.3 - 2.0 * T + K.y));
  } else {
    float g = 0.8 + 0.3 * sin(T) + K.x;
    vec2 d = vec2(cos(g), sin(g));
    x = dot(p, d) / (abs(d.x) * a + abs(d.y)) + 0.5;
  }

  x += 0.04 * sin(p.x * 4.0 + p.y * 3.0 + 2.0 * T + K.y);
  vec3 v = pow(pal(x), vec3(0.4545));

  float f = floor(T / 6.2831853 * F);
  vec2 q = fc + vec2(f * 13.7, f * 7.3);
  float l = dot(v, vec3(0.3, 0.59, 0.11));
  v += G * (h(q) + h(q + 71.3) - 1.0) * 0.2 * (1.0 - 0.6 * abs(l - 0.5) * 2.0)
     + (h(fc + f) - 0.5) / 255.0;
  fragColor = vec4(clamp(v, 0.0, 1.0), 1.0);
}
