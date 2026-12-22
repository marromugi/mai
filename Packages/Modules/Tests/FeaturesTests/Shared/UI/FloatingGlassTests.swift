import CoreGraphics
import Testing
import Typesetting

@testable import Features

@MainActor
struct FloatingGlassTests {
  private let scale = TypeScale(factor: 1)

  @Test func keepsASmallSpaceOffTheEdgeWhereTheMarginIsNarrow() throws {
    try #require(scale.typeArea(width: 402).margin - 22 < scale.space(.s))
    #expect(FloatingGlass.sidePadding(width: 402, scale: scale) == scale.space(.s))
  }

  /// Where the type area stops short of the width, its margin line is far inside the screen.
  @Test(arguments: [820.0, 1180])
  func staysByTheScreensEdgeOnAWideWidth(_ width: CGFloat) throws {
    try #require(scale.typeArea(width: width).margin - 22 > 100)
    #expect(FloatingGlass.sidePadding(width: width, scale: scale) == scale.space(.s))
  }

  @Test(arguments: [(402.0, 1.222), (820, 4), (1180, 0)])
  func theHeadersButtonsStayByTheScreensEdge(_ width: CGFloat, _ padding: CGFloat) {
    #expect(abs(WritingHeader.sidePadding(width: width, scale: scale) - padding) < 0.001)
  }

  /// A bar is held in until it spreads half a button past the line's ends, where the line stops
  /// at its most columns.
  @Test(arguments: [820.0, 1180])
  func aBarStopsHalfAButtonPastTheLineOnAWideWidth(_ width: CGFloat) {
    let side = FloatingGlass.sidePadding(width: width, scale: scale)
    let inset = FloatingGlass.barInset(width: width, scale: scale)
    let bar = width - (side + inset) * 2
    #expect(abs(bar - (scale.typeArea(width: width).lineLength + 44)) < 0.001)
  }

  /// Where every column that fits is set, nothing more holds a bar in.
  @Test(arguments: [320.0, 402, 440])
  func aBarIsHeldInByItsSidePaddingAloneOnANarrowWidth(_ width: CGFloat) {
    #expect(FloatingGlass.barInset(width: width, scale: scale) == 0)
  }

  @Test func sitsBesideTheHomeIndicator() {
    #expect(FloatingGlass.bottomPadding(safeArea: 34, scale: scale) == -10)
  }

  @Test func keepsASmallSpaceWithoutAHomeIndicator() {
    #expect(FloatingGlass.bottomPadding(safeArea: 0, scale: scale) == scale.space(.s))
  }

  @Test func theKeyboardDoesNotPushItFurtherDown() {
    #expect(FloatingGlass.bottomPadding(safeArea: 336, scale: scale) == -10)
  }
}
