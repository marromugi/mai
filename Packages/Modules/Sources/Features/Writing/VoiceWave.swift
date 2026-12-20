import SwiftUI

/// Ribbons of the theme's gradient color and the colors 70° of hue to each side of it that flow across the view over nothing, swinging
/// further the louder `level` is, from 0 to 1. They stand still under Reduce Motion.
struct VoiceWave: View, Animatable {
  var level: Double
  @Environment(\.displayScale) private var displayScale
  @Environment(\.palette) private var palette
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var start = Date.now

  var animatableData: Double {
    get { level }
    set { level = newValue }
  }

  /// The theme's gradient color with its hue turned by `degrees`, as vivid as the more vivid of
  /// it and `least`; a color with no hue of its own stays as it is.
  private func color(turned degrees: Double, least: CGFloat = 0.55) -> Color {
    let base = palette.gradient ?? palette.accent ?? UIColor(Color.accentColor)
    let resolved = base.resolvedColor(with: UITraitCollection.current)
    var hue: CGFloat = 0
    var saturation: CGFloat = 0
    var brightness: CGFloat = 0
    var alpha: CGFloat = 0
    guard resolved.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha),
      saturation > 0.12
    else { return Color(uiColor: resolved) }
    let turned = (hue + degrees / 360).truncatingRemainder(dividingBy: 1)
    return Color(
      hue: turned < 0 ? turned + 1 : turned, saturation: max(saturation, least),
      brightness: max(brightness, 0.8))
  }

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
      let time = reduceMotion ? 0 : timeline.date.timeIntervalSince(start)
      Rectangle()
        .fill(
          ShaderLibrary.bundle(.module).voiceWave(
            .boundingRect, .color(color(turned: -70)), .color(color(turned: 0)),
            .color(color(turned: 70)), .color(.white), .float(level),
            .float(time), .float(displayScale)))
    }
    .accessibilityHidden(true)
  }
}
