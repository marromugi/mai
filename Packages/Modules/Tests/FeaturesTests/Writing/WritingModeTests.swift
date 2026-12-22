import SnapshotTesting
import SwiftUI
import Testing
import Typesetting
import UIKit

@testable import Features

@MainActor
struct WritingModeTests {
  @Test(arguments: [false, true])
  func scrollingStopsOnlyInTheMode(_ typesetting: Bool) throws {
    let page = HostedPage(screen(typesetting: typesetting))
    let editor = try #require(page.scrollViews.first as? PlaceholderTextView)
    #expect(editor.takes(editor.panGestureRecognizer, at: .zero) != typesetting)
  }

  @Test func aWritingOpensOutOfTheMode() throws {
    let page = HostedPage(
      WritingView(
        writing: Writing(title: "間合いの調整", body: Writing.sampleBody), others: [], open: { _ in },
        edit: { _ in },
        photos: [],
        setting: .constant(.standard), camera: .standIn(taking: nil), photoTaken: { _ in nil },
        leading: .standIn))
    let editor = try #require(page.scrollViews.first as? PlaceholderTextView)
    #expect(editor.takes(editor.panGestureRecognizer, at: .zero))
  }

  /// Scrolled to the page's end, entering and leaving the mode leaves the text where it was.
  @Test func theModeKeepsThePageWhereItWas() throws {
    let large = try #require(BodySetting(base: 24, lineHeight: 44, tracking: 200))
    let page = HostedPage(screen(typesetting: false, setting: large))
    let scrollView = try #require(page.scrollViews.first)
    let end =
      scrollView.contentSize.height + scrollView.adjustedContentInset.bottom
      - scrollView.bounds.height
    try #require(end > 0)
    scrollView.setContentOffset(CGPoint(x: 0, y: end), animated: false)
    let before = scrollView.convert(CGPoint.zero, to: nil).y
    page.show(screen(typesetting: true, setting: large))
    #expect(scrollView.convert(CGPoint.zero, to: nil).y == before)
    page.show(screen(typesetting: false, setting: large))
    #expect(scrollView.convert(CGPoint.zero, to: nil).y == before)
  }

  /// What the page keeps the caret and the text's end within stops above the bottom fade, as tall
  /// as the writing's own body setting makes it.
  @Test(arguments: [BodySetting.standard, BodySetting(base: 24, lineHeight: 44, tracking: 200)])
  func thePageShowsItsTextAboveTheBottomFade(_ setting: BodySetting?) throws {
    let setting = try #require(setting)
    let page = HostedPage(screen(typesetting: false, setting: setting))
    let scrollView = try #require(page.scrollViews.first)
    // The text stops a fade's height above the bottom row's top.
    let above = scrollView.bounds.inset(by: scrollView.safeAreaInsets)
    let shown = scrollView.bounds.inset(by: scrollView.adjustedContentInset)
    let fade = EdgeFade.height(TypeScale(.large, body: setting))
    #expect(fade > EdgeFade.height(TypeScale.standard) || setting == .standard)
    #expect(above.maxY - shown.maxY >= fade)
  }

  /// At the top the title is on the page and no header shows; scrolled to the end, the header
  /// stands in for it.
  @Test(arguments: [false, true])
  func theHeaderShowsOnceTheTitleScrollsOff(_ scrolled: Bool) throws {
    let large = try #require(BodySetting(base: 24, lineHeight: 44, tracking: 200))
    let page = HostedPage(screen(typesetting: false, setting: large))
    if scrolled {
      let scrollView = try #require(page.scrollViews.first)
      let end =
        scrollView.contentSize.height + scrollView.adjustedContentInset.bottom
        - scrollView.bounds.height
      try #require(end > 0)
      scrollView.setContentOffset(CGPoint(x: 0, y: end), animated: false)
      page.settle()
    }
    assertSnapshot(
      of: page.image(), as: .image(precision: 1, perceptualPrecision: 0.995),
      named: scrolled ? "scrolled" : "top")
  }

  /// Scrolled past the title with the keyboard up, the header doesn't show; with it down again, it
  /// does. The bottom row is in neither picture: a snapshot leaves the glass out and draws what is
  /// on it in white.
  @Test(arguments: [true, false])
  func theKeyboardTakesTheHeaderAndBottomRowAway(_ keyboardUp: Bool) throws {
    let large = try #require(BodySetting(base: 24, lineHeight: 44, tracking: 200))
    let page = HostedPage(
      screen(typesetting: false, setting: large).transaction { $0.animation = nil })
    defer { postKeyboard(shown: false) }
    let scrollView = try #require(page.scrollViews.first)
    let end =
      scrollView.contentSize.height + scrollView.adjustedContentInset.bottom
      - scrollView.bounds.height
    try #require(end > 0)
    // Short of the end, so taking the bottom row away doesn't clamp the offset.
    scrollView.setContentOffset(CGPoint(x: 0, y: (end / 2).rounded()), animated: false)
    postKeyboard(shown: true)
    page.settle()
    if !keyboardUp {
      postKeyboard(shown: false)
      page.settle()
    }
    assertSnapshot(
      of: page.image(), as: .image(precision: 1, perceptualPrecision: 0.995),
      named: keyboardUp ? "up" : "downAgain")
  }
}

private func screen(typesetting: Bool, setting: BodySetting = .standard) -> WritingScreen {
  WritingScreen(
    writing: Writing(title: "間合いの調整", body: Writing.sampleBody), others: [], open: { _ in },
    edit: { _ in },
    photos: [],
    setting: .constant(setting),
    typesetting: .constant(typesetting),
    takingPhoto: .constant(false),
    camera: .standIn(taking: nil),
    photoTaken: { _ in nil }, leading: .standIn)
}

/// Tells the screens that the keyboard is coming up or going down, as UIKit does.
private func postKeyboard(shown: Bool) {
  NotificationCenter.default.post(
    name: shown
      ? UIResponder.keyboardWillShowNotification : UIResponder.keyboardWillHideNotification,
    object: nil)
}
