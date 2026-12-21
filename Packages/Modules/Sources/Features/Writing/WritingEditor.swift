import SwiftUI
internal import Typesetting
import UIKit

/// A writing's title and body as one editable text on the type area, scrolling as the page, with
/// `top` above the text and `bottom` below it, across the page's width; while not `scrolls`, it
/// stays where it is. `bottomMargin` is left below `bottom` at the page's end, and the caret is
/// kept above it. `titleCutOff` hears how much of the title has scrolled above the page's top, from
/// 0 to 1, and `topCutOff` how much of `top` has. The first line is the title, set as `textStyle(.heading)` sets it, with 「タイトル」 in
/// the palette's placeholder colour while it is empty; the lines after it are the body, set as `Text(body:)`
/// sets it, `scale.space(.m)` below the title, as the page set them apart. With a `dayTitle`, it
/// is shown in place of 「タイトル」, and Return at the start of an empty title types it as the
/// title before the line break. Whatever the edit — a
/// line deleted, a line break typed or taken out — the first line is the title. `changed` hears the
/// title, body, links and recordings after each edit, except while text is being composed (marked) by an input
/// method: it hears them once composing ends, or when the editor goes away mid-composition.
///
/// The body's links are drawn as `Text(body:links:)` draws them; the title takes none. The mentions
/// `found` in the body are drawn as `Text(body:mentions:)` draws them, those on a link left out. A
/// tap on a link or a mention while the editor has no caret hands its address to the environment's
/// `openURL`; with a caret, a tap moves it as on any text. VoiceOver offers each as an action.
/// Pasting a web address over selected body text links it; with nothing selected in the body, a
/// sheet asks for a title, and the title goes in at the caret, linked. In the title a web address
/// goes in as text. A recording in the body is a line through its levels, put in on a line of its own, and a photo
/// in the body a small print, put in where the caret is; each is copied, cut and pasted with the
/// text around it.
struct WritingEditor<Top: View, Bottom: View>: View {
  let writing: WritingText
  var found: FoundMentions?
  var scrolls = true
  var bottomMargin: CGFloat = 0
  var titleCutOff: (CGFloat) -> Void = { _ in }
  var topCutOff: (CGFloat) -> Void = { _ in }
  var handle: EditorHandle?
  /// The IDs among the body's recordings that are photos.
  var photoIDs: Set<UUID> = []
  var dayTitle: String?
  let changed: (WritingText) -> Void
  @ViewBuilder let top: Top
  @ViewBuilder let bottom: Bottom
  @State private var asking: TitleRequest?
  @EnvironmentTypeScale private var scale
  @Environment(\.fontFamilies) private var families
  @Environment(\.openURL) private var openURL
  @Environment(\.displayScale) private var displayScale
  /// Handed on to `top` and `bottom`, which a hosting controller of their own holds.
  @Environment(\.self) private var environment

  var body: some View {
    let lines = EditorLines(scale: scale, families: families, pixel: 1 / displayScale)
    WritingTextView(
      writing: writing, found: found, askTitle: { asking = $0 }, changed: changed,
      open: { openURL($0) }, lines: lines, scrolls: scrolls, bottomMargin: bottomMargin,
      titleCutOff: titleCutOff, topCutOff: topCutOff, handle: handle, dayTitle: dayTitle,
      environment: environment, photoIDs: photoIDs,
      top: AnyView(top.environment(\.self, environment)),
      bottom: AnyView(bottom.environment(\.self, environment))
    )
    .sheet(item: $asking) { request in
      LinkTitleSheet(url: request.url) { title in
        asking = nil
        request.answer(title)
      }
    }
  }
}

/// Where the editor's lines go: a fixed line box puts the baseline `-descender` above its bottom,
/// and `offset(_:)` moves it to where `textStyle(role)` puts it. Not `baselineOffset`, which
/// TextKit 2 takes off the line box. `placement` sets the lines on the text view's pixels.
struct EditorLines: Equatable {
  let scale: TypeScale
  let families: [FontFamily]
  /// A pixel's size, in points.
  let pixel: CGFloat

  func offset(_ role: TextRole) -> CGFloat {
    let baseline = scale.size(role) + scale.emBoxShift(role, in: families)
    return baseline - scale.lineHeight(role) - scale.font(role, in: families).descender
  }

  var placement: TitleAndBodyLines {
    TitleAndBodyLines(
      titleOffset: offset(.heading), bodyOffset: offset(.body), gap: scale.space(.m),
      pixel: pixel)
  }

  /// The title paragraph's attributes, with `spacing` below it.
  func title(spacing: CGFloat) -> [NSAttributedString.Key: Any] {
    var attributes = scale.attributes(.heading, in: families)
    attributes[.lineRole] = LineRole.title.rawValue
    if let paragraph = attributes[.paragraphStyle] as? NSParagraphStyle,
      let spaced = paragraph.mutableCopy() as? NSMutableParagraphStyle
    {
      spaced.paragraphSpacing = spacing
      attributes[.paragraphStyle] = spaced
    }
    return attributes
  }

  var body: [NSAttributedString.Key: Any] {
    var attributes = scale.attributes(.body, in: families)
    attributes[.lineRole] = LineRole.body.rawValue
    return attributes
  }
}

/// Which of the editor's lines a character is set as, kept on it as `.lineRole`.
enum LineRole: String {
  case title
  case body
}

/// A character in the text, by its UTF-16 offset, and how far below the page's offset its line's
/// top is.
struct ReadingPosition {
  let location: Int
  let lineTop: CGFloat
}

/// Reaches a page's editor from around it.
final class EditorHandle {
  fileprivate weak var view: PlaceholderTextView?
  fileprivate weak var coordinator: WritingTextView.Coordinator?

  /// Where the line that setting the text again keeps in place starts, from the page's top
  /// leading corner, as `PlaceholderTextView.keptLineStart(keepingTop:)` says. Nil before the
  /// page is on screen.
  func keptLineStart(keepingTop unscaled: CGFloat) -> CGPoint? {
    view?.keptLineStart(keepingTop: unscaled)
  }

  /// Where the caret is in the text, or the selection's end, in UTF-16 offsets; nil while there is
  /// neither.
  var caret: Int? {
    guard let view, view.isFirstResponder else { return nil }
    return NSMaxRange(view.selectedRange)
  }

  /// Puts the caret at the start of the title, bringing the keyboard up; answers false while there
  /// is no editor on screen yet.
  @discardableResult
  func typeTitle() -> Bool {
    guard let view, view.window != nil, view.becomeFirstResponder() else { return false }
    view.selectedRange = NSRange(location: 0, length: 0)
    return true
  }

  /// Puts the recording with `id` in at `place`, as `Coordinator.insert(_:at:in:)` does.
  func insert(_ id: UUID, at place: Int?) {
    guard let view, let coordinator else { return }
    coordinator.insert(id, at: place, in: view)
  }

  /// Puts the photo with `id` in at `place`, as `Coordinator.insertPhoto(_:at:in:)` does.
  func insertPhoto(_ id: UUID, at place: Int?) {
    guard let view, let coordinator else { return }
    coordinator.insertPhoto(id, at: place, in: view)
  }
}

/// A pasted web address waiting for the title it goes in under; `answer` hears the title, or nil
/// when none is given.
struct TitleRequest: Identifiable {
  let id = UUID()
  let url: URL
  let answer: (String?) -> Void
}

