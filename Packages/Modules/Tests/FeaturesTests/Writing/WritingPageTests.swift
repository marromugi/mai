import SnapshotTesting
import SwiftUI
import Testing
import Typesetting

@testable import Features

@MainActor
struct WritingPageTests {
  @Test func page() {
    assertPage(.large, .light)
  }

  @Test func pageInDarkMode() {
    assertPage(.large, .dark)
  }

  /// Another writing's title in the body is a link under a dotted line in the text's colour.
  @Test func pageWithATitleLink() {
    assertPage(.large, .light, writing: pageNamingNightDesk, others: [nightDesk])
  }

  @Test func pageWithATitleLinkInDarkMode() {
    assertPage(.large, .dark, writing: pageNamingNightDesk, others: [nightDesk])
  }

  /// A link to a page outside the app is set in the text's colour under a solid line, beside a
  /// title link's dotted one.
  @Test func pageWithALink() {
    assertPage(.large, .light, writing: pageWithALinkAndAMention, others: [nightDesk])
  }

  @Test func pageWithALinkInDarkMode() {
    assertPage(.large, .dark, writing: pageWithALinkAndAMention, others: [nightDesk])
  }

  /// Each theme of its own colors: the page, its text, and the bottom row's glass over them.
  @Test(arguments: ColorTheme.allCases.dropFirst(3))
  func pageInATheme(_ theme: ColorTheme) {
    assertSnapshot(
      of: WritingScreen(
        writing: pageWithALinkAndAMention, others: [nightDesk], open: { _ in }, edit: { _ in },
        photos: [], setting: .constant(.standard),
        typesetting: .constant(false), takingPhoto: .constant(false),
        camera: .standIn(taking: nil),
        photoTaken: { _ in nil }, leading: .standIn
      )
      .frame(width: 402, height: 874)
      .background(Color.palette(\.background))
      .colorTheme(theme)
      .environment(\.colorScheme, theme.colorScheme ?? .light),
      as: .image(precision: 1, perceptualPrecision: 0.995, layout: .sizeThatFits),
      named: theme.rawValue)
  }

  /// The mark at the page's top, as each kind of button it is handed: a chevron to go back, a
  /// list where the list opens over the page, and a cross while the list is open. On grey: a
  /// snapshot leaves the glass out and draws what is on it.
  @Test(arguments: [
    (LeadingButton.Kind.back, "back"), (.openList, "openList"), (.closeList, "closeList"),
  ])
  func pageMark(_ kind: LeadingButton.Kind, named name: String) {
    assertSnapshot(
      of: PageMark(leading: LeadingButton(kind: kind, action: {}))
        .padding(8)
        .background(.gray)
        .environment(\.colorScheme, .light),
      as: .image(precision: 1, perceptualPrecision: 0.995, layout: .sizeThatFits),
      named: name)
  }

  @Test func pageAtTheLargestSize() {
    assertPage(.accessibility5, .light)
  }

  /// On a device with no camera, its button is dimmed.
  @Test func bottomRowWithNoCamera() {
    assertBottomRow(.light, cameraAvailable: false)
  }

  @Test(arguments: [DynamicTypeSize.large, .accessibility5])
  func untitledPageKeepsTheTitleLine(_ size: DynamicTypeSize) throws {
    #expect(try pageHeight(title: "", size: size) == pageHeight(title: "朝", size: size))
  }

  /// A larger base, a looser line height, and wider tracking from the environment.
  @Test func pageWithABodySetting() throws {
    let setting = try #require(BodySetting(base: 20, lineHeight: 40, tracking: 50))
    assertPage(.large, .light, body: setting)
  }

  /// A line height drawn between steps sets the body as the setting with it would.
  @Test func theBodyTakesTheDrawnLineHeight() throws {
    let loose = try #require(BodySetting(base: 16, lineHeight: 40, tracking: 0))
    let drawn = try pageHeight(body: Writing.sampleBody, drawnLineHeight: 40)
    #expect(drawn == (try pageHeight(body: Writing.sampleBody, setting: loose)))
    #expect(drawn > (try pageHeight(body: Writing.sampleBody)))
  }

  @Test func typesettingMode() {
    assertPage(.large, .light, typesetting: true)
  }

  @Test func typesettingModeAtTheLargestSize() {
    assertPage(.accessibility5, .light, typesetting: true)
  }

  @Test func typesettingModeInDarkMode() {
    assertPage(.large, .dark, typesetting: true)
  }

  @Test func header() {
    assertHeader("夜の机に向かう", .light)
  }

  @Test func headerInDarkMode() {
    assertHeader("夜の机に向かう", .dark)
  }

  @Test func headerWithAButtonThatOpensTheList() {
    assertHeader("夜の机に向かう", .light, leading: LeadingButton(kind: .openList, action: {}))
  }

