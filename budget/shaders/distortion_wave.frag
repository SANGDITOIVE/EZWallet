#version 460 core

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uProgress;
uniform vec2 uOrigin;
uniform float uType;      // 0.0 = vertical (up), 1.0 = horizontal (right), 2.0 = center (ring)
uniform float uAmplitude; // refraction distortion amplitude
uniform float uLensWidth; // width of the liquid lens band
uniform float uAberration;// chromatic aberration offset
uniform float uRimWidth;  // glowing colorful rim width
uniform vec3 uColorA;
uniform vec3 uColorB;
uniform vec3 uColorC;

uniform sampler2D uTexFrom;
uniform sampler2D uTexTo;

out vec4 fragColor;

// Smooth wave ripple perturbation along the wavefront
float waveNoise(vec2 uv, float phase) {
  return sin(uv.x * 11.0 + phase * 5.0) * 0.5
       + cos(uv.y * 9.0 - phase * 4.2) * 0.35
       + sin((uv.x + uv.y) * 16.0 + phase * 6.5) * 0.15;
}

vec3 paletteColor(float t) {
  t = clamp(t, 0.0, 1.0);
  if (t < 0.5) {
    return mix(uColorA, uColorB, t * 2.0);
  }
  return mix(uColorB, uColorC, (t - 0.5) * 2.0);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 safeSize = max(uSize, vec2(1.0));
  vec2 uv = clamp(frag / safeSize, vec2(0.0), vec2(1.0));

  float aspect = safeSize.x / safeSize.y;
  float p = clamp(uProgress, 0.0, 1.0);

  // Subtle anticipation curve envelope: strongest in the middle, zero at rest
  float energy = sin(p * 3.14159265);
  float distField = 0.0;
  vec2 normal = vec2(0.0, -1.0);
  float maxRadius = 1.0;

  if (uType < 0.5) {
    // Vertical wave: opens upward from bottom/source leaning slightly toward origin.x
    float lean = (uv.x - uOrigin.x) * (uv.x - uOrigin.x) * 0.22;
    float baseLine = (1.0 - uv.y);
    distField = baseLine + lean;
    maxRadius = 1.28;
    normal = normalize(vec2((uv.x - uOrigin.x) * 0.35, -1.0));
  } else if (uType < 1.5) {
    // Horizontal wave: opens rightward from left/source leaning toward origin.y
    float lean = (uv.y - uOrigin.y) * (uv.y - uOrigin.y) * 0.22;
    distField = uv.x + lean;
    maxRadius = 1.28;
    normal = normalize(vec2(1.0, (uv.y - uOrigin.y) * 0.35));
  } else {
    // Center radial ring wave expanding from origin
    vec2 diff = (uv - uOrigin) * vec2(aspect, 1.0);
    float d = length(diff);
    vec2 d0 = vec2(max(uOrigin.x, 1.0 - uOrigin.x) * aspect,
                   max(uOrigin.y, 1.0 - uOrigin.y));
    maxRadius = max(length(d0), 0.5) + 0.14;
    distField = d;
    normal = d > 0.0001 ? normalize(diff / vec2(aspect, 1.0)) : vec2(0.0, -1.0);
  }

  float wavePos = p * maxRadius;
  float ripple = waveNoise(uv, p) * 0.018 * energy;
  float signedDist = distField - (wavePos + ripple);

  float halfLens = max(uLensWidth * 0.5, 0.015);
  float band = 1.0 - smoothstep(0.0, halfLens, abs(signedDist));
  float lensCurve = band * band * (3.0 - 2.0 * band);

  // Bend UVs outward near the lens crest
  float dispMag = uAmplitude * lensCurve * energy * sign(signedDist + 0.0001);
  vec2 uvBend = clamp(uv + normal * dispMag, vec2(0.001), vec2(0.999));

  // Soft transition mask: inside wave shows To, outside shows From
  float edgeWidth = max(halfLens * 0.38, 0.012);
  float mask = 1.0 - smoothstep(-edgeWidth, edgeWidth, signedDist);

  // Chromatic aberration along the wave normal
  float ca = uAberration * lensCurve * energy;
  vec2 uvR = clamp(uvBend + normal * ca, vec2(0.001), vec2(0.999));
  vec2 uvB = clamp(uvBend - normal * ca, vec2(0.001), vec2(0.999));

  vec4 fromCol = vec4(
    texture(uTexFrom, uvR).r,
    texture(uTexFrom, uvBend).g,
    texture(uTexFrom, uvB).b,
    texture(uTexFrom, uvBend).a
  );

  vec4 toCol = vec4(
    texture(uTexTo, uvR).r,
    texture(uTexTo, uvBend).g,
    texture(uTexTo, uvB).b,
    texture(uTexTo, uvBend).a
  );

  vec4 color = mix(fromCol, toCol, mask);

  // Colorful refracting rim light
  float rimW = max(uRimWidth, 0.008);
  float rim = exp(-pow(abs(signedDist) / rimW, 1.85)) * energy;
  float colorPhase = fract((uv.x * 0.65 + uv.y * 0.45) + p * 0.8 + signedDist * 2.5);
  vec3 rimTint = paletteColor(colorPhase);

  // Secondary inner sheen halo
  float halo = exp(-pow((signedDist + rimW * 0.7) / (rimW * 2.1), 2.0)) * energy * 0.32;
  vec3 glow = rimTint * (rim * 0.82 + halo);

  // Subtle brightness lift right along the crest
  color.rgb = clamp(color.rgb + glow, 0.0, 1.0);
  color.a = max(color.a, rim * 0.45);

  fragColor = color;
}