struct WritingTextView: UIViewControllerRepresentable {
  let writing: WritingText
  let found: FoundMentions?
  let askTitle: (TitleRequest) -> Void
  let changed: (WritingText) -> Void
  let open: (URL) -> Void
  let lines: EditorLines
  let scrolls: Bool
  let bottomMargin: CGFloat
  let titleCutOff: (CGFloat) -> Void
  let topCutOff: (CGFloat) -> Void
  let handle: EditorHandle?
  let dayTitle: String?
  let environment: EnvironmentValues
  let photoIDs: Set<UUID>
  let top: AnyView
  let bottom: AnyView

  func makeUIViewController(context: Context) -> WritingPageController {
    let page = WritingPageController()
    let view = page.textView
    view.textContainer.lineFragmentPadding = 0
    // The text's own colour, as `TypeScale.attributes` sets it.
    view.tintColor = .palette(\.label)
    view.backgroundColor = .clear
    view.keyboardDismissMode = .interactive
    // A page of any length keeps clear of the screen's edges and bounces, as a short one too.
    view.contentInsetAdjustmentBehavior = .always
    view.alwaysBounceVertical = true
    view.delegate = context.coordinator
    view.pasteDelegate = context.coordinator
    let tap = UITapGestureRecognizer(
      target: context.coordinator, action: #selector(Coordinator.tapped(_:)))
    tap.delegate = context.coordinator
    view.addGestureRecognizer(tap)
    return page
  }

  func updateUIViewController(_ page: WritingPageController, context: Context) {
    let view = page.textView
    context.coordinator.changed = changed
    context.coordinator.askTitle = askTitle
    view.open = open
    view.photoIDs.formUnion(photoIDs)
    view.player = { [environment, weak view] id in
      if view?.photoIDs.contains(id) == true {
        return AnyView(
          InlineBodyPhoto(id: id, photos: environment.writingPhotos)
            .palette(environment.palette))
      }
      return AnyView(
        InlineRecordingPill(id: id, recordings: environment.recordings)
          .environment(\.bodySetting, environment.bodySetting)
          .palette(environment.palette))
    }
    handle?.view = view
    handle?.coordinator = context.coordinator
    page.show(top: top, bottom: bottom)
    page.titleCutOff = titleCutOff
    page.topCutOff = topCutOff
    page.bottomMargin = bottomMargin
    view.scrolls = scrolls
    // Never while composing: replacing the text ends the input method's composition.
    guard view.markedTextRange == nil else { return }
    restyle(view, context: context)
    if let found, found.body.isSameText(as: view.writing.body), context.coordinator.found != found {
      context.coordinator.found = found
      view.mark(found)
    }
  }

  /// Sets the text, its links and its recordings again, when they, the type, or the day offered
  /// have changed. Set in
  /// new lines, the line the reader was at stays where it was on the screen.
  private func restyle(_ view: PlaceholderTextView, context: Context) {
    guard view.lines != lines || view.writing != writing || view.dayTitle != dayTitle else {
      return
    }
    view.dayTitle = dayTitle
    view.restyling = true
    defer { view.restyling = false }
    context.coordinator.found = nil
    if view.lines != lines { view.keepTheReadingPosition() }
    view.lines = lines
    // For one line, until the page measures the title on the type area.
    view.titleSpacing = lines.placement.spacing(belowTitleOf: lines.scale.lineHeight(.heading))
    view.titleHeight = lines.scale.lineHeight(.heading)
    let selection = view.selectedRange
    let text = writing.text
    let styled = NSMutableAttributedString(string: text)
    let bodyStart = min(writing.bodyStart, styled.length)
    styled.setAttributes(view.titleAttributes, range: NSRange(location: 0, length: bodyStart))
    styled.setAttributes(
      lines.body, range: NSRange(location: bodyStart, length: styled.length - bodyStart))
    for link in writing.textLinks {
      styled.addAttributes(.bodyLink(link.url), range: NSRange(link.range))
    }
    for recording in writing.textRecordings {
      styled.addAttribute(
        .attachment, value: view.attachment(for: recording.id),
        range: NSRange(location: recording.location, length: 1))
    }
    view.attributedText = styled
    var placeholderAttributes = lines.title(spacing: 0)
    placeholderAttributes[.foregroundColor] = UIColor.palette(\.placeholder)
    view.placeholder.attributedText = NSAttributedString(
      string: dayTitle ?? "タイトル", attributes: placeholderAttributes)
    view.showPlaceholderIfUntitled()
    let length = styled.length
    view.selectedRange = NSRange(
      location: min(selection.location, length),
      length: min(selection.length, length - min(selection.location, length)))
    Coordinator.typeInTheLinesRole(in: view)
    view.setNeedsLayout()
  }

  /// Text still being composed when the editor goes away is kept, as if composing had ended.
  static func dismantleUIViewController(_ page: WritingPageController, coordinator: Coordinator) {
    let view = page.textView
    guard view.markedTextRange != nil else { return }
    let writing = view.writing
    // After the update that removes the editor, which can't change state itself.
    Task { @MainActor in coordinator.changed(writing) }
  }

  func makeCoordinator() -> Coordinator {
    Coordinator(changed: changed, askTitle: askTitle)
  }

  /// The text view's delegate, its paste delegate (the system hands a paste to it, not the
  /// pasteboard to the app), and the delegate of its tap on links.
  final class Coordinator: NSObject, UITextViewDelegate, UITextPasteDelegate,
    UIGestureRecognizerDelegate
  {
    var changed: (WritingText) -> Void
    /// Asks for the title of a web address pasted into the body with nothing selected.
    var askTitle: (TitleRequest) -> Void
    /// The mentions last marked in the text, until the text is set again.
    var found: FoundMentions?

    init(changed: @escaping (WritingText) -> Void, askTitle: @escaping (TitleRequest) -> Void) {
      self.changed = changed
      self.askTitle = askTitle
    }

    @objc func tapped(_ tap: UITapGestureRecognizer) {
      guard let view = tap.view as? PlaceholderTextView,
        let url = link(openedAt: tap.location(in: view), in: view)
      else { return }
      view.open(url)
    }

    /// Taken only where a tap opens a link.
    func gestureRecognizerShouldBegin(_ tap: UIGestureRecognizer) -> Bool {
      guard let view = tap.view as? UITextView else { return false }
      return link(openedAt: tap.location(in: view), in: view) != nil
    }

    /// The link or mention a tap at `point` opens: the one drawn there, while `view` has no caret.
    func link(openedAt point: CGPoint, in view: UITextView) -> URL? {
      view.isFirstResponder ? nil : view.link(at: point)
    }

    /// The text view's own taps, which put the caret in, wait for this one to fail.
    func gestureRecognizer(
      _ tap: UIGestureRecognizer, shouldBeRequiredToFailBy other: UIGestureRecognizer
    ) -> Bool {
      other.view === tap.view && other is UITapGestureRecognizer
    }

    /// A web address pasted or dropped into the body, and nothing else, goes to
    /// `paste(_:into:askingTitle:)` at `textRange`; other text, and anything put in the title, goes
    /// in as text, with the links and recordings it came with that land in the body, and nothing
    /// else that stands for an object. A paste that would take a recording into the title is
    /// dropped. Returns the range the text now covers, or the range given when nothing went in.
    func textPasteConfigurationSupporting(
      _ supporting: any UITextPasteConfigurationSupporting,
      performPasteOf attributedString: NSAttributedString, to textRange: UITextRange
    ) -> UITextRange {
      guard let view = supporting as? PlaceholderTextView else { return textRange }
      let start = view.offset(from: view.beginningOfDocument, to: textRange.start)
      let attributedString = attributedString.withLineBreaks.withoutObjects(
        keepingRecordings: start >= view.bodyStart ? .all : .afterTheFirstLine)
      let replaced = NSRange(
        location: start, length: view.offset(from: textRange.start, to: textRange.end))
      guard !view.joinsARecordingToTheTitle(replaced, by: attributedString.string) else {
        return textRange
      }
      if start >= view.bodyStart, let url = URL(pastedLink: attributedString.string) {
        let length = view.offset(from: textRange.start, to: textRange.end)
        view.selectedRange = NSRange(location: start, length: length)
        paste(url, into: view, askingTitle: askTitle)
        return textRange
      }
      view.replace(textRange, withText: attributedString.string)
      if attributedString.holdsARecording {
        // The text system gives what it puts in the link around it.
        let now = NSRange(location: start, length: attributedString.length)
        view.textStorage.removeAttribute(.bodyLink, range: now)
        view.textStorage.removeAttribute(.underlineStyle, range: now)
      }
      attributedString.enumerateAttribute(
        .bodyLink, in: NSRange(location: 0, length: attributedString.length)
      ) { value, range, _ in
        guard let url = value as? URL else { return }
        view.textStorage.addAttributes(
          .bodyLink(url), range: NSRange(location: start + range.location, length: range.length))
      }
      attributedString.enumerateAttribute(
        .attachment, in: NSRange(location: 0, length: attributedString.length)
      ) { value, range, _ in
        guard let attachment = value as? RecordingAttachment else { return }
        view.textStorage.addAttribute(
          .attachment, value: view.attachment(for: attachment.id),
          range: NSRange(location: start + range.location, length: 1))
      }
      Self.keepTheLinesRoles(in: view)
      changed(view.writing)
      let begin = view.beginningOfDocument
      guard let from = view.position(from: begin, offset: start),
        let to = view.position(from: begin, offset: start + attributedString.length)
      else {
        preconditionFailure("The text just put in is not in the text view.")
      }
      return view.textRange(from: from, to: to) ?? textRange
    }

    /// Links the selection to `url`; with nothing selected, asks for a title and puts it in at the
    /// caret, linked, or the address itself when the title is left empty. Nothing goes in when the
    /// sheet is cancelled.
    func paste(
      _ url: URL, into view: PlaceholderTextView, askingTitle askTitle: (TitleRequest) -> Void
    ) {
      let selection = view.selectedRange
      guard selection.length == 0 else {
        let linked = NSMutableAttributedString(
          attributedString: view.textStorage.attributedSubstring(from: selection))
        linked.removeAttribute(.mention, range: NSRange(location: 0, length: linked.length))
        linked.addAttributes(.bodyLink(url), range: NSRange(location: 0, length: linked.length))
        restyle(selection, in: view, as: linked)
        return
      }
      askTitle(
        TitleRequest(url: url) { [weak self, weak view] title in
          guard let self, let view, let title else { return }
          let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
          let inserted = trimmed.isEmpty ? url.absoluteString : trimmed
          let length = (view.text as NSString).length
          view.becomeFirstResponder()
          view.selectedRange = NSRange(location: min(selection.location, length), length: 0)
          let start = view.selectedRange.location
          // Through the text input system, so undo takes the title back out.
          view.insertText(inserted)
          view.textStorage.addAttributes(
            .bodyLink(url), range: NSRange(location: start, length: (inserted as NSString).length))
          Self.typeInTheLinesRole(in: view)
          changed(view.writing)
        })
    }

    /// Puts the recording with `id` in at `place` in the text, or at its end without one, on a line
    /// of its own in the body, with the caret on the line after it. Undo takes it back out.
    func insert(_ id: UUID, at place: Int?, in view: PlaceholderTextView) {
      let string = view.text as NSString
      let bodyStart = view.bodyStart
      let start = min(max(place ?? string.length, bodyStart), string.length)
      let startsLine = start >= bodyStart && string.character(at: start - 1) == Self.lineBreak
      let endsLine = start < string.length && string.character(at: start) == Self.lineBreak
      let inserted = NSMutableAttributedString(
        string: (startsLine ? "" : "\n") + BodyRecording.character + (endsLine ? "" : "\n"))
      let at = startsLine ? 0 : 1
      inserted.addAttribute(
        .attachment, value: view.attachment(for: id), range: NSRange(location: at, length: 1))
      guard let position = view.position(from: view.beginningOfDocument, offset: start),
        let range = view.textRange(from: position, to: position)
      else {
        preconditionFailure("The place a recording goes in is not in the text view.")
      }
      _ = textPasteConfigurationSupporting(view, performPasteOf: inserted, to: range)
      view.selectedRange = NSRange(location: start + at + 2, length: 0)
    }

    /// Puts the photo with `id` in at `place` in the body, or at its end without one, in
    /// the line it lands in, with the caret after it.
    func insertPhoto(_ id: UUID, at place: Int?, in view: PlaceholderTextView) {
      view.photoIDs.insert(id)
      let string = view.text as NSString
      let start = min(max(place ?? string.length, view.bodyStart), string.length)
      // The title holds none: a text that is its title alone gets a body for the photo.
      let titleOnly =
        string.range(of: "\n", range: NSRange(location: 0, length: start)).location == NSNotFound
      let inserted = NSMutableAttributedString(
        string: (titleOnly ? "\n" : "") + BodyRecording.character)
      let at = titleOnly ? 1 : 0
      inserted.addAttribute(
        .attachment, value: view.attachment(for: id), range: NSRange(location: at, length: 1))
      guard let position = view.position(from: view.beginningOfDocument, offset: start),
        let range = view.textRange(from: position, to: position)
      else {
        preconditionFailure("The place a photo goes in is not in the text view.")
      }
      _ = textPasteConfigurationSupporting(view, performPasteOf: inserted, to: range)
      view.selectedRange = NSRange(location: start + at + 1, length: 0)
    }

    private static let lineBreak = ("\n" as NSString).character(at: 0)

    /// Gives `range` of `view`'s text the attributes `styled` has, as one change undo takes back.
    private func restyle(
      _ range: NSRange, in view: PlaceholderTextView, as styled: NSAttributedString
    ) {
      let before = view.textStorage.attributedSubstring(from: range)
      view.textStorage.replaceCharacters(in: range, with: styled)
      view.undoManager?.registerUndo(withTarget: view) { [weak self] view in
        self?.restyle(range, in: view, as: before)
      }
      // A mention a link now overlaps is left out whole, as the page leaves it out.
      if let found, found.body.isSameText(as: view.writing.body) {
        view.mark(found)
      }
      Self.typeInTheLinesRole(in: view)
      changed(view.writing)
    }

    /// An edit that would take a recording into the title is dropped: the title holds none. Text
    /// with another kind of line break goes in with `"\n"` in its place, through the text
    /// input system, so undo takes it back as typed. So does the `dayTitle`, before a line break
    /// typed at the start of an empty title.
    func textView(
      _ view: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String
    ) -> Bool {
      let lineBreaks = text.withLineBreaks
      guard let view = view as? PlaceholderTextView else { return true }
      guard !view.joinsARecordingToTheTitle(range, by: lineBreaks) else { return false }
      let typed = view.dayTitle(before: lineBreaks, at: range) + lineBreaks
      guard typed != text else { return true }
      let begin = view.beginningOfDocument
      guard let from = view.position(from: begin, offset: range.location),
        let to = view.position(from: from, offset: range.length),
        let replaced = view.textRange(from: from, to: to)
      else { return false }
      view.replace(replaced, withText: typed)
      return false
    }

    func textViewDidChange(_ view: UITextView) {
      guard let view = view as? PlaceholderTextView else { return }
      view.showPlaceholderIfUntitled()
      guard view.markedTextRange == nil else { return }
      Self.keepTheLinesRoles(in: view)
      changed(view.writing)
    }

    func textViewDidChangeSelection(_ view: UITextView) {
      guard let view = view as? PlaceholderTextView else { return }
      view.showTheCaret()
      Self.typeInTheLinesRole(in: view)
    }

    /// Sets the first line as the title and the rest as the body, where an edit has carried one's
    /// type onto the other: a line break typed in the title, or the one after it taken out. The
    /// title loses any link that has come into it. Told by `.lineRole`: the text storage gives a
    /// paragraph joined to another the other's paragraph style, but keeps the fonts.
    static func keepTheLinesRoles(in view: PlaceholderTextView) {
      guard let lines = view.lines else { return }
      let storage = view.textStorage
      let bodyStart = min(view.bodyStart, storage.length)
      let title = NSRange(location: 0, length: bodyStart)
      let body = NSRange(location: bodyStart, length: storage.length - bodyStart)
      storage.beginEditing()
      for (range, attributes) in [(title, view.titleAttributes), (body, lines.body)] {
        storage.enumerateAttribute(.lineRole, in: range) { value, run, _ in
          guard value as? String != attributes[.lineRole] as? String else { return }
          storage.addAttributes(attributes, range: run)
        }
      }
      storage.enumerateAttribute(.bodyLink, in: title) { value, run, _ in
        guard value != nil else { return }
        storage.removeAttribute(.bodyLink, range: run)
        storage.removeAttribute(.underlineStyle, range: run)
      }
      storage.endEditing()
      typeInTheLinesRole(in: view)
    }

    /// Text typed goes in in the type of the line it is typed on. In the body, it goes on a link
    /// only when the characters on both sides of the caret, or of the selection, are on that link:
    /// text typed at a link's start or end is not linked.
    static func typeInTheLinesRole(in view: PlaceholderTextView) {
      guard let lines = view.lines else { return }
      let selection = view.selectedRange
      guard selection.location >= view.bodyStart else {
        view.typingAttributes = view.titleAttributes
        return
      }
      var attributes = lines.body
      let storage = view.textStorage
      func link(at location: Int) -> URL? {
        guard location >= 0, location < storage.length else { return nil }
        return storage.attribute(.bodyLink, at: location, effectiveRange: nil) as? URL
      }
      if let before = link(at: selection.location - 1),
        before == link(at: selection.location + selection.length)
      {
        // The text view doesn't carry an attribute of the app's own over to typed text.
        attributes.merge(.bodyLink(before)) { $1 }
      }
      view.typingAttributes = attributes
    }
  }
}

extension NSAttributedString.Key {
  /// Where the editor keeps a body link's address: not `.link`, which a text view opens on a tap
  /// even while it is being edited.
  static let bodyLink = NSAttributedString.Key("MaiBodyLink")
  /// Where the editor keeps the link of a mention of another writing's title.
  static let mention = NSAttributedString.Key("MaiMention")
  /// Where the editor keeps which line a character is set as, a `LineRole`'s raw value.
  static let lineRole = NSAttributedString.Key("MaiLineRole")
}

extension NSAttributedString {
  /// With each line break as `"\n"`, as `String.withLineBreaks` has it, keeping the attributes.
  var withLineBreaks: NSAttributedString {
    let copy = NSMutableAttributedString(attributedString: self)
    let others = string.indices.filter { string[$0].isNewline && string[$0] != "\n" }
    // From the end, so each range still points at its character.
    for index in others.reversed() {
      let character = index..<string.index(after: index)
      copy.replaceCharacters(in: NSRange(character, in: string), with: "\n")
    }
    return copy
  }
}

extension PlaceholderTextView {
  /// What stands in the text for the recording with `id`.
  func attachment(for id: UUID) -> RecordingAttachment {
    guard let lines else {
      preconditionFailure("A recording is put in text whose lines aren't set.")
    }
    // A pill or a photo's print in the line, centered on the text's em box.
    let isPhoto = photoIDs.contains(id)
    // No taller than reaches the font's descent below the baseline, which would grow its line.
    let middle = lines.scale.size(.body) * 0.38
    let descent = -lines.scale.font(.body, in: lines.families).descender
    let centered = min(lines.scale.lineHeight(.body) * 0.8, (middle + descent) * 2)
    // A photo stands on the descent and rises above the characters instead, to be larger.
    let height = isPhoto ? lines.scale.lineHeight(.body) * 0.74 : centered
    return RecordingAttachment(
      id: id, height: height, descender: isPhoto ? -descent : middle - height / 2,
      width: isPhoto
        ? InlineBodyPhoto.width(height: height) : InlineRecordingPill.width(height: height)
    ) { [weak self] in
      AnyView(self?.player(id).frame(maxWidth: .infinity, maxHeight: .infinity))
    }
  }