  @Test func headerWithAButtonThatClosesTheList() {
    assertHeader("夜の机に向かう", .light, leading: LeadingButton(kind: .closeList, action: {}))
  }

  /// The chevron and its twin grow with Dynamic Type and leave the title less room; the title
  /// stays at its size at the standard scale.
  @Test func headerAtTheLargestSize() {
    assertHeader("夜の机に向かう", .light, .accessibility5)
  }

  /// A title a step too long is set at the meta's size, still centred.
  @Test func headerWithATitleOneStepDown() {
    assertHeader("週末に読み返すための、とりとめのない覚え", .light)
  }

  /// A title two steps too long is set at the caption's size, still centred.
  @Test func headerWithATitleTwoStepsDown() {
    assertHeader("週末に読み返すための、とりとめのない覚え書きを", .light)
  }

  /// A title too long even at the caption's size ends in an ellipsis, still centred.
  @Test func headerWithALongTitle() {
    assertHeader("ものすごく長すぎて入りきらない名前ですよものすごく長すぎて", .light)
  }

  /// The body fades as it reaches the bottom edge, as it does under the header, the other way up.
  @Test func bottomFade() {
    assertBottomFade(.light)
  }

  @Test func bottomFadeInDarkMode() {
    assertBottomFade(.dark)
  }

  /// The camera and microphone on one glass capsule, the typesetting button on its own.
  @Test func bottomRow() {
    assertBottomRow(.light)
  }

  @Test func bottomRowInDarkMode() {
    assertBottomRow(.dark)
  }

  /// At the largest size the icons stop growing, and the row fits the screen.
  @Test func bottomRowAtTheLargestSize() {
    assertBottomRow(.light, .accessibility5)
  }

  /// In the mode the typesetting button's glass is the bar: size, line height and tracking, the
  /// menu, and the check.
  @Test func typesettingBar() throws {
    let setting = try #require(BodySetting(base: 20, lineHeight: 40, tracking: 50))
    assertBottomRow(.light, typesetting: true, body: setting)
  }

  @Test func typesettingBarInDarkMode() {
    assertBottomRow(.dark, typesetting: true)
  }

  @Test func typesettingBarAtTheLargestSize() {
    assertBottomRow(.light, .accessibility5, typesetting: true)
  }

  /// The value a gesture is moving is filled in, larger.
  @Test func typesettingBarWhileAPinchMovesTheLineHeight() {
    assertBottomRow(.light, typesetting: true, moving: .lineHeight)
  }

  /// While a drag draws the page at another size, the size cell reads it with the characters a
  /// line holds, filled in, whole.
  @Test(arguments: [DynamicTypeSize.large, .accessibility5])
  func typesettingBarWhileADragMovesTheSize(_ size: DynamicTypeSize) {
    assertBottomRow(
      .light, size, typesetting: true, moving: .base, drawnSize: "16.9 pt · 21字",
      named: size == .large ? nil : "largest")
  }

  /// The shrunk page set from the writing's body setting.
  @Test func typesettingModeWithABodySetting() throws {
    let setting = try #require(BodySetting(base: 20, lineHeight: 40, tracking: 50))
    assertPage(.large, .light, body: setting, typesetting: true)
  }
}

/// A writing whose title `pageNamingNightDesk` names.
private let nightDesk = Writing(
  id: UUID(sample: 4), title: "夜の机に向かう", body: "", updated: Date(timeIntervalSince1970: 0))

private let pageNamingNightDesk = Writing(
  title: "間合いの調整", body: Writing.sampleBody + "\n" + Writing.sampleMention)

/// The page naming 夜の机に向かう, with its first line's 「小さなパン」 linked.
private let pageWithALinkAndAMention = Writing(
  title: "間合いの調整", body: pageNamingNightDesk.body,
  links: [
    BodyLink(range: 3..<8, url: URL(string: "https://example.com/bread") ?? URL(filePath: "/"))
  ])

/// How tall the page's content is, 402 wide.
@MainActor
private func pageHeight(
  title: String = "間合いの調整", body: String = "本文", size: DynamicTypeSize = .large,
  setting: BodySetting = .standard, drawnLineHeight: CGFloat? = nil
) throws -> CGFloat {
  let page = HostedPage(
    WritingPage(
      writing: Writing(title: title, body: body), photos: [], width: 402, leading: .standIn,
      titleCutOff: { _ in }
    )
    .drawingLineHeight(drawnLineHeight ?? CGFloat(setting.lineHeight))
    .environment(\.bodySetting, setting)
    .dynamicTypeSize(size))
  return try #require(page.scrollViews.first).contentSize.height
}

