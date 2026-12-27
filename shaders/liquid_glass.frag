#include <flutter/runtime_effect.glsl>

// SkinAI v4.0 — Apple iOS 26 Liquid Glass Optical Refraction Fragment Shader
// Runs natively on Impeller GPU (Android APK / iOS) via ImageFilter.shader.
// Automatically falls back to multi-layer Gaussian optical blur on Web CanvasKit.

uniform vec2 uSize;
uniform float uRadius;
uniform sampler2D uTexture;

out vec4 fragColor;

float sdRoundedBox(vec2 p, vec2 b, float r) {
  vec2 q = abs(p) - b + vec2(r);
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

void main() {
  vec2 fragCoord = FlutterFragCoord().xy;
  vec2 uv = fragCoord / max(uSize, vec2(1.0));

  vec2 halfSize = uSize * 0.5;
  vec2 p = fragCoord - halfSize;
  float r = min(uRadius, min(halfSize.x, halfSize.y));

  float d = sdRoundedBox(p, halfSize, r);

  // Compute smooth bevel normal near curved glass edge (within ~22px of border)
  float edgeBand = 22.0;
  float edgeFactor = clamp(1.0 - (-d / edgeBand), 0.0, 1.0);
  float curve = edgeFactor * edgeFactor;

  vec2 eps = vec2(1.5, 0.0);
  vec2 grad = vec2(
    sdRoundedBox(p + eps.xy, halfSize, r) - sdRoundedBox(p - eps.xy, halfSize, r),
    sdRoundedBox(p + eps.yx, halfSize, r) - sdRoundedBox(p - eps.yx, halfSize, r)
  );
  vec2 normal = length(grad) > 0.0001 ? normalize(grad) : vec2(0.0);

  // Optical edge refraction + subtle RGB chromatic dispersion
  vec2 refractOffset = -normal * (curve * 10.0) / max(uSize, vec2(1.0));
  vec2 chromaOffset = -normal * (curve * 1.8) / max(uSize, vec2(1.0));

  // Soft 9-tap frosted glass dispersion sample
  vec2 px = vec2(2.6) / max(uSize, vec2(1.0));
  vec2 baseUv = clamp(uv + refractOffset, vec2(0.002), vec2(0.998));

  vec3 col = vec3(0.0);
  col.r = texture(uTexture, clamp(baseUv + chromaOffset, vec2(0.002), vec2(0.998))).r * 0.40;
  col.g = texture(uTexture, baseUv).g * 0.40;
  col.b = texture(uTexture, clamp(baseUv - chromaOffset, vec2(0.002), vec2(0.998))).b * 0.40;

  col += texture(uTexture, clamp(baseUv + vec2( px.x,  px.y), vec2(0.002), vec2(0.998))).rgb * 0.15;
  col += texture(uTexture, clamp(baseUv + vec2(-px.x,  px.y), vec2(0.002), vec2(0.998))).rgb * 0.15;
  col += texture(uTexture, clamp(baseUv + vec2( px.x, -px.y), vec2(0.002), vec2(0.998))).rgb * 0.15;
  col += texture(uTexture, clamp(baseUv + vec2(-px.x, -px.y), vec2(0.002), vec2(0.998))).rgb * 0.15;

  // Directional top-left & bottom-right Fresnel specular sheen
  vec2 lightDir = normalize(vec2(-0.72, -0.69));
  float specTop = pow(max(dot(-normal, lightDir), 0.0), 2.5) * curve * 0.32;
  float specBot = pow(max(dot(normal, lightDir), 0.0), 3.0) * curve * 0.16;

  // Subtle milky-ivory liquid glass tint for calm readability
  vec3 glassTint = mix(col, vec3(0.975, 0.985, 0.968), 0.24);
  glassTint += vec3(specTop + specBot);

  fragColor = vec4(clamp(glassTint, 0.0, 1.0), 1.0);
}