  /// Whether `text` put in place of `range` would leave a recording in the first line.
  func joinsARecordingToTheTitle(_ range: NSRange, by text: String) -> Bool {
    let string = self.text as NSString
    guard range.location < bodyStart, NSMaxRange(range) >= bodyStart, !text.contains("\n") else {
      return false
    }
    let rest = NSRange(location: NSMaxRange(range), length: string.length - NSMaxRange(range))
    let lineBreak = string.range(of: "\n", range: rest)
    let end = lineBreak.location == NSNotFound ? string.length : lineBreak.location
    var found = false
    textStorage.enumerateAttribute(
      .attachment, in: NSRange(location: rest.location, length: end - rest.location)
    ) { value, _, stop in
      guard value is RecordingAttachment else { return }
      found = true
      stop.pointee = true
    }
    return found
  }
}

extension [NSAttributedString.Key: Any] {
  /// The attributes of text linked to `url` in the editor: the address, and a solid line in the
  /// text's colour, as `Text(body:links:)` draws it.
  static func bodyLink(_ url: URL) -> Self {
    [.bodyLink: url, .underlineStyle: NSUnderlineStyle.single.rawValue]
  }
}

extension PlaceholderTextView {
  /// Marks the mentions `found` in the body, as `Text(body:mentions:)` draws them, in place of those
  /// marked before, leaving out any on a link. The body must be the one they were found in.
  func mark(_ found: FoundMentions) {
    restyling = true
    defer { restyling = false }
    let storage = textStorage
    let whole = NSRange(location: 0, length: storage.length)
    let linked = textLinks.map { NSRange($0.range) }
    var wanted: [NSRange: URL] = [:]
    for mention in found.mentions {
      // Converted in the body they were found in: an index into another string, even one equal
      // to it, may stand for another place.
      let inBody = NSRange(mention.range, in: found.body)
      let range = NSRange(location: bodyStart + inBody.location, length: inBody.length)
      guard NSMaxRange(range) <= storage.length,
        !linked.contains(where: { NSIntersectionRange($0, range).length > 0 })
      else { continue }
      wanted[range] = mention.writing.link
    }
    // Only what differs from what is marked: a change to the text's attributes lays its lines out
    // again, and TextKit places the rest of a long text anew by an estimate.
    var marked: [NSRange: URL] = [:]
    storage.enumerateAttribute(.mention, in: whole) { value, range, _ in
      if let url = value as? URL { marked[range] = url }
    }
    storage.beginEditing()
    for (range, url) in marked where wanted[range] != url {
      storage.removeAttribute(.mention, range: range)
      storage.enumerateAttribute(.bodyLink, in: range) { link, part, _ in
        if link == nil { storage.removeAttribute(.underlineStyle, range: part) }
      }
    }
    for (range, url) in wanted where marked[range] != url {
      storage.addAttributes([.mention: url], range: range)
    }
    storage.endEditing()
  }
}

extension UITextView {
  /// Each link's and mention's text and address, in order.
  var linkedText: [(text: String, url: URL)] {
    var found: [(location: Int, text: String, url: URL)] = []
    let storage = textStorage
    for key in [NSAttributedString.Key.bodyLink, .mention] {
      storage.enumerateAttribute(key, in: NSRange(location: 0, length: storage.length)) {
        value, range, _ in
        guard let url = value as? URL else { return }
        found.append((range.location, storage.attributedSubstring(from: range).string, url))
      }
    }
    return found.sorted { $0.location < $1.location }.map { ($0.text, $0.url) }
  }

