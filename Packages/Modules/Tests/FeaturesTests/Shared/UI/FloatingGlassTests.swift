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
