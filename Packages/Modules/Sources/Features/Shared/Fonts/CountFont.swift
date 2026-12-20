import CoreText
import SwiftUI

/// Bodoni Moda, the face the list's character counts are set in. `heavier` is a step up in
/// weight, for light text on a dark page, where the face's thin strokes fade.
enum CountFont {
  /// What its license is kept under and shown as.
  static let name = "Bodoni Moda"

  static func digits(size: CGFloat, heavier: Bool) -> Font? {
    let url = BundledFonts.folder.appending(path: "BodoniModa[opsz,wght].ttf")
    guard
      let found = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
      let first = found.first
    else { return nil }
    let drawn = size * 1.15
    // The axes' tags: 'wght' and 'opsz'.
    let weighted = CTFontDescriptorCreateCopyWithVariation(
      first, 0x7767_6874 as CFNumber, heavier ? 500 : 400)
    let sized = CTFontDescriptorCreateCopyWithVariation(
      weighted, 0x6F70_737A as CFNumber, min(96, max(6, drawn)))
    return Font(CTFontCreateWithFontDescriptor(sized, drawn, nil))
  }
}
