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

  /// Between steps, a drag reads the step release sets, with this setting's other values.
  @Test func aDragReadsTheSizeItSetsOnRelease() throws {
    let tracked = try #require(BodySetting(base: 16, lineHeight: 28, tracking: 200))
    var drag = try #require(BodyDrag(translation: CGPoint(x: 0, y: -10), from: tracked))
    drag.move(translation: CGPoint(x: 0, y: -50))
    // 2.5 steps up: base 18.5, set at 19 on release, as `drag.setting` (18) would not read.
    let set = try #require(BodySetting(base: 19, lineHeight: 28, tracking: 200))
    #expect(
      tracked.shownSize(drawnBy: drag, across: 402, at: .large)
        == set.shownSize(across: 402, at: .large))
    #expect(
      tracked.shownSize(drawnBy: drag, across: 402, at: .large)
        != tracked.shownSize(drawnBy: drag, across: 201, at: .large))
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
