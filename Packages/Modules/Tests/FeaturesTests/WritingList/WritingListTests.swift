import SnapshotTesting
import SwiftUI
import Testing

@testable import Features

/// A fixed calendar and time, so the rows don't move with the machine's clock or time zone.
private let calendar: Calendar = {
  var calendar = Calendar(identifier: .gregorian)
  calendar.locale = Locale(identifier: "ja_JP")
  guard let tokyo = TimeZone(identifier: "Asia/Tokyo") else {
    preconditionFailure("The time zone Asia/Tokyo is missing.")
  }
  calendar.timeZone = tokyo
  return calendar
}()

private let now: Date = {
  guard
    let date = calendar.date(
      from: DateComponents(year: 2026, month: 11, day: 23, hour: 12))
  else { preconditionFailure("2026-11-23 12:00 is out of the calendar's range.") }
  return date
}()

/// Two stored writings for opening one of them.
private let twoWritings = [
  Writing(title: "別の文書", body: "別の本文。", updated: now),
  Writing(title: "保存した文書", body: "保存した本文。\n二段落目。", updated: now),
]

private func movedFromNow(_ offset: DateComponents) -> Date {
  guard let date = calendar.date(byAdding: offset, to: now) else {
    preconditionFailure("\(offset) from \(now) is out of the calendar's range.")
  }
  return date
}

struct WritingListTests {
  @Test func rowsAreNewestFirstAndTiesInIDOrder() {
    let rows = [
      WritingRow(
        id: UUID(sample: 1), title: "", characterCount: 0,
        updated: movedFromNow(DateComponents(day: -2))),
      WritingRow(id: UUID(sample: 3), title: "", characterCount: 0, updated: now),
      WritingRow(
        id: UUID(sample: 4), title: "", characterCount: 0,
        updated: movedFromNow(DateComponents(day: -1))),
      WritingRow(id: UUID(sample: 2), title: "", characterCount: 0, updated: now),
    ]
    #expect(rows.sorted(.newestFirst).map(\.id) == [2, 3, 4, 1].map(UUID.init(sample:)))
  }

  @Test func rowsAreMostCharactersFirstAndTiesNewestFirstThenInIDOrder() {
    let rows = [
      WritingRow(id: UUID(sample: 1), title: "", characterCount: 10, updated: now),
      WritingRow(
        id: UUID(sample: 5), title: "", characterCount: 300,
        updated: movedFromNow(DateComponents(day: -2))),
      WritingRow(
        id: UUID(sample: 6), title: "", characterCount: 300,
        updated: movedFromNow(DateComponents(day: -1))),
      WritingRow(id: UUID(sample: 3), title: "", characterCount: 0, updated: now),
      WritingRow(
        id: UUID(sample: 2), title: "", characterCount: 300,
        updated: movedFromNow(DateComponents(day: -2))),
      WritingRow(
        id: UUID(sample: 4), title: "", characterCount: 99999,
        updated: movedFromNow(DateComponents(year: -1))),
    ]
    #expect(
      rows.sorted(.mostCharactersFirst).map(\.id) == [4, 6, 2, 5, 1, 3].map(UUID.init(sample:)))
  }

  @Test(arguments: [
    ("パン", [1]),
    ("hello", [2]),
    ("ＨＥＬＬＯ", [2]),
    ("  朝  ", [1, 3]),
    ("", [1, 2, 3, 4]),
    (" ", [1, 2, 3, 4]),
    ("夜", []),
  ])
  func rowsMatchTheQueryInTheirTitles(_ query: String, _ expected: [Int]) {
    let rows = [
      WritingRow(id: UUID(sample: 1), title: "朝にパンを焼く", characterCount: 0, updated: now),
      WritingRow(id: UUID(sample: 2), title: "Hello, World!", characterCount: 0, updated: now),
      WritingRow(id: UUID(sample: 3), title: "朝", characterCount: 0, updated: now),
      WritingRow(id: UUID(sample: 4), title: "", characterCount: 0, updated: now),
    ]
    #expect(rows.matching(query).map(\.id) == expected.map(UUID.init(sample:)))
  }

  /// The chosen order is remembered by these names; changing one forgets what was chosen.
  @Test func ordersAreRememberedByTheirNames() {
    #expect(WritingListOrder.allCases.map(\.rawValue) == ["updated", "characterCount"])
  }

  /// With nothing remembered, newest first.
  @Test func rootShowsTheWritingList() {
    assertRoot(remembering: [:])
  }

  @Test func rootShowsTheRememberedOrder() {
    assertRoot(remembering: ["writingListOrder": "characterCount"])
  }

  /// The page opened on a stored writing shows its stored title and body, not another's. Opening
  /// each of the two in turn means whichever the store lists first, one test opens the other.
  @Test func rootOpensAStoredWriting() {
    assertRoot(remembering: [:], writings: twoWritings, opening: [twoWritings[1].id])
  }

  @Test func rootOpensTheOtherStoredWriting() {
    assertRoot(remembering: [:], writings: twoWritings, opening: [twoWritings[0].id])
  }

  /// The opened writing's body links the other stored writing's title, and not its own.
  @Test func rootLinksAnotherStoredWritingsTitle() {
    let naming = Writing(
      title: "保存した文書", body: "別の文書の続き。\n保存した文書は二つめ。", updated: now)
    assertRoot(remembering: [:], writings: [twoWritings[0], naming], opening: [naming.id])
  }

  /// A stored writing never adjusted, set in the default remembered as base 20, line height 36,
  /// tracking 50.
  @Test func rootOpensAWritingInTheRememberedDefault() {
    assertRoot(
      remembering: [StoredBodySetting.key: "20 36 50"], writings: [twoWritings[1]],
      opening: [twoWritings[1].id])
  }

  /// A remembered stack sets the list in it: Inter, then the bundled family. Zen Kaku Gothic New,
  /// never fetched, is skipped.
  @Test func rootSetsTheListInTheRememberedStack() {
    assertRoot(
      remembering: [StoredFontStack.key: #"{"names":["Zen Kaku Gothic New","Inter"]}"#],
      writings: [Writing(title: "Morning Pages と朝の光", body: Writing.mixedBody, updated: .now)])
  }

  /// The rows are the stored writings, not the samples.
  @Test func rootShowsTheStoredWritings() {
    assertRoot(
      remembering: [:],
      writings: [
        Writing(title: "保存した文書", body: "本文", updated: .now),
        Writing(title: "もうひとつ", body: "", updated: .now),
      ])
  }

  /// An untitled row with no characters, and a row with a count of seven digits, given oldest
  /// first.
  @Test func rowsWithUnusualValues() {
    assertSnapshot(
      of: WritingListPage(
        rows: [
          WritingRow(
            id: UUID(sample: 1), title: "古い覚え書き", characterCount: 312,
            updated: movedFromNow(DateComponents(year: -1234))),
          WritingRow(id: UUID(sample: 2), title: "", characterCount: 0, updated: now),
          WritingRow(
            id: UUID(sample: 3), title: "時計より先の原稿", characterCount: 1_234_567,
            updated: movedFromNow(DateComponents(hour: 3))),
        ],
        order: .newestFirst,
        width: 402
      )
      .scrolledForSnapshot,
      as: .image(precision: 1, perceptualPrecision: 0.995, layout: .sizeThatFits))
  }

  @Test func list() {
    assertList(.large, .light)
  }

  @Test func listInDarkMode() {
    assertList(.large, .dark)
  }

  @Test func listAtTheFirstAccessibilitySize() {
    assertList(.accessibility1, .light)
  }

  @Test func listAtTheLargestSize() {
    assertList(.accessibility5, .light)
  }

  @Test func listByCharacterCount() {
    assertList(.large, .light, .mostCharactersFirst)
  }
}