  /// The address of the link or mention drawn under `point`, if any.
  func link(at point: CGPoint) -> URL? {
    guard let position = closestPosition(to: point) else { return nil }
    let offset = self.offset(from: beginningOfDocument, to: position)
    let storage = textStorage
    let string = storage.string as NSString
    // The closest position is between two characters; the one under the point is either. Each is
    // measured whole: half of a character stored as two UTF-16 units has no place of its own.
    for index in [offset - 1, offset] where index >= 0 && index < storage.length {
      let character = string.rangeOfComposedCharacterSequence(at: index)
      guard let start = self.position(from: beginningOfDocument, offset: character.location),
        let end = self.position(from: start, offset: character.length),
        let range = textRange(from: start, to: end),
        firstRect(for: range).contains(point)
      else { continue }
      return storage.attribute(.bodyLink, at: index, effectiveRange: nil) as? URL
        ?? storage.attribute(.mention, at: index, effectiveRange: nil) as? URL
    }
    return nil
  }

  /// The text's links, in order, in the text's UTF-16 offsets.
  var textLinks: [BodyLink] {
    var links: [BodyLink] = []
    textStorage.enumerateAttribute(
      .bodyLink, in: NSRange(location: 0, length: textStorage.length)
    ) { value, range, _ in
      guard let url = value as? URL else { return }
      links.append(BodyLink(range: range.location..<range.location + range.length, url: url))
    }
    return links.fitted(to: text)
  }
}

/// The writing's page: the text view, scrolling, with `top` above its text and `bottom` below it,
/// each across its width, and the text on the type area between them, set where the page's own
/// `Text`s would set it.
final class WritingPageController: UIViewController {
  let textView = PlaceholderTextView(frame: .zero)
  var titleCutOff: (CGFloat) -> Void = { _ in }
  var topCutOff: (CGFloat) -> Void = { _ in }
  /// Left below `bottom` at the page's end.
  var bottomMargin: CGFloat = 0 {
    didSet {
      if bottomMargin != oldValue { textView.setNeedsLayout() }
    }
  }
  private let top = UIHostingController(rootView: AnyView(EmptyView()))
  private let bottom = UIHostingController(rootView: AnyView(EmptyView()))
  /// The heights `top` and `bottom` take across `width`, once measured.
  private var measured: (width: CGFloat, top: CGFloat, bottom: CGFloat)?
  private var cutOff: CGFloat?
  private var topCut: CGFloat?
  /// The height the text view showed clear of its insets at its last layout.
  private var height: CGFloat = 0
  /// Where the keyboard is going, in the screen's coordinates.
  private var keyboardEnd: CGRect?
  /// How far up the keyboard covers the page from the bottom of its safe area. The page runs on
  /// under the keyboard, so the text is kept clear of it by this much more room below.
  private var keyboardInset: CGFloat {
    guard let keyboardEnd, let window = textView.window else { return 0 }
    // From the frame, not the bounds: the bounds move with the scroll.
    let page = (textView.superview ?? window).convert(textView.frame, to: window)
    let keyboard = window.convert(keyboardEnd, from: window.screen.coordinateSpace)
    return max(0, page.maxY - textView.safeAreaInsets.bottom - keyboard.minY)
  }
  /// Set while the page lays out for the keyboard moving, so the caret is scrolled to smoothly.
  private var keyboardMoving = false

