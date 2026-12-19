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
    #expect(large.shownSize(columns: 22) == "16 pt · 22字")
    #expect(BodySetting.standard.shownSize(columns: 9) == "14.2 pt · 9字")
  }
}
