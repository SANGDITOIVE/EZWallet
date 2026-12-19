#version 460 core

#include <flutter/runtime_effect.glsl>

// Faithful Flutter GLSL port of Libraries.dev `distortion-waves` (MIT, Jakub Antalik)
uniform vec2 uSize;
uniform vec2 uOrigin;
uniform float uSpine;
uniform float uRadius;
uniform float uSquash;
uniform float uTime;
uniform float uEnergy;
uniform float uSwell;
uniform float uGravity;
uniform float uGlow;
uniform float uClearRadius;
uniform float uRim;
uniform float uTilt;
uniform float uRing;
uniform float uHold;
uniform float uLaunched;
uniform float uHairClearRadius;
uniform float uSame;
uniform float uHasCleared;
uniform float uAmplitude;
uniform float uLensWidth;
uniform float uAberration;
uniform float uBlur;
uniform float uBlurAhead;
uniform float uBlurBehind;
uniform float uLead;
uniform float uTail;
uniform float uStrength;
uniform float uRimWidth;
uniform float uRimSoftness;
uniform float uCorner;
uniform float uUneven;
uniform float uPulse;
uniform float uHairW;
uniform float uHairO;
uniform float uHairWhite;
uniform vec3 uPal0;
uniform vec3 uPal1;
uniform vec3 uPal2;
uniform vec3 uPal3;
uniform vec3 uPal4;
uniform vec3 uPal5;
uniform vec3 uPal6;
uniform vec3 uAhead;
uniform vec3 uBehind;
uniform float uOverlayOnly;

uniform sampler2D uC0;
uniform sampler2D uCBlur;
uniform sampler2D uR0;
uniform sampler2D uRBlur;

out vec4 fragColor;

const float COVER_ZONE = 60.0;
const float PI = 3.14159265;

float hash1(float s, float t, float e) {
  float v = sin(s * t + e) * 43758.5453;
  return v - floor(v);
}

float dither(vec2 p) {
  return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))) - 0.5;
}

float heldAt(vec2 p) {
  if (uHold <= 0.0) return 1.0;
  return smoothstep(uHold * 0.9, uHold * 1.8, length(p - uOrigin));
}

// Returns vec4(d, n.x, n.y, g) and outputs q/raw
float fieldAt(vec2 p, out vec2 outN, out vec2 outQ, out vec2 outRaw, out float outG) {
  vec2 raw = p - uOrigin;
  float cs = cos(uTilt);
  float sn = sin(uTilt);
  vec2 q = vec2(cs * raw.x + sn * raw.y, -sn * raw.x + cs * raw.y);
  float mx = q.x * uSquash;
  vec2 v = vec2(max(abs(mx) - uSpine, 0.0), q.y);
  float l = max(length(v), 0.001);
  vec2 grad = vec2(v.x * sign(q.x) * uSquash, v.y) / l;
  float g = max(length(grad), 0.001);
  float bend;
  if (uRing > 0.5) {
    float a = atan(q.y, q.x);
    bend = 0.62 * sin(2.0 * a + uTime * 1.1) + 0.38 * sin(3.0 * a - uTime * 1.5 + 1.7);
  } else {
    float s = mx * 0.0058;
    bend = 0.62 * sin(s + uTime * 1.1) + 0.38 * sin(s * 2.1 - uTime * 1.5 + 1.7);
  }
  vec2 n = grad / g;
  outN = vec2(cs * n.x - sn * n.y, sn * n.x + cs * n.y);
  outQ = q;
  outRaw = raw;
  outG = g;
  return (l - uRadius) / g + uSwell * bend;
}

vec3 sampleProgressive(int which, vec2 s, float tBlur) {
  vec2 uv = clamp(s, vec2(0.5), uSize - 0.5) / uSize;
  if (which == 0) {
    vec3 sharp = texture(uC0, uv).rgb;
    if (tBlur <= 0.001) return sharp;
    vec3 blurred = texture(uCBlur, uv).rgb;
    return mix(sharp, blurred, tBlur);
  } else {
    vec3 sharp = texture(uR0, uv).rgb;
    if (tBlur <= 0.001) return sharp;
    vec3 blurred = texture(uRBlur, uv).rgb;
    return mix(sharp, blurred, tBlur);
  }
}

