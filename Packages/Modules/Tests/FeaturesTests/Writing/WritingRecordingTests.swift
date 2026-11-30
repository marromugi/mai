import SnapshotTesting
import SwiftUI
import Testing
import Typesetting
import UIKit

@testable import Features

@MainActor
struct WritingRecordingTests {
  private let mark = BodyRecording.character
  private let id = UUID()
  /// The recording in the snapshots.
  private let shown = UUID(sample: 1)

  /// A recording put in stands on a line of its own in the body, the caret on the line after it.
  @Test(
    arguments: [
      ("朝", "一行", nil, "一行\n\u{FFFC}\n", 3),
      ("朝", "一行\n", nil, "一行\n\u{FFFC}\n", 3),
      ("朝", "", nil, "\u{FFFC}\n", 0),
      ("", "", nil, "\u{FFFC}\n", 0),
      ("朝", "一行\n二行", 0, "\u{FFFC}\n一行\n二行", 0),
      ("朝", "一行\n二行", 3, "一\n\u{FFFC}\n行\n二行", 2),
      ("朝", "一行\n二行", 4, "一行\n\u{FFFC}\n二行", 3),
      ("朝", "一行\n二行", 5, "一行\n\u{FFFC}\n二行", 3),
    ] as [(String, String, Int?, String, Int)])
  func aRecordingGoesInOnItsOwnLine(
    _ title: String, _ body: String, _ place: Int?, _ after: String, _ location: Int
  ) throws {
    let edited = Edited(Writing(title: title, body: body))
    let handle = EditorHandle()
    let page = HostedPage(edited.page(handle))
    let editor = try editor(in: page)
    handle.insert(id, at: place)
    #expect(edited.writing.title == title)
    #expect(edited.writing.body == after)
    #expect(edited.writing.recordings == [BodyRecording(id: id, location: location)])
    let start = editor.bodyStart + location
    #expect(editor.selectedRange == NSRange(location: start + 2, length: 0))
  }

  /// Undo takes the recording back out, and redo puts it in again.
  @Test func undoTakesARecordingOut() throws {
    let edited = Edited(Writing(title: "朝", body: "一行"))
    let handle = EditorHandle()
    let page = HostedPage(edited.page(handle))
    let editor = try editor(in: page)
    editor.becomeFirstResponder()
    handle.insert(id, at: nil)
    page.settle()
    editor.undoManager?.undo()
    #expect(edited.writing.body == "一行")
    #expect(edited.writing.recordings.isEmpty)
    page.settle()
    editor.undoManager?.redo()
    #expect(edited.writing.recordings == [BodyRecording(id: id, location: 3)])
  }

  /// Deleting a recording's character takes it out of the writing, and undo brings it back.
  @Test func aDeletedRecordingComesBackOnUndo() throws {
    let edited = Edited(writing("一行\n\(mark)\n二行", at: 3))
    let page = HostedPage(edited.page(EditorHandle()))
    let editor = try editor(in: page)
    editor.becomeFirstResponder()
    editor.selectedRange = NSRange(location: 6, length: 0)
    editor.deleteBackward()
    #expect(edited.writing.body == "一行\n\n二行")
    #expect(edited.writing.recordings.isEmpty)
    page.settle()
    editor.undoManager?.undo()
    #expect(edited.writing.recordings == [BodyRecording(id: id, location: 3)])
  }

  /// Typing before a recording moves it along with the text.
  @Test func typingMovesARecording() throws {
    let edited = Edited(writing("一行\n\(mark)\n", at: 3))
    let page = HostedPage(edited.page(EditorHandle()))
    let editor = try editor(in: page)
    editor.selectedRange = NSRange(location: 2, length: 0)
    editor.insertText("追")
    #expect(edited.writing.recordings == [BodyRecording(id: id, location: 4)])
    // Beside it, what is typed is text.
    editor.selectedRange = NSRange(location: 7, length: 0)
    editor.insertText("隣")
    #expect(edited.writing.body == "追一行\n\(mark)隣\n")
    #expect(edited.writing.recordings == [BodyRecording(id: id, location: 4)])
  }

