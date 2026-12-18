import SwiftUI
import Testing

@testable import Features

struct DrawnLineHeightTests {
  /// An animation hands the modifier each value between, as `animatableData`.
  @Test func theValuesOnTheWayAreTheLineHeight() {
    var drawn = DrawnLineHeight(lineHeight: 28)
    #expect(animated(&drawn, to: 30.5) == 30.5)
    #expect(drawn.lineHeight == 30.5)
  }
}

private func animated<Value: Animatable>(_ value: inout Value, to data: CGFloat) -> CGFloat
where Value.AnimatableData == CGFloat {
  value.animatableData = data
  return value.animatableData
}
