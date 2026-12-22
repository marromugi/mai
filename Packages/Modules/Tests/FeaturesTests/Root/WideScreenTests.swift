import SnapshotTesting
import SwiftUI
import Synchronization
import Testing
import UIKit

@testable import Features

/// The app at a regular width: the last writing open on its page, the list over it as a panel.
@MainActor
struct WideScreenTests {
  /// Lines enough that the page scrolls its title off at either size.
  private static let lines = String(repeating: "\n行を重ねる。", count: 80)
  private let older = Writing(
    title: "古い文書", body: "前に書いた" + lines, updated: Date(timeIntervalSince1970: 100))
  private let newer = Writing(
    title: "新しい文書の題", body: "古い文書の続き。" + lines,
    updated: Date(timeIntervalSince1970: 200))

  @Test(arguments: [CGSize(width: 1180, height: 820), CGSize(width: 820, height: 1180)])
  func listClosed(_ size: CGSize) {
    assertWide(size, listOpen: false)
  }

  @Test(arguments: [CGSize(width: 1180, height: 820), CGSize(width: 820, height: 1180)])
  func listOpen(_ size: CGSize) {
    assertWide(size, listOpen: true)
  }

  /// The bar of the typesetting mode stops half a button past the line's ends.
  @Test func typesettingBar() {
    assertSnapshot(
      of: BottomRow(
        width: 1180, safeArea: 0, cameraAvailable: true, microphoneAvailable: true,
        takePhoto: {}, record: {}, adjustTypesetting: {}, typesetting: true
      )
      .padding(.top, 24)
      .frame(width: 1180)
      .background(.gray),
      as: .image(precision: 1, perceptualPrecision: 0.995, layout: .sizeThatFits))
  }

  /// Opened with no writing chosen, the page is the writing updated last, the list closed, and
  /// nothing is pushed on a stack.
  @Test func opensOnTheWritingUpdatedLast() async throws {
    let app = try App(writings: [newer, older])
    defer { app.remove() }
    let page = app.hosted(wide: true)
    try await page.settle(within: busy) { !page.textViews.isEmpty }

    #expect(try app.title(in: page) == newer.title)
    #expect(page.child(UINavigationController.self) == nil)
    #expect(element(labelled: "新しい文書", under: page.view) == nil)
  }

  /// The button of the bar at the page's top opens the list, and a tap outside the list closes
  /// it.
  @Test func theListOpensFromTheBarsButtonAndClosesFromOutsideIt() async throws {
    let app = try App(writings: [newer, older])
    defer { app.remove() }
    let page = app.hosted(wide: true)
    try await page.settle(within: busy) { !page.textViews.isEmpty }

    try await app.openTheList(in: page)
    #expect(element(labelled: "設定", under: page.view) != nil)

    #expect(try #require(element(labelled: "一覧を閉じる", under: page.view)).accessibilityActivate())
    try await page.settle(within: busy) { element(labelled: "新しい文書", under: page.view) == nil }
    #expect(element(labelled: "新しい文書", under: page.view) == nil)
    #expect(try app.title(in: page) == newer.title)
  }

  /// The button the page is handed closes the list while it is open.
  @Test func theButtonHandedToThePageClosesTheOpenList() {
    var listOpen = true
    var handed: LeadingButton?
    let page = HostedPage(
      WideScreen(
        rows: [], open: nil, listOpen: Binding(get: { listOpen }, set: { listOpen = $0 }),
        choose: { _ in }, create: {}, openSettings: {}
      ) { leading -> Color in
        handed = leading
        return Color.clear
      })
    page.settle()
    #expect(handed?.kind == .closeList)
    handed?.action()
    #expect(!listOpen)
  }

  /// While the list is open, what lies outside it is one button that closes it, and the page
  /// under it is out of accessibility's reach; while it is closed there is no such button.
  @Test func aTapOutsideTheOpenListClosesIt() throws {
    var listOpen = true
    let page = HostedPage(screen(listOpen: Binding(get: { listOpen }, set: { listOpen = $0 })))
    #expect(element(labelled: "ページ", under: page.view) == nil)
    let outside = try #require(element(labelled: "一覧を閉じる", under: page.view))
    #expect(outside.accessibilityTraits.contains(.button))
    #expect(outside.accessibilityActivate())
    #expect(!listOpen)

    let closed = HostedPage(screen(listOpen: .constant(false)))
    #expect(element(labelled: "一覧を閉じる", under: closed.view) == nil)
    #expect(element(labelled: "ページ", under: closed.view) != nil)
  }