  /// A recording cut goes with the text around it, and is pasted where the caret is; undo takes each
  /// back. Elsewhere, what was copied is text without it.
  @Test func aRecordingIsCutAndPasted() throws {
    let edited = Edited(writing("一行\n\(mark)\n二行", at: 3))
    let page = HostedPage(edited.page(EditorHandle()))
    let editor = try editor(in: page)
    editor.ownPasteboard = UIPasteboard.withUniqueName()
    defer { UIPasteboard.remove(withName: editor.pasteboard.name) }
    editor.becomeFirstResponder()
    editor.selectedRange = NSRange(location: 4, length: 3)
    editor.cut(nil)
    #expect(edited.writing.body == "一行二行")
    #expect(edited.writing.recordings.isEmpty)
    #expect(editor.pasteboard.string == "\n\n")
    #expect(editor.canPerformAction(#selector(UITextView.paste(_:)), withSender: nil))
    page.settle()
    editor.selectedRange = NSRange(location: 5, length: 0)
    editor.paste(nil)
    #expect(edited.writing.body == "一行二\n\(mark)\n行")
    #expect(edited.writing.recordings == [BodyRecording(id: id, location: 4)])
    #expect(editor.selectedRange == NSRange(location: 8, length: 0))
    page.settle()
    editor.undoManager?.undo()
    #expect(edited.writing.body == "一行二行")
    page.settle()
    editor.undoManager?.undo()
    #expect(edited.writing.body == "一行\n\(mark)\n二行")
    #expect(edited.writing.recordings == [BodyRecording(id: id, location: 3)])
  }

  /// The page's editor copies to the device's pasteboard.
  @Test func thePageCopiesToTheDevicesPasteboard() throws {
    let editor = try editor(in: HostedPage(Edited(writing("\(mark)", at: 0)).page(EditorHandle())))
    #expect(editor.pasteboard === UIPasteboard.general)
  }

