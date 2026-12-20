#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static float voiceGrainAt(float2 pixel) {
  float3 p = fract(float3(pixel.xyx) * 0.1031);
  p += dot(p, p.yzx + 33.33);
  return fract((p.x + p.y) * p.z);
}

/// How far below a ribbon's upper edge `p` is, in heights of the bounds: the edge lies at `base`
/// and swings by `swing` along the width.
static float belowEdge(float2 p, float base, float swing, float turns, float phase) {
  float edge = base + swing * sin(p.x * turns + phase)
    + swing * 0.45 * sin(p.x * turns * 1.9 - phase * 1.3 + 1.7);
  return p.y - edge;
}

/// Ribbons that flow across the bounds over nothing, each running between two of `first`,
/// `second` and `third` along the width, crisp at its upper edge and
/// fading downward, with a fine line nearer `highlight` along the edges, grained pixel by pixel. They
/// swing further the louder `level` is, from 0 to 1. `time`, in seconds, moves them along;
/// `scale` is pixels per point. The color returned is premultiplied.
[[ stitchable ]] half4 voiceWave(
  float2 position, float4 bounds, half4 first, half4 second, half4 third, half4 highlight,
  float level, float time, float scale
) {
  float2 p = (position - bounds.xy) / bounds.zw;
  float grain = voiceGrainAt(floor(position * scale)) - 0.5;
  float swing = 0.035 + 0.13 * level;
  float lift = 0.05 * level;

  float below[3] = {
    belowEdge(p, 0.50 - lift, swing, 4.2, time * 0.55),
    belowEdge(p, 0.60 - lift, swing * 0.8, 3.1, 2.0 - time * 0.4),
    belowEdge(p, 0.70 - lift, swing * 0.6, 5.3, 4.1 + time * 0.7),
  };
  float fade[3] = {0.2, 0.16, 0.13};
  float strength[3] = {0.45, 0.6, 0.75};

  half3 colors[3] = {first.rgb, second.rgb, third.rgb};
  half3 rgb = half3(0);
  half alpha = 0;
  for (int index = 0; index < 3; index++) {
    float d = below[index] + grain * 0.035;
    half inside = half(smoothstep(0.0, 0.012, d) * exp(-max(d, 0.0) / fade[index]) * strength[index]);
    half along = half(0.5 + 0.5 * sin(p.x * 2.6 + float(index) * 2.1 + time * 0.3));
    half3 color = mix(colors[index], colors[(index + 1) % 3], along);
    rgb = rgb * (1 - inside) + color * inside;
    alpha = alpha * (1 - inside) + inside;
    half line = half(exp(-abs(below[index]) * bounds.w * 1.1) * 0.5);
    rgb = rgb * (1 - line) + mix(color, highlight.rgb, half(0.7)) * line;
    alpha = alpha * (1 - line) + line;
  }
  return half4(rgb, alpha);
}
