import Testing
import Typesetting

@testable import Features

@MainActor
struct FloatingGlassTests {
  private let scale = TypeScale(factor: 1)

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