  /// The panel ends a small space above the page's bottom row, however high the row stands.
  @Test func thePanelEndsAboveThePagesBottomRow() throws {
    func panelBottom(aboveARow height: CGFloat) throws -> CGFloat {
      let page = HostedPage(
        screen(listOpen: .constant(true), bottomRow: height),
        size: CGSize(width: 1180, height: 820))
      return try #require(element(labelled: "新しい文書", under: page.view)).accessibilityFrame.maxY
    }
    let low = try panelBottom(aboveARow: 40)
    let high = try panelBottom(aboveARow: 140)
    #expect(abs((low - high) - 100) < 0.5)
  }

  /// Where the screen leaves less than its 320 points, the panel stays inside the screen.
  @Test func thePanelStaysInsideANarrowScreen() throws {
    let page = HostedPage(
      screen(listOpen: .constant(true)), size: CGSize(width: 300, height: 600))
    let settings = try #require(element(labelled: "設定", under: page.view))
    #expect(settings.accessibilityFrame.maxX <= 300 - 16)
    #expect(settings.accessibilityFrame.maxX > 200)
  }

  /// A keyboard that comes up while the list is open is the list's: the page under it keeps its
  /// bottom row and shows no keyboard tools. One that comes up with the list closed is the page's.
  @Test func aKeyboardForTheListLeavesThePageAsItIs() async throws {
    let app = try App(writings: [newer, older])
    defer { app.remove() }
    let page = app.hosted(wide: true)
    try await page.settle(within: busy) { !page.textViews.isEmpty }
    defer {
      NotificationCenter.default.post(name: UIResponder.keyboardWillHideNotification, object: nil)
    }
    try await app.openTheList(in: page)
    NotificationCenter.default.post(name: UIResponder.keyboardWillShowNotification, object: nil)
    #expect(try #require(element(labelled: "一覧を閉じる", under: page.view)).accessibilityActivate())
    try await page.settle(within: busy) { element(labelled: "新しい文書", under: page.view) == nil }
    try await Task.sleep(for: .milliseconds(300))
    #expect(element(labelled: "キーボードを閉じる", under: page.view) == nil)

    NotificationCenter.default.post(name: UIResponder.keyboardWillShowNotification, object: nil)
    try await page.settle(within: busy) {
      element(labelled: "キーボードを閉じる", under: page.view) != nil
    }
    #expect(element(labelled: "キーボードを閉じる", under: page.view) != nil)
  }

  /// The panel's settings button opens the settings sheet.
  @Test func thePanelsSettingsButtonOpensSettings() async throws {
    let app = try App(writings: [newer, older])
    defer { app.remove() }
    let page = app.hosted(wide: true)
    try await page.settle(within: busy) { !page.textViews.isEmpty }
    try await app.openTheList(in: page)
    #expect(page.presented == nil)
    #expect(try #require(element(labelled: "設定", under: page.view)).accessibilityActivate())
    try await page.settle(within: busy) { page.presented != nil }
    #expect(page.presented != nil)
  }

  /// Of two writings open, one pushed over the other, the wide screen shows the last.
  @Test func showsTheLastOfTheWritingsOpen() async throws {
    let app = try App(writings: [newer, older], opening: [newer.id, older.id])
    defer { app.remove() }
    let page = app.hosted(wide: true)
    try await page.settle(within: busy) { !page.textViews.isEmpty }
    #expect(try app.title(in: page) == older.title)
  }

  /// The writings are read once, however the width changes.
  @Test func theWritingsAreReadOnceThroughChangesOfWidth() async throws {
    let app = try App(writings: [newer, older])
    defer { app.remove() }
    let page = app.hosted(wide: true)
    try await page.settle(within: busy) { !page.textViews.isEmpty }
    page.show(app.view(wide: false))
    try await page.settle(within: busy) { page.child(UINavigationController.self) != nil }
    page.show(app.view(wide: true))
    try await page.settle(within: busy) { page.child(UINavigationController.self) == nil }
    #expect(app.reads == 1)
  }

