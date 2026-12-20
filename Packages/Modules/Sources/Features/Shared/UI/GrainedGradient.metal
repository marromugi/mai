#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/// A value in 0..<1 that differs from one pixel to the next and is the same on every draw.
static float grainAt(float2 pixel) {
  float3 p = fract(float3(pixel.xyx) * 0.1031);
  p += dot(p, p.yzx + 33.33);
  return fract((p.x + p.y) * p.z);
}

/// A soft gradient that flows from `surface` through `accent` to `highlight`, grained pixel by
/// pixel. `strength` scales how far the colors move from `surface`, and `grainStrength` how far
/// the grain moves a pixel's brightness. `position` and
/// `bounds` are in points, and `scale` is pixels per point. The gradient is laid out from the
/// bottom leading corner in widths of `bounds`, so a band at the bottom shows the same part of it
/// at every height. `time`, in seconds, drifts the flow; the grain stays where it is.
[[ stitchable ]] half4 grainedGradient(
  float2 position, float4 bounds, half4 surface, half4 accent, half4 highlight, float strength,
  float scale, float time, float grainStrength
) {
  const float accentStrength = 0.6;
  const float highlightStrength = 0.7;
  // How far the grain moves a pixel along the gradient, and how far it moves its brightness.
  const float grainInGradient = 0.5;
  const float grainInBrightness = 0.05;

  float2 p = float2(position.x - bounds.x, bounds.y + bounds.w - position.y) / bounds.z;
  float2 pixel = floor(position * scale);
  float grain = grainAt(pixel) - 0.5;
  float otherGrain = grainAt(pixel + 71.3) - 0.5;

  float wave = 0.5 + 0.5 * sin(p.x * 3.4 + p.y * 5.0 + sin(p.x * 2.1 - p.y * 3.0 + time * 0.23) + 0.4 + time * 0.17);
  float inAccent = smoothstep(0.15, 0.95, wave + grain * grainInGradient);
  float glow = 0.5 + 0.5 * sin(p.x * 2.3 - p.y * 4.2 + 2.6 - time * 0.13);
  float inHighlight = smoothstep(0.55, 1.0, glow + otherGrain * grainInGradient);

  half3 color = mix(surface.rgb, accent.rgb, half(inAccent * accentStrength * strength));
  color = mix(color, highlight.rgb, half(inHighlight * highlightStrength * strength));
  color += half(otherGrain * grainInBrightness * grainStrength);
  return half4(saturate(color), 1);
}