  override func loadView() {
    view = textView
    NotificationCenter.default.addObserver(
      self, selector: #selector(keyboardWillChangeFrame(_:)),
      name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
    for host in [top, bottom] {
      // Placed in the page's content, which the page's own insets keep clear of the screen's edges.
      host.safeAreaRegions = []
      host.view.backgroundColor = .clear
      addChild(host)
      textView.addSubview(host.view)
      host.didMove(toParent: self)
    }
    textView.hosted = [top.view, bottom.view]
    textView.laidOut = { [weak self] in self?.place() }
  }

  func show(top: AnyView, bottom: AnyView) {
    self.top.rootView = top
    self.bottom.rootView = bottom
    measure(across: textView.bounds.width)
    textView.setNeedsLayout()
  }

  /// Measures `top` and `bottom` across `width`. Not while the text view lays out: measuring a
  /// hosting controller lays out the views in it, which asks the text view to lay out again.
  private func measure(across width: CGFloat) {
    guard width > 0 else { return }
    let fit = CGSize(width: width, height: .greatestFiniteMagnitude)
    measured = (width, top.sizeThatFits(in: fit).height, bottom.sizeThatFits(in: fit).height)
  }

  /// Leaves room below the text for where the keyboard is going, scrolling the caret clear of it.
  @objc private func keyboardWillChangeFrame(_ note: Notification) {
    guard let end = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect,
      end != keyboardEnd
    else { return }
    keyboardEnd = end
    keyboardMoving = true
    textView.setNeedsLayout()
    textView.layoutIfNeeded()
    keyboardMoving = false
  }

  override func viewWillLayoutSubviews() {
    super.viewWillLayoutSubviews()
    if measured?.width != textView.bounds.width {
      measure(across: textView.bounds.width)
    }
  }

  /// Sets the text between `top` and `bottom`, and hears how much of the title and of `top` is cut
  /// off.
  private func place() {
    let width = textView.bounds.width
    guard let lines = textView.lines, let measured, measured.width == width else { return }
    let area = lines.scale.typeArea(width: width)
    textView.spaceTheTitle(within: area.lineLength)
    let placement = lines.placement
    // Where the editor's lines start on the page: on the pixel `top` ends on, moved as they are
    // moved to land where their own `Text`s would.
    textView.coveredTop = measured.top
    let start = (measured.top / lines.pixel).rounded() * lines.pixel + placement.viewOffset
    let inset = UIEdgeInsets(
      top: start + placement.titleInset, left: area.margin,
      bottom: measured.bottom - (start - measured.top) - placement.excess,
      right: width - area.margin - area.lineLength)
    if textView.textContainerInset != inset {
      textView.textContainerInset = inset
    }
    let below = bottomMargin + keyboardInset
    if textView.contentInset.bottom != below {
      textView.contentInset.bottom = below
    }
    // The scroll indicator stops at the keyboard's top too.
    if textView.verticalScrollIndicatorInsets.bottom != keyboardInset {
      textView.verticalScrollIndicatorInsets.bottom = keyboardInset
    }
    let shownHeight = textView.bounds.inset(by: textView.adjustedContentInset).height
    if shownHeight < height {
      // Less of the page shows, as with the keyboard up.
      textView.showTheCaret(animated: keyboardMoving)
    }
    height = shownHeight
    top.view.frame = CGRect(x: 0, y: 0, width: width, height: measured.top)
    bottom.view.frame = CGRect(
      x: 0, y: textView.contentSize.height - measured.bottom, width: width,
      height: measured.bottom)
    let shown = textView.contentOffset.y + textView.adjustedContentInset.top
    let height = textView.titleHeight
    let cut = height > 0 ? min(max((shown - measured.top) / height, 0), 1) : 0
    if cut != cutOff {
      cutOff = cut
      titleCutOff(cut)
    }
    let cutAbove = measured.top > 0 ? min(max(shown / measured.top, 0), 1) : 0
    if cutAbove != topCut {
      topCut = cutAbove
      topCutOff(cutAbove)
    }
  }
}

extension PlaceholderTextView: @preconcurrency NSTextStorageDelegate {
  /// Forgets the text as read, and the character last put back once the text's offsets shift.
  func textStorage(
    _ storage: NSTextStorage, didProcessEditing edited: NSTextStorage.EditActions,
    range: NSRange, changeInLength delta: Int
  ) {
    read = nil
    if delta != 0 { putBack = nil }
  }
}

/// A text view that shows `placeholder` over its first line while that line is empty, composed text
/// included, and offers `dayTitle` as the title while it is. VoiceOver offers each link and mention in it as an action that hands its address to
/// `open`.
final class PlaceholderTextView: UITextView {
  var open: (URL) -> Void = { _ in }
  /// The view of the recording or photo with an ID, in the environment last shown.
  var player: (UUID) -> AnyView = { _ in AnyView(EmptyView()) }
  /// The IDs among the body's recordings that are photos.
  var photoIDs: Set<UUID> = []

