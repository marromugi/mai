import SwiftUI
import Testing
import Typesetting

@testable import Features

struct BodySettingShownTests {
  @Test func theLineHeightReadsAsDrawnBetweenSteps() throws {
    let large = try #require(BodySetting(base: 20, lineHeight: 28, tracking: 0))
    #expect(BodySetting.standard.shown(.lineHeight, drawnLineHeight: 29.5) == "29.5 pt")
    #expect(large.shown(.lineHeight) == "35 pt")
    #expect(large.shown(.lineHeight, drawnLineHeight: 29.5) == "36.9 pt")
  }

  @Test func aDrawnLineHeightLeavesTheOtherValues() {
    for adjustment in [BodyAdjustment.base, .tracking] {
      #expect(
        BodySetting.standard.shown(adjustment, drawnLineHeight: 40)
          == BodySetting.standard.shown(adjustment))
    }
  }

  @Test func theDrawnSizeReadsWithTheCharactersALineHolds() throws {
    let large = try #require(BodySetting(base: 18, lineHeight: 28, tracking: 0))
    // (402 - 2 × 20) / 16 holds 22; / 14.2 holds 25.
    #expect(large.shownSize(across: 402, at: .large) == "16 pt · 22字")
    #expect(BodySetting.standard.shownSize(across: 402, at: .large) == "14.2 pt · 25字")
    let tracked = try #require(BodySetting(base: 18, lineHeight: 28, tracking: 200))
    #expect(tracked.shownSize(across: 402, at: .large) == "16 pt · 19字")
    #expect(large.shownSize(across: 402, at: .accessibility5).hasPrefix("16 pt · "))
    #expect(
      large.shownSize(across: 402, at: .accessibility5)
        != large.shownSize(across: 402, at: .large))
  }
}