  /// A writing started from the list takes the page's place, offered the day as its title, and
  /// the list closes. What was typed on the page left is saved then, without waiting for edits
  /// to rest; a writing started and left as it was is dropped.
  @Test func aWritingStartedTakesThePagesPlace() async throws {
    let app = try App(writings: [newer, older])
    defer { app.remove() }
    let page = app.hosted(wide: true)
    try await page.settle(within: busy) { !page.textViews.isEmpty }
    try app.editor(in: page).insertText("書いた")
    #expect(try app.stored(newer.id).body == newer.body)

    try await app.openTheList(in: page)
    let before = Date.now.dayTitle(in: .current)
    #expect(try #require(element(labelled: "新しい文書", under: page.view)).accessibilityActivate())
    try await page.settle(within: busy) {
      (try? app.editor(in: page).placeholder.text) != "タイトル"
        && (try? app.title(in: page)) == ""
    }
    let day = try #require(try app.editor(in: page).placeholder.text)
    #expect([before, Date.now.dayTitle(in: .current)].contains(day))
    #expect(element(labelled: "新しい文書", under: page.view) == nil)
    try await page.settle(within: busy) { (try? app.stored(newer.id).text.contains("書いた")) == true }
    #expect(try app.stored(newer.id).text.contains("書いた"))
    #expect(try app.held().count == 3)

    try await app.openTheList(in: page)
    #expect(try #require(element(labelled: "新しい文書", under: page.view)).accessibilityActivate())
    try await page.settle(within: busy) { element(labelled: "新しい文書", under: page.view) == nil }
    try await page.settle(within: busy) { (try? app.held().count) == 3 }
    #expect(try app.held().count == 3)
  }

  /// A link to another writing puts that writing in the page's place, as choosing its row does:
  /// what was typed on the page left is saved, and the list is closed. The list is open first,
  /// as when a row is chosen: a test can't press a row, and both do the same.
  @Test func aLinkToAnotherWritingPutsItInThePagesPlace() async throws {
    let app = try App(writings: [newer, older])
    defer { app.remove() }
    let page = app.hosted(wide: true)
    try await page.settle(within: busy) { !page.textViews.isEmpty }
    let editor = try app.editor(in: page)
    try await page.settle(within: busy) { editor.accessibilityCustomActions?.isEmpty == false }
    editor.insertText("書いた")
    #expect(try app.stored(newer.id).body == newer.body)
    try await app.openTheList(in: page)

    let open = try #require(editor.accessibilityCustomActions?.first)
    #expect(open.name == "「古い文書」を開く")
    _ = open.actionHandler?(open)
    try await page.settle(within: busy) { (try? app.title(in: page)) == older.title }
    #expect(try app.title(in: page) == older.title)
    #expect(page.child(UINavigationController.self) == nil)
    #expect(element(labelled: "新しい文書", under: page.view) == nil)
    try await page.settle(within: busy) { (try? app.stored(newer.id).text.contains("書いた")) == true }
    #expect(try app.stored(newer.id).text.contains("書いた"))

    // In its place, not over it: narrowed, one page is pushed over the list.
    page.show(app.view(wide: false))
    try await page.settle(within: busy) {
      page.child(UINavigationController.self)?.viewControllers.count ?? 0 >= 2
        && !page.textViews.isEmpty
    }
    #expect(page.child(UINavigationController.self)?.viewControllers.count == 2)
  }

  /// Narrowed, the writing open is the page pushed over the list; widened again, it is the page
  /// still, with the list closed. Text still being composed is kept through both.
  @Test func theWritingOpenStaysThroughAChangeOfWidth() async throws {
    let app = try App(writings: [newer, older], opening: [older.id])
    defer { app.remove() }
    let page = app.hosted(wide: true)
    try await page.settle(within: busy) { !page.textViews.isEmpty }
    #expect(try app.title(in: page) == older.title)
    let wide = try app.editor(in: page)
    wide.selectedRange = NSRange(location: (wide.text as NSString).length, length: 0)
    wide.setMarkedText("へんかんちゅう", selectedRange: NSRange(location: 7, length: 0))
    #expect(wide.markedTextRange != nil)

    page.show(app.view(wide: false))
    try await page.settle(within: busy) {
      page.child(UINavigationController.self)?.viewControllers.count == 2
        && (try? app.editor(in: page)).map { $0 !== wide } == true
    }
    #expect(page.child(UINavigationController.self)?.viewControllers.count == 2)
    try await page.settle(within: busy) {
      (try? app.editor(in: page).text.contains("へんかんちゅう")) == true
    }
    #expect(try app.title(in: page) == older.title)
    #expect(try app.editor(in: page).text.contains("へんかんちゅう"))

    page.show(app.view(wide: true))
    try await page.settle(within: busy) {
      page.child(UINavigationController.self) == nil && !page.textViews.isEmpty
    }
    #expect(page.child(UINavigationController.self) == nil)
    #expect(try app.title(in: page) == older.title)
    #expect(try app.editor(in: page).text.contains("へんかんちゅう"))
    #expect(element(labelled: "新しい文書", under: page.view) == nil)
  }