  /// Views placed in the text view over its insets, whose touches are theirs alone.
  var hosted: [UIView] = []
  /// Called after each layout of the text view, as it scrolls too, and as its content's height
  /// changes.
  var laidOut: () -> Void = {}

  /// The dots over the mentions, drawn in a view of their own.
  private let mentionStrokes = MentionStrokes()
  private lazy var mentionLayer: UIView = {
    let model = mentionStrokes
    let view = UIHostingConfiguration { MentionStrokesView(model: model) }
      .margins(.all, 0).makeContentView()
    view.isUserInteractionEnabled = false
    view.backgroundColor = .clear
    return view
  }()

  /// Places a dot over each character of the body's mentions.
  private func placeMentionStrokes() {
    if mentionLayer.superview == nil { insertSubview(mentionLayer, at: 0) }
    mentionLayer.frame = bounds
    var strokes: [MentionStrokes.Stroke] = []
    let size = lines?.scale.size(.body) ?? 16
    let tracking = lines?.scale.tracking(.body) ?? 0
    // A character's middle stands below its line's.
    let drop = ((lines?.scale.lineHeight(.body) ?? size) - size) / 2 - size * 0.15
    let dot = size * 0.17
    textStorage.enumerateAttribute(
      .mention, in: NSRange(location: 0, length: textStorage.length)
    ) { value, range, _ in
      guard value is URL else { return }
      (textStorage.string as NSString).enumerateSubstrings(
        in: range, options: .byComposedCharacterSequences
      ) { _, character, _, _ in
        guard let start = self.position(from: self.beginningOfDocument, offset: character.location),
          let end = self.position(from: start, offset: character.length),
          let found = self.textRange(from: start, to: end)
        else { return }
        let box = self.firstRect(for: found)
        guard box.width > 1, box.intersects(self.bounds) else { return }
        let rect = CGRect(
          x: box.midX - tracking / 2 - dot / 2 - self.bounds.minX,
          y: box.midY + drop - size * 0.84 - dot / 2 - self.bounds.minY, width: dot, height: dot)
        strokes.append(MentionStrokes.Stroke(rect: rect, seed: 0))
      }
    }
    if strokes != mentionStrokes.strokes { mentionStrokes.strokes = strokes }
  }

  override var contentSize: CGSize {
    didSet {
      if contentSize != oldValue { setNeedsLayout() }
    }
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let fitted = placeholder.sizeThatFits(
      CGSize(width: textContainer.size.width, height: .greatestFiniteMagnitude))
    placeholder.frame = CGRect(
      x: textContainerInset.left, y: textContainerInset.top, width: textContainer.size.width,
      height: fitted.height)
    laidOut()
    placeMentionStrokes()
    // After `laidOut`, which may space the text anew.
    if let kept {
      self.kept = nil
      keep(kept)
    }
  }

  /// What is copied to and pasted from in place of the device's.
  var ownPasteboard: UIPasteboard?
  var pasteboard: UIPasteboard { ownPasteboard ?? .general }

  override func copy(_ sender: Any?) {
    if !copyWithRecordings() { super.copy(sender) }
  }

  override func cut(_ sender: Any?) {
    guard let range = selectedTextRange, copyWithRecordings() else {
      super.cut(sender)
      return
    }
    guard delegate?.textView?(self, shouldChangeTextIn: selectedRange, replacementText: "") != false
    else { return }
    replace(range, withText: "")
  }

  override func paste(_ sender: Any?) {
    guard let range = selectedTextRange, let copied = copiedWithRecordings else {
      super.paste(sender)
      return
    }
    // A photo alone, left out: nothing is pasted, and the selection stays.
    guard copied.length > 0 else { return }
    _ = pasteDelegate?.textPasteConfigurationSupporting?(self, performPasteOf: copied, to: range)
  }

  /// A recording copied alone has no text to paste, so UIKit wouldn't offer to.
  override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
    if action == #selector(paste(_:)), isEditable,
      pasteboard.contains(pasteboardTypes: [CopiedText.type])
    {
      return true
    }
    return super.canPerformAction(action, withSender: sender)
  }

  override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
    takes(recognizer, at: recognizer.location(in: self))
      && super.gestureRecognizerShouldBegin(recognizer)
  }

