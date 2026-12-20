import SwiftUI

/// A background that flows from `base` through the accent color to `highlight`, grained pixel by
/// pixel; the palette's `gradient` stands in for the accent where it has one. `strength` scales how far the colors move from `base`, and `grain` how far the grain moves
/// a pixel's brightness: both 1 under the page in the typesetting mode, less behind text. When `drifts`, the flow moves slowly, and stands still
/// under Reduce Motion.
struct GrainedGradient: View {
  var base: KeyPath<Palette, UIColor> & Sendable = \.surface
  var highlight: KeyPath<Palette, UIColor> & Sendable = \.background
  var strength: Double = 1
  var grain: Double = 1
  var drifts = false
  @Environment(\.displayScale) private var displayScale
  @Environment(\.palette) private var palette
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var start = Date.now

  private var flowsTo: Color {
    (palette.gradient ?? palette.accent).map(Color.init(uiColor:)) ?? .accentColor
  }

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30, paused: !drifts || reduceMotion)) { timeline in
      let time = drifts && !reduceMotion ? timeline.date.timeIntervalSince(start) : 0
      Rectangle()
        .fill(
          ShaderLibrary.bundle(.module).grainedGradient(
            .boundingRect, .color(.palette(base)), .color(flowsTo),
            .color(.palette(highlight)), .float(strength), .float(displayScale), .float(time),
            .float(grain)))
    }
  }
}
