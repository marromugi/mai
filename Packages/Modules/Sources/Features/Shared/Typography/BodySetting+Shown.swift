import Foundation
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

  /// The size as `shown(.base)` reads it, and the `columns` a line holds at it.
  func shownSize(columns: Int) -> String {
    "\(shown(.base)) · \(columns)字"
  }

  private static func points(_ value: CGFloat) -> String {
    Double(value).formatted(.number.precision(.fractionLength(0...1)))
  }
}
