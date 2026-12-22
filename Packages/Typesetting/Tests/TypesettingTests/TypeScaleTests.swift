import CoreGraphics
import Testing
import Typesetting

struct TypeScaleTests {
  @Test(arguments: [
    (TextRole.display, 32.0),
    (.heading, 21.333),
    (.title, 14.222),
    (.listTitle, 16),
    (.body, 14.222),
    (.meta, 12.8),
    (.caption, 11.636),
  ])
  func size(_ role: TextRole, _ expected: CGFloat) {
    #expect(abs(TypeScale.standard.size(role) - expected) < 0.001)
  }

  @Test(arguments: [
    (TextRole.display, 44.0),
    (.heading, 32),
    (.title, 24),
    (.listTitle, 28),
    (.body, 28),
    (.meta, 20),
    (.caption, 20),
  ])
  func lineHeight(_ role: TextRole, _ expected: CGFloat) {
    #expect(TypeScale.standard.lineHeight(role) == expected)
  }

  @Test func aBodyLineHeightBetweenStepsSetsOnlyTheBody() {
    guard let large = BodySetting(base: 20, lineHeight: 28, tracking: 0) else {
      preconditionFailure("The test's body setting is out of range.")
    }
    let between = TypeScale(factor: 1, body: large, bodyLineHeight: 29.5)
    #expect(between.lineHeight(.body) == 29.5 * 20 / 16)
    #expect(between.lineHeight(.heading) == TypeScale(factor: 1, body: large).lineHeight(.heading))
    #expect(TypeScale(factor: 1, body: large).bodyLineHeight == 28)
  }

  @Test func spacing() {
    #expect(Spacing.allCases.map(TypeScale.standard.space) == [8, 16, 24, 40, 64, 104])
  }

  @Test func charsAreTheSizeOfTheTextBeside() {
    #expect(TypeScale.standard.chars(1, of: .meta) == 12.8)
    #expect(abs(TypeScale.standard.chars(2, of: .title) - 28.444) < 0.001)
  }

  @Test func ruleOverhang() {
    #expect(TypeScale.standard.ruleOverhang == 4)
  }

  @Test(arguments: [
    (390.0, 24, 24.333),
    (402, 25, 23.222),
    (440, 28, 20.889),
  ])
  func typeArea(_ width: CGFloat, _ columns: Int, _ margin: CGFloat) {
    let area = TypeScale.standard.typeArea(width: width)
    #expect(area.columns == columns)
    #expect(abs(area.margin - margin) < 0.001)
  }

  /// The factors at the default size, at xxLarge, and at the largest accessibility size.
  @Test(arguments: [1, 3, 25, 28, 40])
  func typeAreaFitsAWidthOfWholeCharactersExactly(_ columns: Int) {
    for factor in [1, 21.0 / 17, 53.0 / 17] {
      let charSize = TypeScale(factor: factor).size(.body)
      let area = TypeArea(width: 40 + CGFloat(columns) * charSize, charSize: charSize)
      #expect(area.columns == columns, "\(factor)")
      #expect(abs(area.margin - 20) < 0.000_001, "\(factor)")
    }
  }

  @Test(arguments: [
    (669.0, 50.056, 21.611),
    (820, 125.556, 26.0),
    (1180, 305.556, 21.111),
  ])
  func typeAreaStopsAtTheMostColumnsOnAWideWidth(
    _ width: CGFloat, _ margin: CGFloat, _ uncappedMargin: CGFloat
  ) {
    let area = TypeScale.standard.typeArea(width: width)
    #expect(area.columns == 40)
    #expect(abs(area.lineLength - 568.889) < 0.001)
    #expect(abs(area.margin - margin) < 0.001)
    #expect(abs(width - area.margin - area.lineLength - area.margin) < 0.000_001)
    #expect(abs(area.uncappedMargin - uncappedMargin) < 0.001)
  }

  @Test func typeAreaGivesAColumnPastTheMostToTheMargins() {
    let charSize = TypeScale.standard.size(.body)
    let area = TypeArea(width: 40 + 41 * charSize, charSize: charSize)
    #expect(area.columns == 40)
    #expect(abs(area.margin - (20 + charSize / 2)) < 0.000_001)
    #expect(abs(area.uncappedMargin - 20) < 0.000_001)
  }

  /// Body settings from the smallest characters to the largest, each at every whole width a
  /// character and the two smallest margins fit in.
  @Test(arguments: [(12, -50), (12, 0), (16, 0), (16, 200), (24, 200)])
  func typeAreaLeavesAWidthUnderTheMostColumnsAsItFits(_ base: Int, _ tracking: Int) throws {
    let body = try #require(BodySetting(base: base, lineHeight: 28, tracking: tracking))
    let scale = TypeScale(factor: 1, body: body)
    let advance = scale.chars(1, of: .body)
    for width in stride(from: 80.0, through: 2000, by: 1) {
      let area = scale.typeArea(width: width)
      #expect(area.uncappedMargin >= 20 - 0.000_001, "\(width)")
      #expect(area.uncappedMargin < 20 + advance / 2 + 0.000_001, "\(width)")
      if area.columns < 40 {
        #expect(area.margin == area.uncappedMargin, "\(width)")
      } else {
        #expect(area.columns == 40, "\(width)")
        #expect(area.margin >= area.uncappedMargin, "\(width)")
      }
    }
  }

  /// 440 points is the widest iPhone that doesn't unfold, held upright.
  @Test func typeAreaOfTheSmallestCharactersIsUnderTheMostColumnsOnAnIPhoneThatDoesNotUnfold()
    throws
  {
    let smallest = try #require(BodySetting(base: 12, lineHeight: 28, tracking: -50))
    let area = TypeScale(factor: 1, body: smallest).typeArea(width: 440)
    #expect(area.columns == 39)
    #expect(area.margin == area.uncappedMargin)
  }

  @Test func typeAreaKeepsOneColumnWhenNothingFits() {
    #expect(TypeArea(width: 0, charSize: 14).columns == 1)
  }

  @Test(arguments: [1, 21.0 / 17, 23.0 / 17, 53.0 / 17])
  func everyLengthScalesByOneFactor(_ factor: CGFloat) {
    let scaled = TypeScale(factor: factor)
    let standard = TypeScale.standard
    var ratios: [CGFloat] = [scaled.ruleOverhang / standard.ruleOverhang]
    for role in TextRole.allCases {
      ratios.append(scaled.size(role) / standard.size(role))
      ratios.append(scaled.lineHeight(role) / standard.lineHeight(role))
      ratios.append(scaled.chars(1, of: role) / standard.chars(1, of: role))
    }
    for spacing in Spacing.allCases {
      ratios.append(scaled.space(spacing) / standard.space(spacing))
    }
    #expect(ratios.allSatisfy { abs($0 - factor) < 0.000_001 })
    #expect(abs(scaled.lineHeight(.body) / scaled.size(.body) - 28 / (128.0 / 9)) < 0.000_001)
  }

  @Test func typeAreaIsRecomputedAtTheLargestSize() {
    let area = TypeScale(factor: 53.0 / 17).typeArea(width: 402)
    #expect(area.columns == 8)
    #expect(abs(area.margin - 23.640) < 0.001)
  }
}
