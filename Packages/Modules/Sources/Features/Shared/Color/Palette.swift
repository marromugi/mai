import SwiftUI
import UIKit

/// The colors the app's own screens are drawn in.
struct Palette: Equatable {
  /// A page.
  var background: UIColor
  /// What sits a step above a page: a bar, a control.
  var surface: UIColor
  /// Text.
  var label: UIColor
  /// What an empty field reads until it is typed in.
  var placeholder: UIColor
  /// Under a grouped list.
  var groupedBackground: UIColor
  /// A row of a grouped list.
  var groupedRow: UIColor

  /// iOS's own colors, light or dark as the window is.
  static let system = Palette(
    background: .systemBackground, surface: .secondarySystemBackground, label: .label,
    placeholder: .tertiaryLabel, groupedBackground: .systemGroupedBackground,
    groupedRow: .secondarySystemGroupedBackground)
}

extension Color {
  /// `color` of the palette the view it is drawn in is shown in.
  static func palette(_ color: KeyPath<Palette, UIColor>) -> Color {
    Color(uiColor: .palette(color))
  }
}

extension UIColor {
  /// `color` of the palette the view it is drawn in is shown in. One color for each `color`, so
  /// text set in it twice is set in the same color.
  static func palette(_ color: KeyPath<Palette, UIColor>) -> UIColor {
    if let made = paletteColors[color] { return made }
    let made = UIColor { traits in traits.palette[keyPath: color].resolvedColor(with: traits) }
    paletteColors[color] = made
    return made
  }

  private static var paletteColors: [KeyPath<Palette, UIColor>: UIColor] = [:]
}

extension UITraitCollection {
  var palette: Palette { self[PaletteTrait.self] }
}

extension UIMutableTraits {
  var palette: Palette {
    get { self[PaletteTrait.self] }
    set { self[PaletteTrait.self] = newValue }
  }
}

private enum PaletteTrait: UITraitDefinition {
  static let defaultValue = Palette.system
  static let affectsColorAppearance = true
}

private struct PaletteKey: UITraitBridgedEnvironmentKey {
  static let defaultValue = Palette.system

  static func read(from traits: UITraitCollection) -> Palette {
    traits.palette
  }

  static func write(to traits: inout any UIMutableTraits, value: Palette) {
    traits.palette = value
  }
}

extension EnvironmentValues {
  var palette: Palette {
    get { self[PaletteKey.self] }
    set { self[PaletteKey.self] = newValue }
  }
}
