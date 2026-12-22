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