  /// A writing started and not yet typed in is open still on the other side of a change of
  /// width, not dropped as on leaving its page.
  @Test func aWritingJustStartedStaysThroughAChangeOfWidth() async throws {
    let app = try App(writings: [newer, older])
    defer { app.remove() }
    let page = app.hosted(wide: true)
    try await page.settle(within: busy) { !page.textViews.isEmpty }
    try await app.openTheList(in: page)
    #expect(try #require(element(labelled: "新しい文書", under: page.view)).accessibilityActivate())
    try await page.settle(within: busy) { (try? app.title(in: page)) == "" }
    #expect(try app.held().count == 3)

    page.show(app.view(wide: false))
    try await page.settle(within: busy) {
      page.child(UINavigationController.self)?.viewControllers.count ?? 0 >= 2
        && !page.textViews.isEmpty
    }
    // Past the turn the page left on.
    try await Task.sleep(for: .milliseconds(300))
    #expect(page.child(UINavigationController.self)?.viewControllers.count == 2)
    #expect(try app.held().count == 3)
    #expect(try app.title(in: page) == "")
  }

  /// Widened while on the list, the page is the writing updated last, and the list stays open
  /// over it.
  @Test func widenedOnTheListTheListStaysOpen() async throws {
    let app = try App(writings: [newer, older])
    defer { app.remove() }
    let page = app.hosted(wide: false)
    try await page.settle(within: busy) { element(labelled: "新しい文書", under: page.view) != nil }
    #expect(page.textViews.isEmpty)

    page.show(app.view(wide: true))
    try await page.settle(within: busy) {
      page.child(UINavigationController.self) == nil && !page.textViews.isEmpty
    }
    #expect(try app.title(in: page) == newer.title)
    try await page.settle(within: busy) { element(labelled: "新しい文書", under: page.view) != nil }
    #expect(element(labelled: "新しい文書", under: page.view) != nil)
  }

  /// On a narrow screen, as before: a writing started and left as it was by going back is
  /// dropped, however the stack pops its page: from the button, or by UIKit with or without
  /// its animation.
  @Test(arguments: [true, false])
  func poppingAWritingJustStartedDropsIt(animated: Bool) async throws {
    let app = try App(writings: [newer, older])
    defer { app.remove() }
    let page = app.hosted(wide: false)
    try await page.settle(within: busy) { element(labelled: "新しい文書", under: page.view) != nil }
    #expect(try #require(element(labelled: "新しい文書", under: page.view)).accessibilityActivate())
    try await page.settle(within: busy) { !page.textViews.isEmpty }
    #expect(try app.held().count == 3)

    let stack = try #require(page.child(UINavigationController.self))
    try await page.settle(within: busy) { stack.transitionCoordinator == nil }
    stack.popViewController(animated: animated)
    try await page.settle(within: busy) { (try? app.held().count) == 2 }
    #expect(try app.held().count == 2)
  }

  /// So is one started wide and narrowed before its page is popped.
  @Test(arguments: [true, false])
  func poppingAWritingJustStartedAfterAChangeOfWidthDropsIt(animated: Bool) async throws {
    let app = try App(writings: [newer, older])
    defer { app.remove() }
    let page = app.hosted(wide: true)
    try await page.settle(within: busy) { !page.textViews.isEmpty }
    try await app.openTheList(in: page)
    #expect(try #require(element(labelled: "新しい文書", under: page.view)).accessibilityActivate())
    try await page.settle(within: busy) { (try? app.title(in: page)) == "" }
    page.show(app.view(wide: false))
    try await page.settle(within: busy) {
      page.child(UINavigationController.self)?.viewControllers.count == 2
        && !page.textViews.isEmpty
    }
    // Past the turn the wide page left on.
    try await Task.sleep(for: .milliseconds(400))
    #expect(try app.held().count == 3)

    let stack = try #require(page.child(UINavigationController.self))
    try await page.settle(within: busy) { stack.transitionCoordinator == nil }
    stack.popViewController(animated: animated)
    try await page.settle(within: busy) { (try? app.held().count) == 2 }
    #expect(try app.held().count == 2)
  }

