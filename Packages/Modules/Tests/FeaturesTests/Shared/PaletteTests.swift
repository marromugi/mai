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

  /// With no palette set, iOS's own colors.
  @MainActor
  @Test func withNoPaletteTheSystemColors() throws {
    let page = HostedPage(Color.palette(\.background).ignoresSafeArea())
    #expect(try page.image().pixel(x: 200, y: 200) == [255, 255, 255, 255])
    #expect(UITraitCollection.current.palette == .system)
  }
}

private struct UIKitFill: UIViewRepresentable {
  func makeUIView(context: Context) -> UIView {
    let view = UIView()
    view.backgroundColor = .palette(\.background)
    return view
  }

  func updateUIView(_ view: UIView, context: Context) {}
}

extension UIImage {
  /// The red, green, blue, and alpha at the point (`x`, `y`).
  fileprivate func pixel(x: Int, y: Int) throws -> [UInt8] {
    let image = try #require(cgImage)
    var data = [UInt8](repeating: 0, count: 4)
    let context = try #require(
      CGContext(
        data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    let scale = Int(scale)
    context.draw(
      image,
      in: CGRect(
        x: -x * scale, y: -(image.height - 1 - y * scale), width: image.width, height: image.height)
    )
    return data
  }
}