/// The app's first screen, reading what is remembered from a store holding only `remembered`,
/// and writings from a store holding only `writings` (seeded with the samples when there are none).
private func assertRoot(
  remembering remembered: [String: String],
  writings: [Writing] = [],
  opening path: [Writing.ID] = [],
  testName: String = #function
) {
  let suite = "WritingListTests.\(testName)"
  guard let store = UserDefaults(suiteName: suite) else {
    preconditionFailure("The defaults suite \(suite) can't be opened.")
  }
  store.removePersistentDomain(forName: suite)
  for (key, value) in remembered {
    store.set(value, forKey: key)
  }
  let directory = FileManager.default.temporaryDirectory.appending(
    path: "WritingListTests-\(UUID().uuidString)", directoryHint: .isDirectory)
  defer { try? FileManager.default.removeItem(at: directory) }
  let writingStore = FileWritingStore(directory: directory)
  for writing in writings {
    do {
      try writingStore.save(writing)
    } catch {
      preconditionFailure("A writing can't be saved to \(directory): \(error)")
    }
  }
  assertSnapshot(
    of: RootView(
      store: writingStore, photoStore: PhotoStore(directory: directory.appending(path: "Photos")),
      path: path
    ).defaultAppStorage(store)
      .frame(width: 402, height: 874).background(Color(.systemBackground)),
    as: .image(precision: 1, perceptualPrecision: 0.995, layout: .sizeThatFits),
    testName: testName)
}

/// The sample list on a 402-wide screen, as tall as it needs to be.
private func assertList(
  _ size: DynamicTypeSize,
  _ colorScheme: ColorScheme,
  _ order: WritingListOrder = .newestFirst,
  fileID: StaticString = #fileID,
  file: StaticString = #filePath,
  testName: String = #function,
  line: UInt = #line,
  column: UInt = #column
) {
  assertSnapshot(
    of: scrolled(
      WritingListPage(
        rows: WritingRow.samples(now: now, calendar: calendar), order: order, width: 402
      )
      .dynamicTypeSize(size)
    )
    .dynamicTypeSize(size)
    .environment(\.colorScheme, colorScheme),
    as: .image(precision: 1, perceptualPrecision: 0.995, layout: .sizeThatFits),
    fileID: fileID,
    file: file,
    testName: testName,
    line: line,
    column: column)
}

/// `page` in a scroll view 402 wide and as tall as the scroll view lays the page out, on the
/// system background, as the app shows the list: a lazy stack measured outside a scroll view
/// comes out shorter than it lays out.
@MainActor
private func scrolled(_ page: some View) -> some View {
  let measuring = UIHostingController(rootView: ScrollView { page })
  let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 402, height: 20_000))
  window.rootViewController = measuring
  window.makeKeyAndVisible()
  measuring.view.layoutIfNeeded()
  var pending: [UIView] = [measuring.view]
  var height: CGFloat = 0
  while let view = pending.popLast() {
    if let scroll = view as? UIScrollView {
      height = scroll.contentSize.height
      break
    }
    pending.append(contentsOf: view.subviews)
  }
  window.isHidden = true
  return ScrollView { page }
    .frame(width: 402, height: height)
    .background(Color(.systemBackground))
}

extension View {
  @MainActor
  fileprivate var scrolledForSnapshot: some View {
    scrolled(self)
  }
}