  /// Gone back from after a change of width, the page of a writing just started is there until
  /// it has slid away; the writing is dropped then.
  @Test func thePageOfAWritingJustStartedStaysWhileItSlidesAway() async throws {
    let app = try App(writings: [newer, older])
    defer { app.remove() }
    let page = app.hosted(wide: true)
    try await page.settle(within: busy) { !page.textViews.isEmpty }
    try await app.openTheList(in: page)
    #expect(try #require(element(labelled: "新しい文書", under: page.view)).accessibilityActivate())
    try await page.settle(within: busy) { (try? app.title(in: page)) == "" }
    page.show(app.view(wide: false))
    try await page.settle(within: busy) {
      page.child(UINavigationController.self)?.viewControllers.count == 2
        && !page.textViews.isEmpty
    }
    let stack = try #require(page.child(UINavigationController.self))
    try await page.settle(within: busy) { stack.transitionCoordinator == nil }
    try await Task.sleep(for: .milliseconds(300))

    stack.popViewController(animated: true)
    var emptyWhileSliding = false
    var slid = false
    try await page.settle(within: busy) {
      let sliding = stack.transitionCoordinator != nil
      slid = slid || sliding
      if sliding && page.textViews.isEmpty { emptyWhileSliding = true }
      return !sliding && (try? app.held().count) == 2
    }
    #expect(slid)
    #expect(!emptyWhileSliding)
    #expect(try app.held().count == 2)
  }

  /// A writing has a page for as long as one of the pages that showed it is still there.
  @Test func aWritingHasAPageUntilItsLastIsGone() {
    let shown = PagesShown()
    let first = UUID()
    let second = UUID()
    #expect(!shown.has(newer.id))
    shown.add(first, of: newer.id)
    shown.add(second, of: newer.id)
    shown.remove(first, of: newer.id)
    #expect(shown.has(newer.id))
    #expect(!shown.has(older.id))
    shown.remove(second, of: newer.id)
    shown.remove(second, of: newer.id)
    #expect(!shown.has(newer.id))
  }

  /// From the page's own back button.
  @Test func goingBackFromAWritingJustStartedDropsIt() async throws {
    let app = try App(writings: [newer, older])
    defer { app.remove() }
    let page = app.hosted(wide: false)
    try await page.settle(within: busy) { element(labelled: "新しい文書", under: page.view) != nil }
    #expect(try #require(element(labelled: "新しい文書", under: page.view)).accessibilityActivate())
    try await page.settle(within: busy) { !page.textViews.isEmpty }
    #expect(try app.held().count == 3)

    let stack = try #require(page.child(UINavigationController.self))
    #expect(try #require(element(labelled: "戻る", under: page.view)).accessibilityActivate())
    try await page.settle(within: busy) { stack.viewControllers.count == 1 }
    try await page.settle(within: busy) { (try? app.held().count) == 2 }
    #expect(try app.held().count == 2)
  }

  /// The wide screen over a page that is one labelled element, reporting a bottom row
  /// `bottomRow` high.
  private func screen(listOpen: Binding<Bool>, bottomRow: CGFloat = 0) -> some View {
    WideScreen(
      rows: [], open: nil, listOpen: listOpen, choose: { _ in }, create: {}, openSettings: {}
    ) { _ in
      Text(verbatim: "ページ")
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .preference(key: BottomRowHeight.self, value: bottomRow)
    }
  }

  /// A page of sample text under the screen, the list over the first row's writing while
  /// `listOpen`. A snapshot leaves the glass out.
  private func assertWide(_ size: CGSize, listOpen: Bool, testName: String = #function) {
    let suite = "WideScreenTests.\(testName)"
    guard let store = UserDefaults(suiteName: suite) else {
      preconditionFailure("The defaults suite \(suite) can't be opened.")
    }
    store.removePersistentDomain(forName: suite)
    let rows = [
      WritingRow(
        id: UUID(sample: 1), title: "間合いの調整", characterCount: 1920,
        updated: Date(timeIntervalSince1970: 300)),
      WritingRow(
        id: UUID(sample: 2), title: "ものすごく長すぎて入りきらない名前ですよものすごく長すぎて入りきらない名前ですよ",
        characterCount: 12480, updated: Date(timeIntervalSince1970: 200)),
      WritingRow(
        id: UUID(sample: 3), title: "朝", characterCount: 312,
        updated: Date(timeIntervalSince1970: 100)),
    ]
    assertSnapshot(
      of: WideScreen(
        rows: rows, open: rows[0].id, listOpen: .constant(listOpen), choose: { _ in },
        create: {}, openSettings: {}
      ) { leading in
        WritingScreen(
          writing: Writing(title: "間合いの調整", body: Writing.sampleBody), others: [],
          open: { _ in }, edit: { _ in }, photos: [], setting: .constant(.standard),
          typesetting: .constant(false), takingPhoto: .constant(false),
          camera: .standIn(taking: nil), photoTaken: { _ in nil }, leading: leading)
      }
      .defaultAppStorage(store)
      .frame(width: size.width, height: size.height)
      .background(Color(.systemBackground)),
      as: .image(precision: 1, perceptualPrecision: 0.995, layout: .sizeThatFits),
      named: "\(Int(size.width))x\(Int(size.height))",
      testName: testName)
  }
}

