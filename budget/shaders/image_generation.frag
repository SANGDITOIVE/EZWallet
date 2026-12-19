#version 460 core

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;
uniform float uProgress;   // 0.0 = crisp captured photo, 1.0 = full churning pixel mosaic
uniform float uPreset;     // 0.0 = pixels-organic, 1.0 = pixels-mechanic, 2.0 = sweep-gradient
uniform float uPixelScale; // base pixel block size in logical pixels
uniform vec3 uColorA;
uniform vec3 uColorB;
uniform vec3 uColorC;

uniform sampler2D uTexPhoto;

out vec4 fragColor;

float hash21(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float valueNoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(
    mix(hash21(i + vec2(0.0, 0.0)), hash21(i + vec2(1.0, 0.0)), u.x),
    mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
    u.y
  );
}

float fbm(vec2 p) {
  float v = 0.0;
  float a = 0.5;
  v += a * valueNoise(p); p *= 2.03; a *= 0.5;
  v += a * valueNoise(p); p *= 2.01; a *= 0.5;
  v += a * valueNoise(p);
  return v;
}

vec3 palette(float t) {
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
  float p = clamp(uProgress, 0.0, 1.0);
  float t = uTime;

  vec3 photoCrisp = texture(uTexPhoto, uv).rgb;

  // Compute grid cell count matching the widget size for square mosaic tiles.
  float cellPx = max(uPixelScale, 6.0);
  vec2 grid = max(safeSize / cellPx, vec2(6.0));
  vec2 cell = floor(uv * grid);
  vec2 cellUv = (cell + 0.5) / grid;
  vec2 localUv = fract(uv * grid);

  // Subtle gap bevel inside mosaic pixels for crisp tactile depth.
  vec2 edgeDist = min(localUv, 1.0 - localUv);
  float tileMask = smoothstep(0.03, 0.14, min(edgeDist.x, edgeDist.y));

  float cellSeed = hash21(cell);
  float organicField = fbm(cellUv * 4.2 + vec2(t * 0.42, -t * 0.28));

  vec3 mosaicCol = photoCrisp;
  float dissolveMask = 0.0;
  float highlightGlow = 0.0;

  if (uPreset < 0.5) {
    // Preset 0: pixels-organic (default Libraries.dev img-fx feel)
    // Organic fBM wavefront dissolves the crisp photo into churning glowing pixels.
    float threshold = (organicField * 0.65 + cellSeed * 0.35);
    dissolveMask = smoothstep(threshold - 0.18, threshold + 0.12, p * 1.25);

    // Subtle organic UV jitter for the mosaic cells while generating
    float churnPhase = t * 2.8 + cellSeed * 18.0 + organicField * 6.0;
    float pulse = 0.5 + 0.5 * sin(churnPhase);
    vec2 blockUv = clamp(cellUv + vec2(sin(churnPhase * 0.5), cos(churnPhase * 0.4)) * (0.004 * dissolveMask), vec2(0.001), vec2(0.999));
    vec3 blockSample = texture(uTexPhoto, blockUv).rgb;

    float colorT = fract(organicField * 1.35 + t * 0.22 + cellSeed * 0.35);
    vec3 energyTint = palette(colorT);

    // Blend real sampled pixel photo tone with vibrant churning mosaic palette
    float tintMix = clamp(0.32 + 0.48 * pulse, 0.0, 0.85) * dissolveMask;
    float lum = dot(blockSample, vec3(0.299, 0.587, 0.114));
    vec3 stylized = mix(blockSample * (0.72 + 0.45 * pulse), energyTint * (0.55 + 0.78 * lum), tintMix);

    // Twinkling active AI cells
    float sparkle = pow(max(0.0, sin(t * 5.2 + cellSeed * 37.0)), 6.0);
    highlightGlow = sparkle * dissolveMask * 0.55;

    // Gentle dark grid groove so individual mosaic blocks feel crisp
    mosaicCol = stylized * (0.82 + 0.18 * tileMask) + energyTint * highlightGlow;

    // Leading dissolving border halo
    float frontier = 1.0 - smoothstep(0.0, 0.22, abs((p * 1.25) - threshold));
    mosaicCol += palette(fract(colorT + 0.25)) * frontier * 0.38 * sin(p * 3.14159265);
  } else if (uPreset < 1.5) {
    // Preset 1: pixels-mechanic (horizontal scanlines + crisp stepped tiles)
    float scanY = fract(t * 0.55);
    float distScan = abs(cellUv.y - scanY);
    float rowOrder = (1.0 - cellUv.y) * 0.55 + cellSeed * 0.45;
    dissolveMask = smoothstep(rowOrder - 0.14, rowOrder + 0.08, p * 1.2);

    float stepTick = floor(t * 7.5 + cellSeed * 8.0);
    float cellFlicker = hash21(cell + vec2(stepTick, -stepTick * 0.5));
    vec3 blockSample = texture(uTexPhoto, cellUv).rgb;
    vec3 techTint = palette(fract(cellUv.x * 0.7 + stepTick * 0.07));

    vec3 quantized = floor(blockSample * 5.0 + 0.5) / 5.0;
    mosaicCol = mix(quantized, techTint * (0.45 + 0.65 * cellFlicker), 0.58 * dissolveMask);
    mosaicCol *= (0.76 + 0.24 * tileMask);

    float scanBeam = exp(-distScan * 22.0) * dissolveMask;
    mosaicCol += uColorC * scanBeam * 0.65;
  } else {
    // Preset 2: sweep-gradient (smooth shimmering diagonal AI sweep + soft mosaic)
    float sweep = uv.x * 0.55 + uv.y * 0.45;
    dissolveMask = smoothstep(sweep - 0.25, sweep + 0.15, p * 1.35);

    vec3 blockSample = texture(uTexPhoto, mix(uv, cellUv, 0.72 * dissolveMask)).rgb;
    float gradPhase = fract(sweep * 1.2 - t * 0.45);
    vec3 sheen = palette(gradPhase);

    mosaicCol = mix(blockSample, sheen * (0.52 + 0.55 * dot(blockSample, vec3(0.3, 0.59, 0.11))), 0.62 * dissolveMask);
    float waveBand = exp(-pow((sweep - fract(t * 0.5)) / 0.14, 2.0)) * dissolveMask;
    mosaicCol += sheen * waveBand * 0.42;
  }

  // Final blended color between crisp captured photo and churning mosaic.
  vec3 finalRgb = mix(photoCrisp, mosaicCol, dissolveMask);

  // Subtle scan-frame vignette while processing so UI overlays stay legible.
  vec2 centered = uv - 0.5;
  float vig = smoothstep(0.35, 0.85, length(centered)) * p * 0.26;
  finalRgb *= (1.0 - vig);

  fragColor = vec4(clamp(finalRgb, 0.0, 1.0), 1.0);
}
