#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;
uniform float uHaze;
uniform float uGrain;
uniform float uLight;
uniform float uEnergy;
uniform float uOpacity;
uniform vec3 uColor0;
uniform vec3 uColor1;
uniform vec3 uColor2;
uniform vec3 uColor3;

out vec4 fragColor;

float cbrtfSafe(float x) {
  return sign(x) * pow(max(abs(x), 1e-6), 1.0 / 3.0);
}

vec3 srgbToLinear(vec3 c) {
  vec3 safeC = max(c, vec3(0.0));
  vec3 lo = safeC / 12.92;
  vec3 hi = pow(max((safeC + 0.055) / 1.055, vec3(1e-6)), vec3(2.4));
  return mix(lo, hi, step(vec3(0.04045), safeC));
}

vec3 linearToSrgb(vec3 c) {
  vec3 safeC = clamp(c, 0.0, 1.0);
  vec3 lo = safeC * 12.92;
  vec3 hi = 1.055 * pow(max(safeC, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055;
  return mix(lo, hi, step(vec3(0.0031308), safeC));
}

vec3 rgbToOklab(vec3 c) {
  vec3 lin = srgbToLinear(c);
  float l = 0.41222147 * lin.r + 0.53633254 * lin.g + 0.05144599 * lin.b;
  float m = 0.21190350 * lin.r + 0.68069955 * lin.g + 0.10739696 * lin.b;
  float s = 0.08830246 * lin.r + 0.28171884 * lin.g + 0.62997870 * lin.b;
  float l_ = cbrtfSafe(l);
  float m_ = cbrtfSafe(m);
  float s_ = cbrtfSafe(s);
  return vec3(
    0.21045426 * l_ + 0.79361779 * m_ - 0.00407205 * s_,
    1.97799850 * l_ - 2.42859221 * m_ + 0.45059371 * s_,
    0.02590404 * l_ + 0.78277177 * m_ - 0.80867577 * s_
  );
}

vec3 oklabToRgb(vec3 lab) {
  float l_ = lab.x + 0.39633778 * lab.y + 0.21580376 * lab.z;
  float m_ = lab.x - 0.10556135 * lab.y - 0.06385417 * lab.z;
  float s_ = lab.x - 0.08948418 * lab.y - 1.29148555 * lab.z;
  float l = l_ * l_ * l_;
  float m = m_ * m_ * m_;
  float s = s_ * s_ * s_;
  return linearToSrgb(vec3(
    +4.07674166 * l - 3.30771159 * m + 0.23096993 * s,
    -1.26843800 * l + 2.60975740 * m - 0.34131940 * s,
    -0.00419609 * l - 0.70341861 * m + 1.70761470 * s
  ));
}

float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

float triDither(vec2 px) {
  float r1 = hash12(px);
  float r2 = hash12(px + vec2(17.3, 41.9));
  return (r1 + r2 - 1.0);
}

vec3 permute3(vec3 x) {
  return mod(((x * 34.0) + 1.0) * x, 289.0);
}

float snoise(vec2 v) {
  const vec4 C = vec4(
    0.211324865405187,
    0.366025403784439,
    -0.577350269189626,
    0.024390243902439
  );
  vec2 i = floor(v + dot(v, C.yy));
  vec2 x0 = v - i + dot(i, C.xx);
  vec2 i1 = (x0.x > x0.y) ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
  vec4 x12 = x0.xyxy + C.xxzz - vec4(i1, 0.0, 0.0);
  i = mod(i, 289.0);
  vec3 p = permute3(permute3(i.y + vec3(0.0, i1.y, 1.0)) + i.x + vec3(0.0, i1.x, 1.0));
  vec3 m = max(0.5 - vec3(dot(x0, x0), dot(x12.xy, x12.xy), dot(x12.zw, x12.zw)), 0.0);
  m = m * m;
  m = m * m;
  vec3 x = 2.0 * fract(p * C.www) - 1.0;
  vec3 h = abs(x) - 0.5;
  vec3 ox = floor(x + 0.5);
  vec3 a0 = x - ox;
  m *= 1.79284291400159 - 0.85373472095314 * (a0 * a0 + h * h);
  vec3 g;
  g.x = a0.x * x0.x + h.x * x0.y;
  g.yz = a0.yz * x12.xz + h.yz * x12.yw;
  return 130.0 * dot(m, g);
}

float fbm(vec2 p) {
  float val = 0.0;
  float amp = 0.52;
  mat2 rot = mat2(0.80, -0.60, 0.60, 0.80);
  for (int i = 0; i < 4; i++) {
    val += amp * (snoise(p) * 0.5 + 0.5);
    p = rot * p * 2.04 + vec2(13.1, 7.7);
    amp *= 0.5;
  }
  return val;
}

vec3 evalM1Fluid(vec2 p, float t, float energyBoost) {
  float n = snoise(p * 1.1 + vec2(t * 0.35, -t * 0.25));
  float ang = n * (1.35 + 0.25 * energyBoost);
  mat2 rot = mat2(cos(ang), -sin(ang), sin(ang), cos(ang));
  vec2 wp = rot * p;

  vec2 q0 = vec2(-0.70, -0.45) + 0.35 * vec2(cos(t * 0.7), sin(t * 0.5));
  vec2 q1 = vec2(0.55, 0.35) + 0.40 * vec2(sin(t * 0.6), cos(t * 0.8));
  vec2 q2 = vec2(-0.35, 0.50) + 0.38 * vec2(cos(t * 0.9 + 1.5), sin(t * 0.5 + 1.1));
  vec2 q3 = vec2(0.65, -0.45) + 0.32 * vec2(sin(t * 0.5 + 2.4), cos(t * 0.7 + 2.0));

  float w0 = 1.0 / (0.25 + dot(wp - q0, wp - q0) * 1.8);
  float w1 = 1.0 / (0.20 + dot(wp - q1, wp - q1) * (2.1 - 0.4 * energyBoost));
  float w2 = 1.0 / (0.22 + dot(wp - q2, wp - q2) * 1.9);
  float w3 = 1.0 / (0.24 + dot(wp - q3, wp - q3) * 2.0);
  float sum = w0 + w1 + w2 + w3;

  return (
    rgbToOklab(uColor0) * w0 +
    rgbToOklab(uColor1) * w1 +
    rgbToOklab(uColor2) * w2 +
    rgbToOklab(uColor3) * w3
  ) / sum;
}

vec3 applyEtherealVeil(vec3 baseLab, float smoke, float fogMod, float energyBoost) {
  vec3 mistDark = mix(rgbToOklab(uColor2), rgbToOklab(uColor3), fogMod);
  mistDark.x = clamp(mistDark.x + 0.16 + 0.05 * energyBoost, 0.0, 0.94);
  mistDark.yz *= 0.68;

  // In Light mode: enrich chroma and add subtle tonal depth so the veil stands out cleanly.
  vec3 mistLight = mix(rgbToOklab(uColor1), rgbToOklab(uColor2), fogMod);
  mistLight.x = clamp(mistLight.x - 0.06, 0.40, 0.82);
  mistLight.yz *= 1.16;

  vec3 mistColor = mix(mistDark, mistLight, uLight);
  float strength = clamp(smoke * (mix(0.54, 0.66, uLight) + 0.12 * energyBoost) * uHaze, 0.0, 0.92);
  return mix(baseLab, mistColor, strength);
}

void main() {
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 safeSize = max(uSize, vec2(1.0));
  vec2 p = (fragCoord * 2.0 - safeSize) / min(safeSize.x, safeSize.y);

  // M1-B Ethereal Veil with B6 Harmonic Ripple motion
  float t = uTime * 0.32;
  float wave = sin(p.x * 2.8 + t * 1.3) * cos(p.y * 2.4 - t * 1.1);
  vec3 baseLab = evalM1Fluid(p + vec2(wave * 0.18), t, uEnergy);

  float fog1 = fbm(p * 1.7 + vec2(wave * 0.45 + t * 0.2, -t * 0.15));
  float fog2 = fbm(p * 2.9 + vec2(-t * 0.2, wave * 0.55) + fog1);
  float smoke = smoothstep(
    0.08,
    0.76,
    clamp((fog1 * 0.5 + fog2 * 0.55) * (0.85 + 0.28 * wave) - 0.16, 0.0, 1.0)
  );

  vec3 finalLab = applyEtherealVeil(baseLab, smoke, fog2, uEnergy);
  vec3 rgb = oklabToRgb(finalLab);

  // Triangular dithering prevents 8-bit gradient banding; film grain stays subtle.
  rgb += triDither(fragCoord) * mix(1.0 / 255.0, 0.020, uGrain);
  rgb = clamp(rgb, 0.0, 1.0);

  fragColor = vec4(rgb * uOpacity, uOpacity);
}
