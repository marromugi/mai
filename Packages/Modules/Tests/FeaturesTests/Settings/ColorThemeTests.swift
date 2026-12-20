import SwiftUI
import Testing
import UIKit

@testable import Features

struct ColorThemeTests {
  /// The theme is remembered under this key and as these values; changing either forgets it.
  @Test func isRememberedByName() {
    #expect(ColorTheme.key == "colorTheme")
    #expect(
      ColorTheme.allCases.map(\.rawValue) == [
        "system", "light", "dark",
        "tokyoNight", "midnightCafe", "deepForest", "inkStone", "velvetPlum", "nightAquarium",
        "emberGlow", "neonRain",
        "paperLantern", "sakuraRain", "morningMist", "matchaLatte", "lemonSherbet", "lavenderHaze",
        "seaGlass", "apricotTea",
      ])
  }

  /// Every theme is in one group of the list, and each group's are light or dark as it says.
  /// Ink Stone, whose accent is too close to its background, has a colour of its own for
  /// gradients; a theme without one has none.
  @Test func inkStoneHasItsOwnGradientColour() {
    #expect(ColorTheme.inkStone.palette.gradient != nil)
    #expect(ColorTheme.inkStone.palette.gradient != ColorTheme.inkStone.palette.accent)
    #expect(ColorTheme.tokyoNight.palette.gradient == nil)
  }

  @Test func everyThemeIsListedOnce() {
    #expect(
      ColorTheme.standard + ColorTheme.darkThemes + ColorTheme.lightThemes == ColorTheme.allCases)
    #expect(ColorTheme.darkThemes.allSatisfy { $0.userInterfaceStyle == .dark })
    #expect(ColorTheme.lightThemes.allSatisfy { $0.userInterfaceStyle == .light })
    #expect(ColorTheme.standard.allSatisfy { $0.palette == .system })
    #expect((ColorTheme.darkThemes + ColorTheme.lightThemes).allSatisfy { $0.palette != .system })
  }

  /// The app's root is shown in the remembered theme; with `system`, nothing remembered, or any
  /// other value, it follows the device (unspecified).
  @MainActor
  @Test(
    arguments: [
      ("dark", UIUserInterfaceStyle.dark), ("light", .light), ("system", .unspecified),
      ("tokyoNight", .dark), ("paperLantern", .light),
      (nil, .unspecified), ("", .unspecified), ("Dark", .unspecified), ("sepia", .unspecified),
    ] as [(String?, UIUserInterfaceStyle)])
  func rootShowsTheRememberedTheme(_ remembered: String?, _ style: UIUserInterfaceStyle) throws {
    let suite = "ColorThemeTests.\(remembered ?? "nothing")"
    let store = try #require(UserDefaults(suiteName: suite))
    store.removePersistentDomain(forName: suite)
    if let remembered {
      store.set(remembered, forKey: ColorTheme.key)
    }
    let directory = FileManager.default.temporaryDirectory.appending(
      path: "ColorThemeTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    defer { try? FileManager.default.removeItem(at: directory) }
    let page = HostedPage(
      RootView(
        store: FileWritingStore(directory: directory),
        photoStore: PhotoStore(directory: directory.appending(path: "Photos"))
      ).defaultAppStorage(store))
    let root = try #require(page.child(UIHostingController<AnyView>.self))
    #expect(root.view.window?.overrideUserInterfaceStyle == style)
  }

  /// Changed while the app is shown, the window turns with each theme and takes its palette, back
  /// to the device's own appearance and iOS's colors included.
  @MainActor
  @Test func theWindowFollowsAChangedTheme() async throws {
    let suite = "ColorThemeTests.changed"
    let store = try #require(UserDefaults(suiteName: suite))
    store.removePersistentDomain(forName: suite)
    let directory = FileManager.default.temporaryDirectory.appending(
      path: "ColorThemeTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    defer { try? FileManager.default.removeItem(at: directory) }
    let page = HostedPage(
      RootView(
        store: FileWritingStore(directory: directory),
        photoStore: PhotoStore(directory: directory.appending(path: "Photos"))
      ).defaultAppStorage(store))
    let window = try #require(page.child(UIHostingController<AnyView>.self)?.view.window)

    for (theme, style) in [
      (ColorTheme.dark, UIUserInterfaceStyle.dark), (.system, .unspecified), (.light, .light),
      (.tokyoNight, .dark), (.paperLantern, .light), (.dark, .dark), (.system, .unspecified),
    ] {
      store.set(theme.rawValue, forKey: ColorTheme.key)
      try await page.settle { window.overrideUserInterfaceStyle == style }
      #expect(window.overrideUserInterfaceStyle == style, "\(theme)")
      #expect(window.traitCollection.palette == theme.palette, "\(theme)")
    }
  }
}