// 5-sample spectral chromatic aberration (exact Libraries.dev weights)
vec3 lensed(int which, vec2 s, vec2 split, float tBlur) {
  if (dot(split, split) < 0.0625) {
    return sampleProgressive(which, s, tBlur);
  }
  vec3 o = vec3(0.0);
  o += sampleProgressive(which, s + split * -1.0, tBlur) * vec3(0.571, 0.0, 0.0);
  o += sampleProgressive(which, s + split * -0.5, tBlur) * vec3(0.343, 0.206, 0.0);
  o += sampleProgressive(which, s,                tBlur) * vec3(0.086, 0.588, 0.086);
  o += sampleProgressive(which, s + split *  0.5, tBlur) * vec3(0.0, 0.206, 0.343);
  o += sampleProgressive(which, s + split *  1.0, tBlur) * vec3(0.0, 0.0, 0.571);
  return o;
}

// Continuous iOS-style squircle signed distance field
float continuousRectSDF(vec2 p, vec2 halfSize, float radius) {
  float a = min(radius * 1.528665, min(halfSize.x, halfSize.y));
  vec2 q = abs(p) - (halfSize - a);
  if (q.x <= 0.0 || q.y <= 0.0) {
    return max(abs(p.x) - halfSize.x, abs(p.y) - halfSize.y);
  }
  const float n = 3.26;
  vec2 u = max(q / max(a, 0.001), vec2(0.0001));
  float norm = pow(pow(u.x, n) + pow(u.y, n), 1.0 / n);
  vec2 gg = pow(u / max(norm, 0.0001), vec2(n - 1.0));
  return (norm - 1.0) * a / max(length(gg), 0.001);
}

vec2 perimeterAt(vec2 p, vec2 halfSize, float r) {
  float ex = max(halfSize.x - r, 0.0);
  float ey = max(halfSize.y - r, 0.0);
  float arc = 0.5 * PI * r;
  float P = 4.0 * (ex + ey + arc);
  float ax = abs(p.x);
  float ay = abs(p.y);
  if (ax > ex && ay > ey) {
    vec2 v = p - vec2(sign(p.x) * ex, sign(p.y) * ey);
    float a;
    float base;
    if (p.x >= 0.0 && p.y < 0.0) {
      a = atan(v.x, -v.y);
      base = ex;
    } else if (p.x >= 0.0) {
      a = atan(v.y, v.x);
      base = ex + arc + 2.0 * ey;
    } else if (p.y >= 0.0) {
      a = atan(-v.x, v.y);
      base = 3.0 * ex + 2.0 * arc + 2.0 * ey;
    } else {
      a = atan(-v.y, -v.x);
      base = 3.0 * ex + 3.0 * arc + 4.0 * ey;
    }
    return vec2(base + r * clamp(a, 0.0, 0.5 * PI), P);
  }
  bool sideHit = ax > ex ? true : (ay > ey ? false : (halfSize.x - ax) < (halfSize.y - ay));
  if (sideHit) {
    return vec2(p.x >= 0.0 ? ex + arc + (p.y + ey) : 3.0 * ex + 3.0 * arc + 2.0 * ey + (ey - p.y), P);
  }
  return vec2(p.y < 0.0 ? (p.x >= 0.0 ? p.x : P + p.x) : ex + 2.0 * arc + 2.0 * ey + (ex - p.x), P);
}

// 7 animated Gaussian rim lumps matching Libraries.dev Dt()
float rimThickness(float s, float P, float moveAmt) {
  float t = 0.08;
  for (int i = 0; i < 7; i++) {
    float c = float(i);
    float u = hash1(c, 12.9898, 1.3);
    float h = hash1(c, 78.233, 4.1);
    float f = hash1(c, 39.425, 2.7);
    float lw = P * (c + 0.35 * u) / 7.0 + uTime * (-22.0 + 44.0 * h) * (1.0 + 2.0 * moveAmt);
    float lx = max(P / 7.0 * (0.2 + 0.25 * f), 1.0);
    float ld = (0.25 + 0.3 * moveAmt) * sin(uTime * (1.1 + 1.2 * u) * (1.0 + moveAmt) + c * 2.4);
    float lz = (0.2 + 2.6 * h) * (1.0 + ld);
    float ds = s - lw;
    ds -= P * floor(ds / max(P, 1.0) + 0.5);
    float k = ds / lx;
    t += lz * exp(-k * k);
  }
  return t / 1.0498;
}