/// The header over the body it fades, at the top of a 402-wide screen.
private func assertHeader(
  _ title: String,
  _ colorScheme: ColorScheme,
  _ size: DynamicTypeSize = .large,
  leading: LeadingButton = .standIn,
  fileID: StaticString = #fileID,
  file: StaticString = #filePath,
  testName: String = #function,
  line: UInt = #line,
  column: UInt = #column
) {
  let margin = TypeScale.standard.typeArea(width: 402).margin
  assertSnapshot(
    of: ZStack(alignment: .top) {
      Text(body: Writing.sampleBody)
        .textStyle(.body)
        .padding(.horizontal, margin)
      WritingHeader(title: title, width: 402, leading: leading)
    }
    .frame(width: 402, height: 200, alignment: .top)
    .clipped()
    .background(Color(.systemBackground))
    .dynamicTypeSize(size)
    .environment(\.colorScheme, colorScheme),
    as: .image(precision: 1, perceptualPrecision: 0.995, layout: .sizeThatFits),
    fileID: fileID,
    file: file,
    testName: testName,
    line: line,
    column: column)
}

/// The bottom fade over the body it fades, at the bottom of a 402-wide screen.
private func assertBottomFade(
  _ colorScheme: ColorScheme,
  fileID: StaticString = #fileID,
  file: StaticString = #filePath,
  testName: String = #function,
  line: UInt = #line,
  column: UInt = #column
) {
  let margin = TypeScale.standard.typeArea(width: 402).margin
  assertSnapshot(
    of: ZStack(alignment: .bottom) {
      Text(body: Writing.sampleBody)
        .textStyle(.body)
        .padding(.horizontal, margin)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxHeight: .infinity, alignment: .bottom)
      EdgeFade(edge: .bottom)
    }
    .frame(width: 402, height: 200)
    .clipped()
    .background(Color(.systemBackground))
    .environment(\.colorScheme, colorScheme),
    as: .image(precision: 1, perceptualPrecision: 0.995, layout: .sizeThatFits),
    fileID: fileID,
    file: file,
    testName: testName,
    line: line,
    column: column)
}

/// The bottom row across a 402-wide screen, on grey: a snapshot leaves the glass out and draws what
/// is on it in white.
private func assertBottomRow(
  _ colorScheme: ColorScheme,
  _ size: DynamicTypeSize = .large,
  cameraAvailable: Bool = true,
  typesetting: Bool = false,
  moving: BodyAdjustment? = nil,
  drawnSize: String? = nil,
  body: BodySetting = .standard,
  named name: String? = nil,
  fileID: StaticString = #fileID,
  file: StaticString = #filePath,
  testName: String = #function,
  line: UInt = #line,
  column: UInt = #column
) {
  assertSnapshot(
    of: BottomRow(
      width: 402, safeArea: 0, cameraAvailable: cameraAvailable, microphoneAvailable: true,
      takePhoto: {}, record: {}, adjustTypesetting: {}, typesetting: typesetting, moving: moving,
      drawnSize: drawnSize
    )
    // Room for the bar, which runs up past the row's top.
    .padding(.top, typesetting ? 24 : 0)
    .frame(width: 402)
    .environment(\.bodySetting, body)
    .background(.gray)
    .dynamicTypeSize(size)
    .environment(\.colorScheme, colorScheme),
    as: .image(precision: 1, perceptualPrecision: 0.995, layout: .sizeThatFits),
    named: name,
    fileID: fileID,
    file: file,
    testName: testName,
    line: line,
    column: column)
}

/// The page with its bottom row on a 402 × 874 screen, as the mock shows it, or shrunk to a sheet in
/// the typesetting mode.
private func assertPage(
  _ size: DynamicTypeSize,
  _ colorScheme: ColorScheme,
  body: BodySetting = .standard,
  typesetting: Bool = false,
  camera: Camera = .standIn(taking: nil),
  writing: Writing = Writing(title: "間合いの調整", body: Writing.sampleBody),
  others: [Writing] = [],
  fileID: StaticString = #fileID,
  file: StaticString = #filePath,
  testName: String = #function,
  line: UInt = #line,
  column: UInt = #column
) {
  assertSnapshot(
    of: WritingScreen(
      writing: writing, others: others, open: { _ in }, edit: { _ in },
      photos: [], setting: .constant(body),
      typesetting: .constant(typesetting), takingPhoto: .constant(false),
      camera: camera,
      photoTaken: { _ in nil }, leading: .standIn
    )
    .frame(width: 402, height: 874)
    .background(Color(.systemBackground))
    .dynamicTypeSize(size)
    .environment(\.colorScheme, colorScheme),
    as: .image(precision: 1, perceptualPrecision: 0.995, layout: .sizeThatFits),
    fileID: fileID,
    file: file,
    testName: testName,
    line: line,
    column: column)
}
