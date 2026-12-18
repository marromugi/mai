import Foundation
internal import Typesetting

extension BodySetting {
  /// What `adjustment` reads as where it is shown: the body's size and line height in points as
  /// set at the standard scale, and the tracking in percent.
  func shown(_ adjustment: BodyAdjustment) -> String {
    let scale = TypeScale(factor: 1, body: self)
    return switch adjustment {
    case .base: "\(Self.points(scale.size(.body))) pt"
    case .lineHeight: "\(Self.points(scale.lineHeight(.body))) pt"
    case .tracking: "\((tracking / 10).formatted())%"
    }
  }

  private static func points(_ value: CGFloat) -> String {
    Double(value).formatted(.number.precision(.fractionLength(0...1)))
  }
}
