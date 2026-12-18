import SwiftUI
internal import Typesetting

extension EnvironmentValues {
  /// How the text in this subtree is set: its base sizes every role, and its line height and
  /// tracking set the body. Set by a writing's own pages and by the settings' sample line.
  @Entry var bodySetting: BodySetting = .standard
  /// The body's line height at base 16, drawn in place of `bodySetting`'s; nil draws that one.
  @Entry var drawnLineHeight: CGFloat?
}

extension View {
  /// Draws this subtree's body at `lineHeight`, at base 16. Changed in an animation, it is drawn
  /// at each value on the way.
  func drawingLineHeight(_ lineHeight: CGFloat) -> some View {
    modifier(DrawnLineHeight(lineHeight: lineHeight))
  }
}

private struct DrawnLineHeight: ViewModifier, Animatable {
  var lineHeight: CGFloat

  var animatableData: CGFloat {
    get { lineHeight }
    set { lineHeight = newValue }
  }

  func body(content: Content) -> some View {
    content.environment(\.drawnLineHeight, lineHeight)
  }
}

/// The type scale for the environment's Dynamic Type size, body setting, and drawn line height.
@propertyWrapper
struct EnvironmentTypeScale: DynamicProperty {
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize
  @Environment(\.bodySetting) private var bodySetting
  @Environment(\.drawnLineHeight) private var drawnLineHeight

  var wrappedValue: TypeScale {
    TypeScale(dynamicTypeSize, body: bodySetting, bodyLineHeight: drawnLineHeight)
  }
}
