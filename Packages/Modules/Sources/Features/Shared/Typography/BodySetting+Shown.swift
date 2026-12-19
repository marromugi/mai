import SwiftUI
internal import Typesetting

extension BodySetting {
  /// What `adjustment` reads as where it is shown: the body's size and line height in points as
  /// set at the standard scale, and the tracking in percent. The line height is `drawnLineHeight`
  /// in place of the setting's, when given.
  func shown(_ adjustment: BodyAdjustment, drawnLineHeight: CGFloat? = nil) -> String {
    let scale = TypeScale(factor: 1, body: self, bodyLineHeight: drawnLineHeight)
    return switch adjustment {
    case .base: "\(Self.points(scale.size(.body))) pt"
    case .lineHeight: "\(Self.points(scale.lineHeight(.body))) pt"
    case .tracking: "\((tracking / 10).formatted())%"
    }
  }

  /// The size as `shown(.base)` reads it, and how many characters a line `width` wide holds at
  /// it at the Dynamic Type `size`.
  func shownSize(across width: CGFloat, at size: DynamicTypeSize) -> String {
    let columns = TypeScale(size, body: self).typeArea(width: width).columns
    return "\(shown(.base)) · \(columns)字"
  }

  private static func points(_ value: CGFloat) -> String {
    Double(value).formatted(.number.precision(.fractionLength(0...1)))
  }
}
