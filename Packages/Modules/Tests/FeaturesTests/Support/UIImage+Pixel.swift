import Testing
import UIKit

extension UIImage {
  /// The red, green, blue, and alpha at the point (`x`, `y`).
  func pixel(x: Int, y: Int) throws -> [UInt8] {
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
