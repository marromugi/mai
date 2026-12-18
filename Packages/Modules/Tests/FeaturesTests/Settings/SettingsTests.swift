import SnapshotTesting
import SwiftUI
import Testing
import Typesetting

@testable import Features

struct SettingsTests {
  /// With nothing remembered, the standard setting, and 「標準に戻す」 dimmed.
  @Test func settingsShowTheStandardSetting() {
    assertSettings(remembering: nil)
  }

  @Test func settingsShowTheRememberedSetting() {
    assertSettings(remembering: "20 36 50")
  }

  /// 「ダーク」 checked in 「カラーテーマ」.
  @Test func settingsShowTheRememberedTheme() {
    assertSettings(remembering: nil, theme: "dark")
  }

  /// 「書体」 reads Inter → 源ノ角ゴシック, and the sample's Latin is set in Inter.
  @Test func settingsShowTheRememberedFontStack() {
    assertSettings(remembering: nil, fontStack: #"{"names":["Inter"]}"#)
  }

  @Test func settingsInDarkMode() {
    assertSettings(remembering: nil, colorScheme: .dark)
  }

  /// The form in a theme's own colors, 「カラーテーマ」 reading its name.
  @Test(arguments: [ColorTheme.tokyoNight, .paperLantern])
  func settingsInATheme(_ theme: ColorTheme) {
    assertSettings(remembering: nil, theme: theme.rawValue, shownIn: theme, named: theme.rawValue)
  }

  /// Every theme with a sample of its colors, the chosen one checked.
  @MainActor
  @Test(arguments: [ColorTheme.system, .tokyoNight, .paperLantern])
  func theThemes(_ theme: ColorTheme) {
    let page = HostedPage(
      NavigationStack { ColorThemeView(theme: .constant(theme)) }
        .colorTheme(theme)
        .environment(\.colorScheme, theme.colorScheme ?? .light))
    assertSnapshot(
      of: page.image(), as: .image(precision: 1, perceptualPrecision: 0.995),
      named: theme.rawValue)
  }

  /// The rest of the list, scrolled to its end.
  @MainActor
  @Test func theLastThemes() throws {
    let page = HostedPage(
      NavigationStack { ColorThemeView(theme: .constant(.system)) }.colorTheme(.system))
    let list = try #require(page.scrollViews.first)
    list.contentOffset.y =
      list.contentSize.height + list.adjustedContentInset.bottom - list.bounds.height
    page.settle()
    assertSnapshot(of: page.image(), as: .image(precision: 1, perceptualPrecision: 0.995))
  }

  @Test func settingsAtTheLargestSize() {
    assertSettings(remembering: nil, size: .accessibility5)
  }
}

/// The settings sheet's content in a 402 × 874 window, reading from a store holding only
/// `remembered` under the default setting's key and `theme` under the theme's.
private func assertSettings(
  remembering remembered: String?,
  theme: String? = nil,
  fontStack: String? = nil,
  colorScheme: ColorScheme = .light,
  size: DynamicTypeSize = .large,
  shownIn shown: ColorTheme = .system,
  named name: String? = nil,
  testName: String = #function
) {
  let suite = "SettingsTests.\(testName)"
  guard let store = UserDefaults(suiteName: suite) else {
    preconditionFailure("The defaults suite \(suite) can't be opened.")
  }
  store.removePersistentDomain(forName: suite)
  if let remembered {
    store.set(remembered, forKey: StoredBodySetting.key)
  }
  if let theme {
    store.set(theme, forKey: ColorTheme.key)
  }
  if let fontStack {
    store.set(fontStack, forKey: StoredFontStack.key)
  }
  let page = HostedPage(
    SettingsView(fonts: FontLibrary(server: nil))
      .defaultAppStorage(store)
      .dynamicTypeSize(size)
      .colorTheme(shown)
      .environment(\.colorScheme, shown.colorScheme ?? colorScheme))
  assertSnapshot(
    of: page.image(), as: .image(precision: 1, perceptualPrecision: 0.995), named: name,
    testName: testName)
}