  /// Whether `recognizer` may start at `point`: its pan while it `scrolls`, and its other gestures
  /// nowhere over a hosted view, so a tap there is the view's and doesn't put the caret in.
  func takes(_ recognizer: UIGestureRecognizer, at point: CGPoint) -> Bool {
    if recognizer === panGestureRecognizer { return scrolls }
    guard recognizer.view === self else { return true }
    return !hosted.contains { !$0.isHidden && $0.frame.contains(point) }
  }

  /// Whether a drag scrolls the page. Not `isScrollEnabled`, which scrolls a text view to its top.
  var scrolls = true

  /// Set while the editor sets the text's attributes itself: the caret stays where it is, and
  /// TextKit, laying out again, places it by an estimate until it has.
  var restyling = false

  /// The selection as `showTheCaret()` last saw it.
  private var shownSelection: NSRange?

  /// Scrolls by as little as keeps the caret's line within what the page shows clear of its
  /// insets, as the fade at its bottom: UIKit keeps it only within the text view's bounds. With a
  /// selection, the end that moved; when both moved, as on Select All, the page stays. `animated`,
  /// it scrolls there smoothly, drawing the text on the way: TextKit draws only what is shown at
  /// the end of a scroll moved in an animation block.
  func showTheCaret(animated: Bool = false) {
    guard isFirstResponder, !restyling, let range = selectedTextRange else { return }
    let selection = selectedRange
    let before = shownSelection
    shownSelection = selection
    let position: UITextPosition
    if selection.length == 0 || before == nil {
      position = range.end
    } else if before?.location == selection.location {
      position = range.end
    } else if before.map(NSMaxRange) == NSMaxRange(selection) {
      position = range.start
    } else {
      return
    }
    // A caret far from what is laid out is placed by an estimate; laid out there, it moves.
    for _ in 0..<3 {
      let caret = caretRect(for: position)
      let shown = bounds.inset(by: adjustedContentInset)
      var y = contentOffset.y
      if caret.maxY > shown.maxY {
        y += caret.maxY - shown.maxY
      } else if caret.minY < shown.minY {
        y -= shown.minY - caret.minY
      }
      guard y != contentOffset.y else { return }
      if animated {
        setContentOffset(CGPoint(x: contentOffset.x, y: y), animated: true)
        return
      }
      contentOffset.y = y
      layoutIfNeeded()
    }
  }

  /// How far down from the top of what the page shows the text is covered once the title scrolls
  /// off: the header that stands in for what is above the title is as tall.
  var coveredTop: CGFloat = 0
  /// The reading position the next layout puts back.
  private var kept: ReadingPosition?
  /// The character last put back, and the offset the page was left at. Until the page moves or the
  /// text is edited, the next change keeps that character, not the first of the line now at the
  /// top (#159).
  private var putBack: (location: Int, offset: CGFloat)?

  /// Puts the reading position back at the next layout, as the text is set in new lines: in
  /// layout, not while SwiftUI updates the page, which hears the title's cut-off as it scrolls.
  /// Called before the text is set again.
  func keepTheReadingPosition() {
    kept = readingPosition()
  }

  /// Where the line that `keepTheReadingPosition` keeps in place starts, from the view's top
  /// leading corner: the reader's line, or, while the page's top shows and stays as the text is
  /// set again, the foot of the `unscaled` points at the top of the text's content that keep
  /// their height at every size, below which everything is set larger or smaller.
  func keptLineStart(keepingTop unscaled: CGFloat) -> CGPoint {
    CGPoint(
      x: textContainerInset.left,
      y: readingPosition()?.lineTop ?? unscaled - contentOffset.y)
  }

  /// Where the reader is: the character at the top of what the page shows clear of its insets and
  /// `coveredTop`, or the one last put back while it still holds, and how far below the page's
  /// offset its line's top is. Nil while the page's top shows, which stays at the top as the text
  /// is set again, the back mark on it unmoved.
  private func readingPosition() -> ReadingPosition? {
    let shownTop = contentOffset.y + adjustedContentInset.top
    guard shownTop >= 1 else { return nil }
    let location: Int
    if let putBack, putBack.offset == contentOffset.y {
      location = putBack.location
    } else {
      let point = CGPoint(x: textContainerInset.left + 1, y: shownTop + coveredTop + 1)
      guard let position = closestPosition(to: point) else { return nil }
      location = offset(from: beginningOfDocument, to: position)
    }
    guard let line = lineRect(at: location) else { return nil }
    return ReadingPosition(location: location, lineTop: line.minY - contentOffset.y)
  }

  /// Scrolls so `reading`'s line is as far below the page's offset as it was, within how far the
  /// page scrolls.
  private func keep(_ reading: ReadingPosition) {
    // A line far from what is laid out is placed by an estimate; laid out there, it moves.
    for _ in 0..<3 {
      guard let line = lineRect(at: reading.location) else { return }
      let lowest = -adjustedContentInset.top
      let highest = max(lowest, contentSize.height + adjustedContentInset.bottom - bounds.height)
      contentOffset.y = min(max(line.minY - reading.lineTop, lowest), highest)
      layoutIfNeeded()
    }
    putBack = (reading.location, contentOffset.y)
  }

  /// Where the line of the character at `location` is drawn, in the view's own coordinates.
  private func lineRect(at location: Int) -> CGRect? {
    guard let start = position(from: beginningOfDocument, offset: location),
      let end = position(from: start, offset: 1),
      let range = textRange(from: start, to: end)
    else { return nil }
    let rect = firstRect(for: range)
    return rect.isNull || rect.isInfinite ? nil : rect
  }

  /// The lines the text was last set in; nil until it is first set.
  var lines: EditorLines?
  /// The space below the title, as `spaceTheTitle(within:)` last measured it.
  var titleSpacing: CGFloat = 0
  /// How tall the title's lines are, as `spaceTheTitle(within:)` last measured them.
  var titleHeight: CGFloat = 0

  var titleAttributes: [NSAttributedString.Key: Any] {
    lines?.title(spacing: titleSpacing) ?? [:]
  }

  /// Sets the space below the title for the title's lines `width` wide, when they have changed:
  /// the body follows the title's last line, wherever it wraps.
  func spaceTheTitle(within width: CGFloat) {
    guard let lines, markedTextRange == nil else { return }
    let title = writing.title.isEmpty ? " " : writing.title
    let height = NSAttributedString(string: title, attributes: lines.title(spacing: 0))
      .boundingRect(
        with: CGSize(width: width, height: .greatestFiniteMagnitude),
        options: .usesLineFragmentOrigin, context: nil
      ).height
    titleHeight = height
    let spacing = lines.placement.spacing(belowTitleOf: height)
    guard spacing != titleSpacing else { return }
    titleSpacing = spacing
    let end = min(bodyStart, textStorage.length)
    textStorage.addAttribute(
      .paragraphStyle, value: titleAttributes[.paragraphStyle] ?? NSParagraphStyle(),
      range: NSRange(location: 0, length: end))
    WritingTextView.Coordinator.typeInTheLinesRole(in: self)
  }

  /// The title, body, links, and recordings the text holds, read once per edit.
  var writing: WritingText {
    if textStorage.delegate !== self {
      textStorage.delegate = self
    }
    if let read { return read }
    let writing = WritingText(text: text, links: textLinks, recordings: textRecordings)
    read = writing
    return writing
  }

  /// The text's title, body, links, and recordings as last read, until the text storage is next edited.
  fileprivate var read: WritingText?

