import SwiftUI
import Testing
import UIKit

@testable import Features

@MainActor
struct LeadingButtonTests {
  /// The mark at the page's top is called by what it was handed as, and a tap on it does what
  /// was handed in with it.
  @Test(arguments: [
    (LeadingButton.Kind.back, "戻る"), (.openList, "一覧を開く"), (.closeList, "一覧を閉じる"),
  ])
  func aTapOnThePagesMarkDoesWhatWasHandedIn(_ kind: LeadingButton.Kind, label: String) throws {
    var taps = 0
    let page = HostedPage(PageMark(leading: LeadingButton(kind: kind) { taps += 1 }))
    let mark = try #require(element(labelled: label, under: page.view))
    #expect(mark.accessibilityActivate())
    #expect(taps == 1)
  }

  /// So is the button of the bar that stands in for the title, which calls going back closing.
  @Test(arguments: [
    (LeadingButton.Kind.back, "閉じる"), (.openList, "一覧を開く"), (.closeList, "一覧を閉じる"),
  ])
  func aTapOnTheBarsButtonDoesWhatWasHandedIn(_ kind: LeadingButton.Kind, label: String) throws {
    var taps = 0
    let page = HostedPage(
      WritingHeader(title: "朝", width: 402, leading: LeadingButton(kind: kind) { taps += 1 }))
    let button = try #require(element(labelled: label, under: page.view))
    #expect(button.accessibilityActivate())
    #expect(taps == 1)
  }

  /// A page pushed on the app's stack is handed back: a tap on its bar's button leaves it for the
  /// list. The bar's, since a test doesn't reach the elements of what the text view holds.
  @Test func aTapOnAPushedPagesButtonGoesBack() async throws {
    let directory = FileManager.default.temporaryDirectory.appending(
      path: "LeadingButtonTests-\(UUID().uuidString)", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let writings = FileWritingStore(directory: directory)
    let writing = Writing(title: "前から", body: Writing.sampleBody)
    try writings.save(writing)
    let page = HostedPage(
      RootView(
        store: writings, photoStore: PhotoStore(directory: directory.appending(path: "Photos")),
        path: [writing.id]))
    let stack = try #require(page.child(UINavigationController.self))
    try await page.settle(within: busy) { !page.textViews.isEmpty }
    #expect(stack.viewControllers.count == 2)
    // The title scrolled off, so the bar stands in for it.
    let editor = try #require(page.textViews.first)
    editor.contentOffset.y = 200
    try await page.settle(within: busy) { element(labelled: "閉じる", under: page.view) != nil }

    #expect(try #require(element(labelled: "閉じる", under: page.view)).accessibilityActivate())
    try await page.settle(within: busy) { stack.viewControllers.count == 1 }
    #expect(stack.viewControllers.count == 1)
  }
}

/// How long the pushed page's test waits for each step: the main actor it runs on is shared with
/// the snapshot tests running beside it, which can hold it for tens of seconds.
private let busy: TimeInterval = 60
