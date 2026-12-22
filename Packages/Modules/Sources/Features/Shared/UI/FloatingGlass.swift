import SwiftUI
internal import Typesetting

/// How far glass buttons that float over a page sit from the screen's edges.
enum FloatingGlass {
  /// The room at the leading and trailing edges: a button `TextButtonStyle.minimumSide` wide is
  /// centred on the margin line of a type area with no cap on its columns, and a wider one reaches
  /// further in from the same edge. Never less than a small space.
  static func sidePadding(width: CGFloat, scale: TypeScale) -> CGFloat {
    max(
      scale.space(.s),
      scale.typeArea(width: width).uncappedMargin - TextButtonStyle.minimumSide / 2)
  }

  /// How much further in than `sidePadding` each end of a bar across a screen `width` wide is
  /// held, so the bar spreads no further than half a button past the ends of the type area's
  /// line. Nothing until the line stops at its most columns.
  static func barInset(width: CGFloat, scale: TypeScale) -> CGFloat {
    let most = scale.typeArea(width: width).lineLength + TextButtonStyle.minimumSide
    return max(0, (width - sidePadding(width: width, scale: scale) * 2 - most) / 2)
  }

  /// The room below, from a bottom safe area `safeArea` high: 24 points off the screen's bottom,
  /// beside the home indicator, or a small space on a screen without one. Negative where that
  /// reaches into the safe area.
  static func bottomPadding(safeArea: CGFloat, scale: TypeScale) -> CGFloat {
    // The keyboard's height counts in the safe area while it is up.
    safeArea > 0 ? 24 - min(safeArea, homeIndicator) : scale.space(.s)
  }

  private static let homeIndicator: CGFloat = 34
}
