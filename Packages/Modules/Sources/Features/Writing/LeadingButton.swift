import SwiftUI

/// The button at the writing page's top leading corner: what it is, and what a tap on it does.
/// Whoever places the page decides both.
struct LeadingButton {
  enum Kind {
    case back
  }

  let kind: Kind
  let action: () -> Void
}

extension LeadingButton.Kind {
  /// The SF Symbol the button shows.
  var symbol: String {
    switch self {
    case .back: "chevron.left"
    }
  }

  /// What the button on the page is called.
  var label: LocalizedStringKey {
    switch self {
    case .back: "戻る"
    }
  }

  /// What the button in the bar that stands in for the title is called.
  var barLabel: LocalizedStringKey {
    switch self {
    case .back: "閉じる"
    }
  }
}