/// The app over writings kept in a directory of its own, whose edits rest too long to be saved
/// by resting: only leaving a page saves them.
@MainActor
private struct App {
  private let directory: URL
  private let store: FileWritingStore
  private let counting: CountingStore
  private let library: WritingLibrary
  private let path: [Writing.ID]

  init(writings: [Writing], opening path: [Writing.ID] = []) throws {
    directory = FileManager.default.temporaryDirectory.appending(
      path: "WideScreenTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    store = FileWritingStore(directory: directory)
    for writing in writings {
      try store.save(writing)
    }
    counting = CountingStore(store)
    library = WritingLibrary(store: counting, rest: .seconds(600))
    self.path = path
  }

  func remove() {
    try? FileManager.default.removeItem(at: directory)
  }

  /// The app at a regular width when `wide`, and a compact one otherwise.
  func view(wide: Bool) -> some View {
    RootView(
      library: library, photoStore: PhotoStore(directory: directory.appending(path: "Photos")),
      path: path
    )
    .environment(\.horizontalSizeClass, wide ? .regular : .compact)
  }

  /// The app in a window the size of an iPad on its side, at a regular width when `wide` and a
  /// compact one otherwise.
  func hosted(wide: Bool) -> HostedPage {
    HostedPage(view(wide: wide), size: CGSize(width: 1180, height: 820))
  }

  func editor(in page: HostedPage) throws -> PlaceholderTextView {
    try #require(page.textViews.first as? PlaceholderTextView)
  }

  /// The title on the page: the editor's first line.
  func title(in page: HostedPage) throws -> String {
    let text = try editor(in: page).text ?? ""
    return String(text.prefix { $0 != "\n" })
  }

  /// Opens the list from the button of the bar that stands in for the title once it has scrolled
  /// off: a test doesn't reach the elements of what the text view holds, the page's own button
  /// among them.
  func openTheList(in page: HostedPage) async throws {
    let editor = try editor(in: page)
    editor.resignFirstResponder()
    try await page.settle(within: busy) {
      editor.contentOffset.y = 200
      return element(labelled: "一覧を開く", under: page.view) != nil
    }
    #expect(try #require(element(labelled: "一覧を開く", under: page.view)).accessibilityActivate())
    try await page.settle(within: busy) { element(labelled: "新しい文書", under: page.view) != nil }
    #expect(element(labelled: "新しい文書", under: page.view) != nil)
  }

  /// How many times the app has read every writing from the store.
  var reads: Int {
    counting.reads.withLock { $0 }
  }

  /// The writing with `id` as the store keeps it.
  func stored(_ id: Writing.ID) throws -> Writing {
    try #require(try store.all().first { $0.id == id })
  }

  /// Every writing the library holds, those started and not yet typed in included.
  func held() throws -> [Writing] {
    try #require(library.writings).get()
  }
}

/// A store that counts how many times every writing is read from it.
nonisolated private final class CountingStore: WritingStore {
  let reads = Mutex(0)
  private let store: FileWritingStore

  init(_ store: FileWritingStore) {
    self.store = store
  }

  func all() throws -> [Writing] {
    reads.withLock { $0 += 1 }
    return try store.all()
  }

  func save(_ writing: Writing) throws {
    try store.save(writing)
  }
}

extension Writing {
  /// The title and the body together.
  fileprivate var text: String {
    title + "\n" + body
  }
}

/// How long a step is waited for: the main actor is shared with the snapshot tests running
/// beside these, which can hold it for tens of seconds.
private let busy: TimeInterval = 60
