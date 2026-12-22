@testable import Features

extension LeadingButton {
  /// A back button whose tap does nothing.
  static let standIn = LeadingButton(kind: .back, action: {})
}