  /// A recording copied is pasted as another player of it; in the title only its text is.
  @Test func aRecordingIsCopied() throws {
    let edited = Edited(writing("\(mark)\n二行", at: 0))
    let page = HostedPage(edited.page(EditorHandle()))
    let editor = try editor(in: page)
    editor.ownPasteboard = UIPasteboard.withUniqueName()
    defer { UIPasteboard.remove(withName: editor.pasteboard.name) }
    editor.selectedRange = NSRange(location: 2, length: 1)
    editor.copy(nil)
    #expect(edited.writing.body == "\(mark)\n二行")
    editor.selectedRange = NSRange(location: 6, length: 0)
    editor.paste(nil)
    #expect(edited.writing.body == "\(mark)\n二行\(mark)")
    #expect(
      edited.writing.recordings == [
        BodyRecording(id: id, location: 0), BodyRecording(id: id, location: 4),
      ])
    editor.selectedRange = NSRange(location: 0, length: 0)
    editor.paste(nil)
    #expect(edited.writing.title == "朝")
    #expect(edited.writing.recordings.count == 2)
  }

  /// Everything cut and pasted back is the writing it was.
  @Test func theWholeTextIsCutAndPasted() throws {
    let edited = Edited(writing("一行\n\(mark)\n二行", at: 3))
    let page = HostedPage(edited.page(EditorHandle()))
    let editor = try editor(in: page)
    editor.ownPasteboard = UIPasteboard.withUniqueName()
    defer { UIPasteboard.remove(withName: editor.pasteboard.name) }
    editor.selectedRange = NSRange(location: 0, length: 9)
    editor.cut(nil)
    #expect(edited.writing.title.isEmpty)
    #expect(edited.writing.body.isEmpty)
    editor.paste(nil)
    #expect(edited.writing.title == "朝")
    #expect(edited.writing.body == "一行\n\(mark)\n二行")
    #expect(edited.writing.recordings == [BodyRecording(id: id, location: 3)])
  }

  /// A recording alone can be copied and pasted, text without one is copied as text, and a copy that
  /// names recordings where it has none is pasted without them.
  @Test func whatIsCopiedIsTheSelections() throws {
    let edited = Edited(writing("\(mark)\n二行", at: 0))
    let page = HostedPage(edited.page(EditorHandle()))
    let editor = try editor(in: page)
    editor.ownPasteboard = UIPasteboard.withUniqueName()
    defer { UIPasteboard.remove(withName: editor.pasteboard.name) }
    editor.selectedRange = NSRange(location: 4, length: 2)
    #expect(!editor.copyWithRecordings())
    #expect(!editor.canPerformAction(#selector(UITextView.paste(_:)), withSender: nil))
    editor.selectedRange = NSRange(location: 2, length: 1)
    #expect(editor.copyWithRecordings())
    #expect(editor.canPerformAction(#selector(UITextView.paste(_:)), withSender: nil))
    let odd = CopiedText(
      text: "三行",
      recordings: [BodyRecording(id: id, location: 1), BodyRecording(id: id, location: 99)])
    editor.pasteboard.setData(try JSONEncoder().encode(odd), forPasteboardType: CopiedText.type)
    editor.selectedRange = NSRange(location: 6, length: 0)
    editor.paste(nil)
    #expect(edited.writing.body == "\(mark)\n二行三行")
    #expect(edited.writing.recordings == [BodyRecording(id: id, location: 0)])
  }

  /// A cut or a paste that would take a recording into the title is dropped.
  @Test func cuttingAndPastingLeaveTheTitleWithoutRecordings() throws {
    let edited = Edited(
      Writing(
        title: "朝", body: "\(mark)\n\(mark)",
        recordings: [BodyRecording(id: id, location: 0), BodyRecording(id: shown, location: 2)]))
    let page = HostedPage(edited.page(EditorHandle()))
    let editor = try editor(in: page)
    editor.ownPasteboard = UIPasteboard.withUniqueName()
    defer { UIPasteboard.remove(withName: editor.pasteboard.name) }
    editor.selectedRange = NSRange(location: 1, length: 3)
    editor.cut(nil)
    #expect(edited.writing.recordings.count == 2)
    let start = editor.beginningOfDocument
    let from = try #require(editor.position(from: start, offset: 1))
    let to = try #require(editor.position(from: start, offset: 2))
    let lineBreak = try #require(editor.textRange(from: from, to: to))
    let delegate = try #require(editor.pasteDelegate)
    _ = delegate.textPasteConfigurationSupporting?(
      editor, performPasteOf: NSAttributedString(string: "字"), to: lineBreak)
    #expect(edited.writing.title == "朝")
    #expect(edited.writing.recordings.count == 2)
    // With a line break of its own the recording stays in the body.
    #expect(
      editor.delegate?.textView?(
        editor, shouldChangeTextIn: NSRange(location: 1, length: 1), replacementText: "字\n")
        == true)
  }

  /// A recording put in inside a link parts it: the player isn't on it.
  @Test func aRecordingInALinkIsNotOnIt() throws {
    let url = try #require(URL(string: "https://example.com/"))
    let edited = Edited(
      Writing(title: "朝", body: "前リンク後", links: [BodyLink(range: 1..<4, url: url)]))
    let handle = EditorHandle()
    let page = HostedPage(edited.page(handle))
    let editor = try editor(in: page)
    editor.becomeFirstResponder()
    editor.selectedRange = NSRange(location: 4, length: 0)
    handle.insert(id, at: handle.caret)
    #expect(edited.writing.body == "前リ\n\(mark)\nンク後")
    #expect(edited.writing.links.map(\.range) == [1..<2, 5..<7])
  }

  /// What stands for something else in pasted text isn't put in.
  @Test func anotherObjectIsNotPasted() throws {
    let edited = Edited(Writing(title: "朝", body: "一行"))
    let editor = try editor(in: HostedPage(edited.page(EditorHandle())))
    let end = try #require(editor.textRange(from: editor.endOfDocument, to: editor.endOfDocument))
    _ = editor.pasteDelegate?.textPasteConfigurationSupporting?(
      editor, performPasteOf: NSAttributedString(string: "\(mark)字"), to: end)
    #expect(edited.writing.body == "一行字")
  }

  /// Undo goes on past a recording put in.
  @Test func undoGoesPastARecording() throws {
    let edited = Edited(Writing(title: "朝", body: "一行"))
    let handle = EditorHandle()
    let page = HostedPage(edited.page(handle))
    let editor = try editor(in: page)
    editor.becomeFirstResponder()
    editor.selectedRange = NSRange(location: 4, length: 0)
    editor.insertText("あ")
    page.settle()
    handle.insert(id, at: nil)
    page.settle()
    editor.undoManager?.undo()
    #expect(edited.writing.body == "一行あ")
    page.settle()
    editor.undoManager?.undo()
    #expect(edited.writing.body == "一行")
  }

  /// Text being composed is taken in before a recording is put in after it.
  @Test func aRecordingGoesInAfterTextBeingComposed() throws {
    let edited = Edited(Writing(title: "朝", body: "一行"))
    let handle = EditorHandle()
    let page = HostedPage(edited.page(handle))
    let editor = try editor(in: page)
    editor.becomeFirstResponder()
    editor.selectedRange = NSRange(location: 4, length: 0)
    editor.setMarkedText("あい", selectedRange: NSRange(location: 2, length: 0))
    handle.insert(id, at: handle.caret)
    #expect(editor.markedTextRange == nil)
    #expect(edited.writing.body == "一行あい\n\(mark)\n")
    #expect(edited.writing.recordings == [BodyRecording(id: id, location: 5)])
  }

  /// There is a caret only while the editor has the keyboard.
  @Test func theCaretIsTheEditorsWhileItHasTheKeyboard() throws {
    let handle = EditorHandle()
    let page = HostedPage(Edited(Writing(title: "朝", body: "一行")).page(handle))
    let editor = try editor(in: page)
    editor.selectedRange = NSRange(location: 1, length: 2)
    #expect(handle.caret == nil)
    editor.becomeFirstResponder()
    editor.selectedRange = NSRange(location: 1, length: 2)
    #expect(handle.caret == 3)
  }

  /// The line break between the title and a recording isn't deleted: the title holds none.
  @Test func aRecordingStaysOutOfTheTitle() throws {
    let edited = Edited(writing("\(mark)\n", at: 0))
    let page = HostedPage(edited.page(EditorHandle()))
    let editor = try editor(in: page)
    let joins = NSRange(location: 1, length: 1)
    #expect(
      editor.delegate?.textView?(editor, shouldChangeTextIn: joins, replacementText: "") == false)
    let whole = NSRange(location: 1, length: 2)
    #expect(
      editor.delegate?.textView?(editor, shouldChangeTextIn: whole, replacementText: "") == true)
  }

  /// The player is laid out across the line, as tall as it asks, and loses its place to no text.
  @Test func thePlayerIsAcrossTheLine() async throws {
    let edited = Edited(writing("一行\n\(mark)\n二行", at: 3))
    let page = HostedPage(edited.page(EditorHandle()))
    let editor = try editor(in: page)
    try await page.settle { playerView(in: editor) != nil }
    let player = try #require(playerView(in: editor))
    let frame = player.convert(player.bounds, to: editor)
    let lines = try #require(editor.lines)
    let area = lines.scale.typeArea(width: 402)
    #expect(abs(frame.minX - area.margin) < 1)
    #expect(abs(frame.width - area.lineLength) < 1)
    let height = RecordingPlayer.height(lines.scale) + lines.scale.space(.s) * 2
    #expect(abs(frame.height - height) < 1)
    let before = try caret(3, in: editor)
    let after = try caret(7, in: editor)
    #expect(before.maxY <= frame.minY + 1)
    #expect(after.minY >= frame.maxY - 1)
  }

  @Test(arguments: [ColorScheme.light, .dark])
  func players(_ scheme: ColorScheme) {
    let info = RecordingInfo(
      duration: 131, measured: (0..<64).map { abs(sin(Float($0) / 5)) * 0.6 })
    assertSnapshot(
      of: VStack(spacing: 16) {
        RecordingPlayerFace(
          id: shown, info: info, missing: false, playing: false, position: nil, toggle: {})
        RecordingPlayerFace(
          id: shown, info: info, missing: false, playing: true, position: 50, toggle: {})
        RecordingPlayerFace(
          id: shown, info: nil, missing: true, playing: false, position: nil, toggle: {})
      }
      .padding(24)
      .frame(width: 402)
      .background(Color(.systemBackground))
      .environment(\.colorScheme, scheme),
      as: .image(precision: 1, perceptualPrecision: 0.995, layout: .sizeThatFits),
      named: scheme == .dark ? "dark" : "light")
  }

  /// At the largest size, with an hour's recording, the player stays within its line.
  @Test func playersAtTheLargestSize() {
    let hour = RecordingInfo(
      duration: 3731, measured: (0..<64).map { abs(sin(Float($0) / 5)) * 0.6 })
    assertSnapshot(
      of: VStack(spacing: 16) {
        RecordingPlayerFace(
          id: shown, info: hour, missing: false, playing: false, position: nil, toggle: {})
        RecordingPlayerFace(
          id: shown, info: nil, missing: true, playing: false, position: nil, toggle: {})
      }
      .padding(24)
      .frame(width: 320)
      .background(Color(.systemBackground))
      .environment(\.dynamicTypeSize, .accessibility5),
      as: .image(precision: 1, perceptualPrecision: 0.995, layout: .sizeThatFits))
  }

  @Test func recordingMeter() {
    assertSnapshot(
      of: RecordingMeter(
        id: shown, levels: (0..<200).map { abs(sin(Float($0) / 12)) * 0.6 }, duration: 83
      )
      .padding()
      .frame(width: 402)
      .background(Color(.systemBackground)),
      as: .image(precision: 1, perceptualPrecision: 0.995, layout: .sizeThatFits))
  }

  private func writing(_ body: String, at location: Int) -> Writing {
    Writing(title: "朝", body: body, recordings: [BodyRecording(id: id, location: location)])
  }

  private func editor(in page: HostedPage) throws -> PlaceholderTextView {
    try #require(page.textViews.first as? PlaceholderTextView)
  }

  private func caret(_ offset: Int, in editor: UITextView) throws -> CGRect {
    editor.caretRect(
      for: try #require(editor.position(from: editor.beginningOfDocument, offset: offset)))
  }

  private func playerView(in view: UIView) -> RecordingAttachmentView? {
    if let view = view as? RecordingAttachmentView { return view }
    return view.subviews.lazy.compactMap { playerView(in: $0) }.first
  }
}

/// A writing edited on its page.
@MainActor
private final class Edited {
  var writing: Writing

  init(_ writing: Writing) {
    self.writing = writing
  }

  func page(_ handle: EditorHandle) -> some View {
    WritingPage(
      writing: writing, edit: { $0(&self.writing) }, photos: [], width: 402, editor: handle,
      back: {}, titleCutOff: { _ in })
  }
}
