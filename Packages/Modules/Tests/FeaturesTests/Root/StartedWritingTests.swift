import SwiftUI
import Testing
import UIKit

@testable import Features

@MainActor
struct StartedWritingTests {
  /// The page of a writing started from the list offers the day as its title, and still does once
  /// it is edited.
  @Test func theListsNewWritingIsOfferedTheDay() async throws {
    let directory = try emptyDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let writings = FileWritingStore(directory: directory)
    try writings.save(Writing(title: "前から", body: "本文", updated: Date(timeIntervalSince1970: 0)))
    let page = HostedPage(
      RootView(
        store: writings, photoStore: PhotoStore(directory: directory.appending(path: "Photos"))))
    let stack = try #require(page.child(UINavigationController.self))
    try await page.settle { element(labelled: "新しい文書", under: stack.view) != nil }

    let before = Date.now.dayTitle(in: .current)
    #expect(try #require(element(labelled: "新しい文書", under: stack.view)).accessibilityActivate())
    try await page.settle { !page.textViews.isEmpty }
    let editor = try #require(page.textViews.first as? PlaceholderTextView)
    let day = try #require(editor.placeholder.text)
    #expect([before, Date.now.dayTitle(in: .current)].contains(day))

    editor.insertText("\n書いた")
    page.settle()
    #expect(editor.placeholder.text == day)

  }

  /// Only the page of the writing started is offered its day.
  @Test(arguments: [true, false])
  func onlyTheWritingStartedIsOfferedItsDay(_ isStarted: Bool) throws {
    let untitled = Writing(title: "", body: "本文")
    let library = WritingLibrary(store: FileWritingStore(directory: try emptyDirectory()))
    library.load(seedingWhenEmpty: [untitled])
    let started = StartedWriting(id: isStarted ? untitled.id : UUID(), dayTitle: "2026年12月19日")
    let page = HostedPage(
      OpenWriting(
        id: untitled.id, library: library,
        photos: WritingPhotos(store: PhotoStore(directory: try emptyDirectory())),
        setting: .constant(.standard), open: { _ in }, edit: { _, _ in }, photoTaken: { _ in nil },
        leading: .standIn,
        started: .constant(started)))
    let editor = try #require(page.textViews.first as? PlaceholderTextView)
    #expect(editor.placeholder.text == (isStarted ? "2026年12月19日" : "タイトル"))
  }
}

private func emptyDirectory() throws -> URL {
  let directory = FileManager.default.temporaryDirectory.appending(
    path: "StartedWritingTests-\(UUID().uuidString)", directoryHint: .isDirectory)
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
  return directory
}

/// The accessibility element under `root` labelled `label`.
@MainActor
private func element(labelled label: String, under root: NSObject) -> NSObject? {
  elements(under: root).first { $0.accessibilityLabel == label }
}

@MainActor
private func elements(under root: NSObject) -> [NSObject] {
  var found: [NSObject] = []
  var pending = [root]
  while let next = pending.popLast(), found.count < 10_000 {
    found.append(next)
    if let elements = next.accessibilityElements as? [NSObject] {
      pending.append(contentsOf: elements)
    } else if let view = next as? UIView {
      pending.append(contentsOf: view.subviews)
    }
  }
  return found
}
