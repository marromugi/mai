import SwiftUI
import Testing
import UIKit

@testable import Features

/// A page whose body is a recording, 「声」, then a photo; a second photo stands nowhere.
@MainActor
struct BodyPhotoEditingTests {
  private let mark = BodyRecording.character
  private let voice = UUID(sample: 9)
  private let photo = UUID(sample: 1)
  private let loose = UUID(sample: 2)

  private var written: Writing {
    Writing(
      title: "朝", body: "\(mark)声\(mark)", recordings: [BodyRecording(id: voice, location: 0)],
      photos: [photo, loose], placedPhotos: [BodyPhoto(id: photo, location: 2)])
  }

  /// The editor holds the recording and the photo where they stand, and knows which is the photo.
  @Test func theEditorHoldsThePhotoWhereItStands() throws {
    let editor = try editor(in: HostedPage(Edited(written).page))
    #expect(
      editor.textRecordings == [
        BodyRecording(id: voice, location: 2), BodyRecording(id: photo, location: 4),
      ])
    #expect(editor.photoIDs == [photo, loose])
  }

  /// Typing moves each, and each stays what it was.
  @Test func typingKeepsThePhotoAPhoto() throws {
    let edited = Edited(written)
    let editor = try editor(in: HostedPage(edited.page))
    editor.becomeFirstResponder()
    editor.selectedRange = NSRange(location: 2, length: 0)
    editor.insertText("あ")
    #expect(edited.writing.body == "あ\(mark)声\(mark)")
    #expect(edited.writing.recordings == [BodyRecording(id: voice, location: 1)])
    #expect(edited.writing.placedPhotos == [BodyPhoto(id: photo, location: 3)])
  }

  /// A photo cut stands nowhere, and pasted stands where the caret was.
  @Test func aPhotoIsCutAndPasted() throws {
    let edited = Edited(written)
    let page = HostedPage(edited.page)
    let editor = try editor(in: page)
    editor.ownPasteboard = UIPasteboard.withUniqueName()
    defer { UIPasteboard.remove(withName: editor.pasteboard.name) }
    editor.becomeFirstResponder()
    editor.selectedRange = NSRange(location: 4, length: 1)
    editor.cut(nil)
    #expect(edited.writing.body == "\(mark)声")
    #expect(edited.writing.placedPhotos == [])
    #expect(edited.writing.loosePhotos == [photo, loose])
    page.settle()
    editor.selectedRange = NSRange(location: 2, length: 0)
    editor.paste(nil)
    #expect(edited.writing.body == "\(mark)\(mark)声")
    #expect(edited.writing.placedPhotos == [BodyPhoto(id: photo, location: 0)])
    #expect(edited.writing.recordings == [BodyRecording(id: voice, location: 1)])
  }

  /// A photo copied is not pasted where it already stands: its character is left out.
  @Test func aPhotoStandingIsNotPastedAgain() throws {
    let edited = Edited(written)
    let page = HostedPage(edited.page)
    let editor = try editor(in: page)
    editor.ownPasteboard = UIPasteboard.withUniqueName()
    defer { UIPasteboard.remove(withName: editor.pasteboard.name) }
    editor.becomeFirstResponder()
    editor.selectedRange = NSRange(location: 3, length: 2)
    editor.copy(nil)
    page.settle()
    editor.selectedRange = NSRange(location: 2, length: 0)
    editor.paste(nil)
    #expect(edited.writing.body == "声\(mark)声\(mark)")
    #expect(edited.writing.recordings == [BodyRecording(id: voice, location: 1)])
    #expect(edited.writing.placedPhotos == [BodyPhoto(id: photo, location: 3)])
  }

  /// A photo copied alone and left out pastes nothing, and the text selected stays.
  @Test func aPhotoLeftOutLeavesTheSelection() throws {
    let edited = Edited(written)
    let page = HostedPage(edited.page)
    let editor = try editor(in: page)
    editor.ownPasteboard = UIPasteboard.withUniqueName()
    defer { UIPasteboard.remove(withName: editor.pasteboard.name) }
    editor.becomeFirstResponder()
    editor.selectedRange = NSRange(location: 4, length: 1)
    editor.copy(nil)
    page.settle()
    editor.selectedRange = NSRange(location: 3, length: 1)
    editor.paste(nil)
    #expect(editor.text == "朝\n\(mark)声\(mark)")
    #expect(edited.writing.body == written.body)
  }

  /// What a build before photos were told apart copied is still pasted with its recordings.
  @Test func whatAnEarlierBuildCopiedIsPasted() throws {
    let edited = Edited(written)
    let page = HostedPage(edited.page)
    let editor = try editor(in: page)
    editor.ownPasteboard = UIPasteboard.withUniqueName()
    defer { UIPasteboard.remove(withName: editor.pasteboard.name) }
    let earlier = #"{"text":"\#(mark)","recordings":[{"id":"\#(voice.uuidString)","location":0}]}"#
    editor.pasteboard.setData(Data(earlier.utf8), forPasteboardType: CopiedText.type)
    editor.becomeFirstResponder()
    editor.selectedRange = NSRange(location: 3, length: 0)
    editor.paste(nil)
    #expect(edited.writing.recordings.map(\.id) == [voice, voice])
  }

  /// A photo copied is not pasted into a writing it isn't one of.
  @Test func aPhotoIsNotPastedIntoAnotherWriting() throws {
    let from = try editor(in: HostedPage(Edited(written).page))
    from.ownPasteboard = UIPasteboard.withUniqueName()
    defer { UIPasteboard.remove(withName: from.pasteboard.name) }
    from.becomeFirstResponder()
    from.selectedRange = NSRange(location: 2, length: 3)
    from.copy(nil)

    let other = Edited(Writing(title: "夜", body: "本文"))
    let page = HostedPage(other.page)
    let into = try editor(in: page)
    into.ownPasteboard = from.pasteboard
    into.becomeFirstResponder()
    into.selectedRange = NSRange(location: 2, length: 0)
    into.paste(nil)
    #expect(other.writing.body == "\(mark)声本文")
    #expect(other.writing.recordings == [BodyRecording(id: voice, location: 0)])
    #expect(other.writing.placedPhotos == [])
    #expect(other.writing.photos == [])
  }

  /// A photo copied with text is pasted over a selection that holds it: it stands again.
  @Test func aPhotoIsPastedOverItself() throws {
    let edited = Edited(written)
    let page = HostedPage(edited.page)
    let editor = try editor(in: page)
    editor.ownPasteboard = UIPasteboard.withUniqueName()
    defer { UIPasteboard.remove(withName: editor.pasteboard.name) }
    editor.becomeFirstResponder()
    editor.selectedRange = NSRange(location: 3, length: 2)
    editor.copy(nil)
    page.settle()
    editor.selectedRange = NSRange(location: 3, length: 2)
    editor.paste(nil)
    #expect(edited.writing.body == written.body)
    #expect(edited.writing.placedPhotos == [BodyPhoto(id: photo, location: 2)])
  }

  /// Two photos left out of one paste leave the text between and after them whole.
  @Test func twoPhotosLeftOutLeaveTheirText() throws {
    let edited = Edited(
      Writing(
        title: "朝", body: "\(mark)あ\(mark)い", photos: [photo, loose],
        placedPhotos: [BodyPhoto(id: photo, location: 0), BodyPhoto(id: loose, location: 2)]))
    let page = HostedPage(edited.page)
    let editor = try editor(in: page)
    editor.ownPasteboard = UIPasteboard.withUniqueName()
    defer { UIPasteboard.remove(withName: editor.pasteboard.name) }
    editor.becomeFirstResponder()
    editor.selectedRange = NSRange(location: 2, length: 4)
    editor.copy(nil)
    page.settle()
    editor.selectedRange = NSRange(location: 6, length: 0)
    editor.paste(nil)
    #expect(edited.writing.body == "\(mark)あ\(mark)いあい")
    #expect(
      edited.writing.placedPhotos == [
        BodyPhoto(id: photo, location: 0), BodyPhoto(id: loose, location: 2),
      ])
  }

  /// A photo put in at a place stands there, with the caret after it.
  @Test func aPhotoIsPutInAtAPlace() throws {
    let edited = Edited(written)
    let editor = try editor(in: HostedPage(edited.page))
    edited.handle.insertPhoto(loose, at: 3)
    #expect(edited.writing.body == "\(mark)\(mark)声\(mark)")
    #expect(
      edited.writing.placedPhotos == [
        BodyPhoto(id: loose, location: 1), BodyPhoto(id: photo, location: 3),
      ])
    #expect(edited.writing.recordings == [BodyRecording(id: voice, location: 0)])
    #expect(editor.selectedRange == NSRange(location: 4, length: 0))
  }

  /// A place in the title is the body's start, and one past the end is the end.
  @Test(arguments: [(0, 0), (99, 3)])
  func aPlaceOutsideTheBodyIsBroughtIn(place: Int, lands: Int) throws {
    let edited = Edited(written)
    _ = try editor(in: HostedPage(edited.page))
    edited.handle.insertPhoto(loose, at: place)
    #expect(edited.writing.title == "朝")
    #expect(edited.writing.placedPhotos.first { $0.id == loose }?.location == lands)
  }

  /// A writing that is its title alone gets a body for the photo.
  @Test func aPhotoPutInUnderATitleAloneIsTheBody() throws {
    let edited = Edited(Writing(title: "朝", body: "", photos: [loose]))
    _ = try editor(in: HostedPage(edited.page))
    edited.handle.insertPhoto(loose, at: nil)
    #expect(edited.writing.title == "朝")
    #expect(edited.writing.body == mark)
    #expect(edited.writing.placedPhotos == [BodyPhoto(id: loose, location: 0)])
  }

  private func editor(in page: HostedPage) throws -> PlaceholderTextView {
    try #require(page.textViews.first as? PlaceholderTextView)
  }
}

/// A writing on its page, changed as the page edits it.
@MainActor
private final class Edited {
  var writing: Writing
  let handle = EditorHandle()

  init(_ writing: Writing) {
    self.writing = writing
  }

  var page: some View {
    WritingPage(
      writing: writing, edit: { $0(&self.writing) }, photos: [], width: 402,
      editor: handle, leading: .standIn, titleCutOff: { _ in })
  }
}
