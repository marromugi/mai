import SwiftUI
import UIKit

/// The colors the app's own screens are drawn in.
nonisolated struct Palette: Equatable, Sendable {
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
  /// Controls and links; nil is the app's own accent color.
  var accent: UIColor?
  /// What a grained gradient flows to; nil is `accent`.
  var gradient: UIColor? = nil

  /// iOS's own colors, light or dark as the window is.
  static let system = Palette(
    background: .systemBackground, surface: .secondarySystemBackground, label: .label,
    placeholder: .tertiaryLabel, groupedBackground: .systemGroupedBackground,
    groupedRow: .secondarySystemGroupedBackground, accent: nil)
}

extension Palette {
  /// A theme's colors, each as 0xRRGGBB. `surface` is a step lighter than `background` in a dark
  /// theme and a step darker in a light one, so a grouped list's rows are always the lighter.
  static func theme(
    dark: Bool, background: UInt32, surface: UInt32, label: UInt32, accent: UInt32,
    gradient: UInt32? = nil
  ) -> Palette {
    let background = UIColor(hex: background)
    let surface = UIColor(hex: surface)
    let label = UIColor(hex: label)
    return Palette(
      background: background, surface: surface, label: label,
      placeholder: label.withAlphaComponent(0.3),
      groupedBackground: dark ? background : surface,
      groupedRow: dark ? surface : background,
      accent: UIColor(hex: accent), gradient: gradient.map(UIColor.init(hex:)))
  }
}

extension UIColor {
  fileprivate nonisolated convenience init(hex: UInt32) {
    self.init(
      red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
      blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
  }
}

extension View {
  /// Shows this view and what it presents in `palette`: its text in the palette's label color,
  /// lighter text that color faded, and its controls in the palette's accent.
  func palette(_ palette: Palette) -> some View {
    environment(\.palette, palette)
      // Nil leaves the style unset, which no `foregroundStyle` does: lists draw their headers,
      // footers, and values differently once any style is set.
      .foregroundColor(palette == .system ? nil : Color(uiColor: palette.label))
      .tint(palette.accent.map(Color.init(uiColor:)))
  }
}

extension Color {
  /// `color` of the palette the view it is drawn in is shown in.
  static func palette(_ color: KeyPath<Palette, UIColor> & Sendable) -> Color {
    Color(uiColor: .palette(color))
  }
}

extension UIColor {
  /// `color` of the palette the view it is drawn in is shown in. One color for each `color`, so
  /// text set in it twice is set in the same color. The color resolves on any thread.
  static func palette(_ color: KeyPath<Palette, UIColor> & Sendable) -> UIColor {
    if let made = paletteColors[color] { return made }
    let made = UIColor { @Sendable traits in
      traits.palette[keyPath: color].resolvedColor(with: traits)
    }
    paletteColors[color] = made
    return made
  }

  private static var paletteColors: [KeyPath<Palette, UIColor>: UIColor] = [:]
}

extension UITraitCollection {
  nonisolated var palette: Palette { self[PaletteTrait.self] }
}

extension UIMutableTraits {
  var palette: Palette {
    get { self[PaletteTrait.self] }
    set { self[PaletteTrait.self] = newValue }
  }
}

nonisolated private enum PaletteTrait: UITraitDefinition {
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