vec3 palByIndex(int idx) {
  if (idx == 0) return uPal0;
  if (idx == 1) return uPal1;
  if (idx == 2) return uPal2;
  if (idx == 3) return uPal3;
  if (idx == 4) return uPal4;
  if (idx == 5) return uPal5;
  return uPal6;
}

vec3 paletteAt(float u) {
  float x = fract(u) * 7.0;
  int i = int(floor(x));
  if (i > 6) i = 6;
  int j = (i == 6) ? 0 : (i + 1);
  float m = fract(x);
  m = m * m * (3.0 - 2.0 * m);
  return mix(palByIndex(i), palByIndex(j), m);
}

vec3 oklabToSRGB(vec3 c) {
  float l = c.x + 0.3963377774 * c.y + 0.2158037573 * c.z;
  float m = c.x - 0.1055613458 * c.y - 0.0638541728 * c.z;
  float s = c.x - 0.0894841775 * c.y - 1.2914855480 * c.z;
  l = l * l * l;
  m = m * m * m;
  s = s * s * s;
  vec3 lin = clamp(vec3(
    4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
    -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
    -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
  ), 0.0, 1.0);
  vec3 low = 12.92 * lin;
  vec3 high = 1.055 * pow(lin, vec3(1.0 / 2.4)) - 0.055;
  return mix(low, high, step(vec3(0.0031308), lin));
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec2 safeSize = max(uSize, vec2(1.0));

  vec2 n;
  vec2 q;
  vec2 raw;
  float g;
  float d = fieldAt(p, n, q, raw, g);
  float held = heldAt(p);

  float own = (uOverlayOnly > 0.5) ? 0.0 : 1.0;
  vec3 col = vec3(0.0);

  if (own > 0.5) {
    // ─── The two screens, through the liquid lens swell ───
    vec2 s = p;
    vec2 split = vec2(0.0);
    if (uEnergy > 0.0001 || uGravity > 0.0001) {
      float u = d / max(uLensWidth * (d > 0.0 ? 0.85 : 1.5), 1.0);
      float lift = exp(-u * u);
      float r = max(length(raw), 1.0);
      vec2 swollen = n * uEnergy * uAmplitude * lift * held;
      vec2 inward = raw / r;
      s = p - swollen + inward * uGravity * exp(-r / 900.0) * held;
      split = (swollen - inward * uGravity * exp(-r / 240.0) * held) * uAberration;
    }

    // Progressive blur mask (asymmetric ahead vs behind)
    float bu = d / max(d > 0.0 ? uBlurAhead : uBlurBehind, 1.0);
    float blurAmt = uEnergy * exp(-bu * bu) * held;
    float tBlur = clamp(blurAmt, 0.0, 1.0);
    tBlur = tBlur * tBlur * (3.0 - 2.0 * tBlur);

    float cover = 1.0;
    if (uHasCleared > 0.5) {
      cover = 0.0;
    } else if (uLaunched > 0.5) {
      cover = smoothstep(-COVER_ZONE, COVER_ZONE, d);
    }

    if (uSame > 0.5) {
      col = lensed(0, s, split, tBlur);
    } else {
      bool showRevealed = (uLaunched > 0.5) && (d <= COVER_ZONE + 6.0) && (cover < 1.0);
      if (showRevealed) {
        col = lensed(1, s, split, tBlur);
      }
      if (cover > 0.0) {
        col = mix(col, lensed(0, s, split, tBlur), cover);
      }
    }
  }

  // ─── The iridescent OKLab color band, uneven rim & shimmering hairline ───
  vec2 c = p - safeSize * 0.5;
  float inset = max(-continuousRectSDF(c, safeSize * 0.5, uCorner), 0.0);
  bool nearEdge = uRim > 0.0 && inset < max(uRimWidth * 2.2 * (1.0 + 1.9 * uUneven), uHairW * 0.5 + 0.75);

  if (uGlow <= 0.0 && !nearEdge) {
    float dn = dither(p) / 255.0;
    fragColor = vec4((col + dn) * own, own);
    return;
  }

  bool ring = uRing > 0.5;
  float turn = atan(q.y, q.x);
  float along = q.x * 0.0068;
  float lobes = ring
    ? 0.5 + 0.5 * sin(2.0 * turn + uTime * 1.4) * cos(turn - uTime * 0.7 + 1.2)
    : 0.5 + 0.5 * sin(along * 1.3 + uTime * 1.4) * cos(along * 0.6 - uTime * 0.7 + 1.2);

  float bandA = 0.0;
  if (uGlow > 0.0 && d < uLead) {
    if (d >= 0.0) {
      float k = 1.0 - d / max(uLead, 1.0);
      bandA = k * k * k * (k * (k * 6.0 - 15.0) + 10.0);
    } else {
      bandA = pow(1.0 - clamp(-d / max(uTail * mix(0.6, 1.3, lobes), 1.0), 0.0, 1.0), 2.3);
    }
    bandA *= uGlow * uStrength * mix(0.6, 1.0, exp(-inset / 140.0)) * held;
  }

  float aroundA = atan(c.y / safeSize.y, c.x / safeSize.x);
  float rimA = 0.0;
  float hairA = 0.0;
  float shimmer = 0.5;

  if (nearEdge) {
    vec2 edge = perimeterAt(c, safeSize * 0.5, uCorner);
    float thickness = 1.0;
    if (uUneven > 0.0) {
      float moveAmt = clamp(uEnergy, 0.0, 1.0);
      thickness = max(1.0 + (rimThickness(edge.x, edge.y, moveAmt) - 1.0) * uUneven, 0.04);
    }
    float hk = inset / max(uRimWidth * thickness, 0.5);
    float hug = exp(-hk * hk);
    float reached = 1.0 - smoothstep(-uLead * 0.7, uLead * 0.5, d);
    float kept = smoothstep(-uRimSoftness, uRimSoftness, d + (uRadius - uClearRadius) / g);
    shimmer = 0.5 + 0.5 * sin(uTime * 3.4 - edge.x / max(edge.y, 1.0) * 4.0 * PI);
    rimA = hug * reached * kept * uRim * mix(1.0, 0.7 + 0.3 * shimmer, uPulse);

    if (uHairW > 0.0) {
      float line = 1.0 - smoothstep(uHairW * 0.5, uHairW * 0.5 + 0.75, inset);
      float hairKept = smoothstep(-uRimSoftness, uRimSoftness, d + (uRadius - uHairClearRadius) / g);
      hairA = line * reached * hairKept * uRim * uHairO
        * mix(0.5, 1.0, smoothstep(0.1, 1.5, thickness))
        * mix(1.0, 0.55 + 0.45 * shimmer, uPulse);
    }
  }

  float a = 1.0 - (1.0 - bandA) * (1.0 - rimA);
  float total = 1.0 - (1.0 - a) * (1.0 - hairA);
  if (total <= 0.0005) {
    float dn = dither(p) / 255.0;
    fragColor = vec4((col + dn) * own, own);
    return;
  }

  float flow = 0.62 + (ring ? turn / (2.0 * PI) : along * 0.2) + uTime * 0.13 + d * 0.0015 + (ring ? 0.0 : 0.05 * sin(q.y * 0.009 + uTime));
  vec3 lab = paletteAt(flow);
  lab = mix(lab, uAhead, 0.5 * exp(-pow((d - 30.0) / 50.0, 2.0)));
  lab = mix(lab, uBehind, 0.5 * exp(-pow((d + 84.0) / 72.0, 2.0)));
  lab.yz *= 1.22;
  // Crisp luminous white crest right along the wavefront
  lab = mix(lab, vec3(0.99, 0.0, 0.0), 0.7 * exp(-pow((d + 8.0) / 26.0, 2.0)));

  vec3 rimLab = paletteAt(aroundA / (2.0 * PI) + uTime * (0.12 + 0.25 * uPulse) + inset * 0.0012);
  rimLab.yz *= 1.1;
  lab = mix(lab, rimLab, rimA / (rimA + bandA + 0.0001));

  vec3 rgb = oklabToSRGB(lab);
  if (hairA > 0.0) {
    vec3 hair = mix(oklabToSRGB(rimLab), vec3(1.0), uHairWhite * (0.5 + 0.5 * shimmer));
    rgb = (rgb * a * (1.0 - hairA) + hair * hairA) / total;
  }

  float noise = dither(p) * 2.0 / 255.0;
  float over = clamp(total + noise, 0.0, 1.0);
  vec3 outRgb = col * own * (1.0 - over) + clamp(rgb + noise, 0.0, 1.0) * over;
  float outA = 1.0 - (1.0 - own) * (1.0 - over);
  fragColor = vec4(outRgb, outA);
}