  /// Where the body starts: after the first line break, or past the end when there is none.
  var bodyStart: Int {
    let string = text as NSString
    let lineBreak = WritingText.firstLineBreak(in: string)
    return lineBreak.location == NSNotFound ? string.length + 1 : NSMaxRange(lineBreak)
  }

  override var accessibilityCustomActions: [UIAccessibilityCustomAction]? {
    get {
      linkedText.map { text, url in
        UIAccessibilityCustomAction(name: "「\(text)」を開く") { [weak self] _ in
          self?.open(url)
          return self != nil
        }
      }
    }
    set {}
  }

  private(set) lazy var placeholder: UILabel = {
    let label = UILabel()
    // One line at any size: a day too long for the line is set smaller, not cut.
    label.adjustsFontSizeToFitWidth = true
    label.minimumScaleFactor = 0.25
    addSubview(label)
    return label
  }()

  /// As tall as the type on the caret's line, from its ascender to its descender, not the line's
  /// whole box.
  override func caretRect(for position: UITextPosition) -> CGRect {
    let caret = super.caretRect(for: position)
    guard let type = typeExtent(atHeightOf: caret) else { return caret }
    return CGRect(
      x: caret.minX, y: type.lowerBound, width: caret.width,
      height: type.upperBound - type.lowerBound)
  }

  /// The highlight as UIKit draws it, with each of the selection's handles where the caret would
  /// be at that end, and as tall. An empty range is UIKit's.
  override func selectionRects(for range: UITextRange) -> [UITextSelectionRect] {
    let rects = super.selectionRects(for: range)
    guard !range.isEmpty else { return rects }
    return rects.map(Highlight.init) + [
      SelectionEnd(at: range.start, isStart: true, of: rects, in: self),
      SelectionEnd(at: range.end, isStart: false, of: rects, in: self),
    ]
  }

  /// From the ascender to the descender of the type on the line laid out at `rect`'s middle, in
  /// the view's coordinates; nil where no line is laid out there. A line with no characters, as
  /// after a last line break, is in the body's type, or the title's in an empty text.
  private func typeExtent(atHeightOf rect: CGRect) -> ClosedRange<CGFloat>? {
    guard let lines else { return nil }
    let inset = textContainerInset
    guard textStorage.length > 0 else {
      return typeExtent(of: titleAttributes, onLineAt: inset.top)
    }
    let point = CGPoint(x: rect.midX - inset.left, y: rect.midY - inset.top)
    guard let fragment = textLayoutManager?.textLayoutFragment(for: point) else { return nil }
    let origin = fragment.layoutFragmentFrame.origin
    let found = fragment.textLineFragments.first { line in
      let bounds = line.typographicBounds.offsetBy(dx: origin.x, dy: origin.y)
      return bounds.minY <= point.y && point.y < bounds.maxY
    }
    guard let line = found ?? fragment.textLineFragments.last else { return nil }
    let top = inset.top + origin.y + line.typographicBounds.minY
    guard line.characterRange.length > 0,
      let font = line.attributedString.attribute(
        .font, at: line.characterRange.location, effectiveRange: nil) as? UIFont
    else { return typeExtent(of: lines.body, onLineAt: top) }
    if line.attributedString.attribute(
      .attachment, at: line.characterRange.location, effectiveRange: nil) is RecordingAttachment
    {
      // Beside a recording, at its middle.
      let middle = top + line.typographicBounds.height / 2
      let half = (font.ascender - font.descender) / 2
      return (middle - half)...(middle + half)
    }
    let baseline = top + line.glyphOrigin.y
    return (baseline - font.ascender)...(baseline - font.descender)
  }

  /// From the ascender to the descender of text set in `attributes` on a line whose box starts at
  /// `top`, with its baseline placed as `EditorLines` says.
  private func typeExtent(
    of attributes: [NSAttributedString.Key: Any], onLineAt top: CGFloat
  ) -> ClosedRange<CGFloat>? {
    guard let font = attributes[.font] as? UIFont,
      let paragraph = attributes[.paragraphStyle] as? NSParagraphStyle
    else { return nil }
    let baseline = top + paragraph.maximumLineHeight + font.descender
    return (baseline - font.ascender)...(baseline - font.descender)
  }

  /// Shows the placeholder while the first line is empty, composed text included.
  func showPlaceholderIfUntitled() {
    placeholder.isHidden = !isUntitled
  }

  private var isUntitled: Bool { text.isEmpty || text.hasPrefix("\n") }

  /// The day offered as the title, which the placeholder shows; nil for 「タイトル」.
  var dayTitle: String?

  /// What goes in before `typed` at `range`: `dayTitle` when `typed` is a line break at the start
  /// of an empty title with nothing selected, and otherwise nothing.
  func dayTitle(before typed: String, at range: NSRange) -> String {
    guard let dayTitle, typed == "\n", range == NSRange(location: 0, length: 0), isUntitled else {
      return ""
    }
    return dayTitle
  }
}

extension TypeScale {
  /// `role`'s font, line box, and tracking, as `textStyle(role)` sets them, and for the body the
  /// line-breaking rules `Text(body:)` sets.
  func attributes(_ role: TextRole, in families: [FontFamily]) -> [NSAttributedString.Key: Any] {
    let paragraph = NSMutableParagraphStyle()
    paragraph.minimumLineHeight = lineHeight(role)
    paragraph.maximumLineHeight = lineHeight(role)
    paragraph.lineBreakStrategy = .standard
    var attributes: [NSAttributedString.Key: Any] = [
      .font: font(role, in: families),
      .foregroundColor: UIColor.palette(\.label),
      .paragraphStyle: paragraph,
      .tracking: tracking(role),
    ]
    if role == .body {
      attributes[NSAttributedString.Key(kCTLanguageAttributeName as String)] =
        AttributedString.bodyLanguage
    }
    return attributes
  }
}

/// A part of a selection's highlight as UIKit laid it out, holding neither of its ends.
private final class Highlight: UITextSelectionRect {
  private let base: UITextSelectionRect

  init(_ base: UITextSelectionRect) {
    self.base = base
  }

  override var rect: CGRect { base.rect }
  override var writingDirection: NSWritingDirection { base.writingDirection }
  override var isVertical: Bool { base.isVertical }
  override var containsStart: Bool { false }
  override var containsEnd: Bool { false }
}

/// One end of a selection, where its handle stands, with no highlight of its own.
private final class SelectionEnd: UITextSelectionRect {
  private let edge: CGRect
  private let direction: NSWritingDirection
  private let isStart: Bool

  /// At `position`, where `view` puts its caret, written in the direction UIKit gives that end
  /// among `rects`.
  init(
    at position: UITextPosition, isStart: Bool, of rects: [UITextSelectionRect], in view: UITextView
  ) {
    let caret = view.caretRect(for: position)
    edge = CGRect(x: caret.midX, y: caret.minY, width: 0, height: caret.height)
    let uikits = rects.first { isStart ? $0.containsStart : $0.containsEnd }
    direction = uikits?.writingDirection ?? .natural
    self.isStart = isStart
  }

  override var rect: CGRect { edge }
  override var writingDirection: NSWritingDirection { direction }
  override var isVertical: Bool { false }
  override var containsStart: Bool { isStart }
  override var containsEnd: Bool { !isStart }
}
