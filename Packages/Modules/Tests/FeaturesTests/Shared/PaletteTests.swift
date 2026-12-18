import SwiftUI
import Testing
import UIKit

@testable import Features

struct PaletteTests {
  /// A palette in the environment colors SwiftUI's views and the UIKit views they hold alike.
  @MainActor
  @Test func aPaletteInTheEnvironmentColorsBothKinds() throws {
    var palette = Palette.system
    palette.background = UIColor(red: 1, green: 0, blue: 0, alpha: 1)
    let page = HostedPage(
      VStack(spacing: 0) {
        Color.palette(\.background)
        UIKitFill()
      }
      .ignoresSafeArea()
      .environment(\.palette, palette))
    let image = page.image()
    #expect(try image.pixel(x: 200, y: 200) == [255, 0, 0, 255])
    #expect(try image.pixel(x: 200, y: 650) == [255, 0, 0, 255])
  }

  /// Each of the palette's colors is one color however often it is asked for, and not another's.
  @MainActor
  @Test func eachOfThePalettesColorsIsOneColor() {
    #expect(UIColor.palette(\.label) === UIColor.palette(\.label))
    #expect(UIColor.palette(\.label) !== UIColor.palette(\.background))
  }

  /// A palette color resolves off the main thread, where SwiftUI resolves colors while it animates.
  @MainActor
  @Test func aPaletteColorResolvesOffTheMainThread() async {
    let red = UIColor(red: 1, green: 0, blue: 0, alpha: 1)
    var palette = Palette.system
    palette.background = red
    let traits = UITraitCollection { $0.palette = palette }
    #expect(await resolve(.palette(\.background), with: traits) == red)
  }

  /// With no palette set, iOS's own colors.
  @MainActor
  @Test func withNoPaletteTheSystemColors() throws {
    let page = HostedPage(Color.palette(\.background).ignoresSafeArea())
    #expect(try page.image().pixel(x: 200, y: 200) == [255, 255, 255, 255])
    #expect(UITraitCollection.current.palette == .system)
  }
}

@concurrent
private func resolve(_ color: UIColor, with traits: UITraitCollection) async -> UIColor {
  color.resolvedColor(with: traits)
}

private struct UIKitFill: UIViewRepresentable {
  func makeUIView(context: Context) -> UIView {
    let view = UIView()
    view.backgroundColor = .palette(\.background)
    return view
  }

  func updateUIView(_ view: UIView, context: Context) {}
}
