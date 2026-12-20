import SwiftUI
import UIKit

/// The colors the app is shown in. The raw value is what the chosen theme is remembered as under
/// `key`; anything else stored reads as `.system`.
enum ColorTheme: String, CaseIterable, Identifiable {
  case system
  case light
  case dark
  case tokyoNight
  case midnightCafe
  case deepForest
  case inkStone
  case velvetPlum
  case nightAquarium
  case emberGlow
  case neonRain
  case paperLantern
  case sakuraRain
  case morningMist
  case matchaLatte
  case lemonSherbet
  case lavenderHaze
  case seaGlass
  case apricotTea

  static let key = "colorTheme"

  /// iOS's own colors.
  static let standard: [ColorTheme] = [.system, .light, .dark]
  static let darkThemes = allCases.filter { $0.shade == .dark }
  static let lightThemes = allCases.filter { $0.shade == .light }

  var id: Self { self }

  var title: String {
    switch self {
    case .system: "システムに合わせる"
    case .light: "ライト"
    case .dark: "ダーク"
    case .tokyoNight: "Tokyo Night"
    case .midnightCafe: "Midnight Café"
    case .deepForest: "Deep Forest"
    case .inkStone: "Ink Stone"
    case .velvetPlum: "Velvet Plum"
    case .nightAquarium: "Night Aquarium"
    case .emberGlow: "Ember Glow"
    case .neonRain: "Neon Rain"
    case .paperLantern: "Paper Lantern"
    case .sakuraRain: "Sakura Rain"
    case .morningMist: "Morning Mist"
    case .matchaLatte: "Matcha Latte"
    case .lemonSherbet: "Lemon Sherbet"
    case .lavenderHaze: "Lavender Haze"
    case .seaGlass: "Sea Glass"
    case .apricotTea: "Apricot Tea"
    }
  }

  /// Unspecified follows the device's own setting.
  var userInterfaceStyle: UIUserInterfaceStyle {
    switch self {
    case .system: .unspecified
    case .light: .light
    case .dark: .dark
    default: shade == .dark ? .dark : .light
    }
  }

  /// Nil follows the device's own setting.
  var colorScheme: ColorScheme? {
    ColorScheme(userInterfaceStyle)
  }

  var palette: Palette {
    guard let colors, let shade else { return .system }
    return .theme(
      dark: shade == .dark, background: colors.background, surface: colors.surface,
      label: colors.label, accent: colors.accent, gradient: gradient)
  }

  /// What the theme's grained gradients flow to, as 0xRRGGBB, where its accent is too close to
  /// its background to show.
  private var gradient: UInt32? {
    switch self {
    case .inkStone: 0xDDE6FF
    default: nil
    }
  }

  private enum Shade {
    case dark
    case light
  }

  /// Whether the theme's own colors are light on dark or dark on light; nil with iOS's colors.
  private var shade: Shade? {
    switch self {
    case .system, .light, .dark: nil
    case .tokyoNight, .midnightCafe, .deepForest, .inkStone, .velvetPlum, .nightAquarium,
      .emberGlow, .neonRain:
      .dark
    case .paperLantern, .sakuraRain, .morningMist, .matchaLatte, .lemonSherbet, .lavenderHaze,
      .seaGlass, .apricotTea:
      .light
    }
  }

  /// The theme's own colors, each as 0xRRGGBB; nil with iOS's colors. The label and the accent
  /// each stand at 4.5 to 1 or more against the background and the surface.
  private var colors: (background: UInt32, surface: UInt32, label: UInt32, accent: UInt32)? {
    switch self {
    case .system, .light, .dark: nil
    case .tokyoNight: (0x1A1B26, 0x24283B, 0xC0CAF5, 0x7AA2F7)
    case .midnightCafe: (0x1F1A17, 0x2B2420, 0xE6D9C8, 0xD19A66)
    case .deepForest: (0x17201B, 0x202B25, 0xD5E0D3, 0x8FBF8F)
    case .inkStone: (0x000000, 0x141414, 0xDCDCDC, 0xA0A0A0)
    case .velvetPlum: (0x211824, 0x2D2231, 0xE4D6E6, 0xC58FD0)
    case .nightAquarium: (0x0F1F24, 0x172B31, 0xCFE5E8, 0x5CC1CF)
    case .emberGlow: (0x1E1A19, 0x2A2422, 0xECDCD2, 0xE8804F)
    case .neonRain: (0x1B1D22, 0x262A31, 0xD4D9E2, 0xF06FA8)
    case .paperLantern: (0xF6F0E0, 0xEBE3CF, 0x3B3228, 0x985518)
    case .sakuraRain: (0xFBF1F3, 0xF3E2E6, 0x4A3A40, 0x96526B)
    case .morningMist: (0xEEF2F5, 0xE0E7EC, 0x2F3A45, 0x446B8B)
    case .matchaLatte: (0xEEF1E4, 0xE1E6D3, 0x37412E, 0x576D35)
    case .lemonSherbet: (0xFBF7DC, 0xF1ECC6, 0x413C22, 0x7B6913)
    case .lavenderHaze: (0xF3F0FA, 0xE6E0F3, 0x3C3550, 0x6C5A9D)
    case .seaGlass: (0xE9F5F2, 0xD8EBE6, 0x2A4440, 0x2C7366)
    case .apricotTea: (0xFCEFE4, 0xF4DFCD, 0x4A3526, 0x96532B)
    }
  }
}

extension View {
  /// Shows the whole window this view is in, every sheet presented in it included, in `theme`.
  func colorTheme(_ theme: ColorTheme) -> some View {
    palette(theme.palette)
      .background(WindowStyle(style: theme.userInterfaceStyle, palette: theme.palette))
  }
}

/// Sets the style and palette of the window it is in, which every sheet follows. A sheet takes
/// neither from the view that presents it: `preferredColorScheme` going back to nil leaves an open
/// sheet as it was (#41), and a palette in the environment stops at the sheet's edge.
private struct WindowStyle: UIViewRepresentable {
  let style: UIUserInterfaceStyle
  let palette: Palette

  func makeUIView(context: Context) -> StylingView {
    StylingView()
  }

  func updateUIView(_ view: StylingView, context: Context) {
    view.look = Look(style: style, palette: palette)
  }

  struct Look: Equatable {
    var style = UIUserInterfaceStyle.unspecified
    var palette = Palette.system
  }

  final class StylingView: UIView {
    var look = Look() {
      didSet { if look != oldValue { apply() } }
    }

    override func didMoveToWindow() {
      super.didMoveToWindow()
      apply()
    }

    private func apply() {
      window?.overrideUserInterfaceStyle = look.style
      window?.traitOverrides.palette = look.palette
    }
  }
}
