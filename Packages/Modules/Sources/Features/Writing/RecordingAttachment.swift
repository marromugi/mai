import SwiftUI
import UIKit

/// The recording or photo with `id` where it stands in the editor's text: a view in the line,
/// `height` tall.
nonisolated final class RecordingAttachment: NSTextAttachment {
  let id: UUID
  let height: CGFloat
  /// The font it stands in, whose descent it reaches down to.
  let descender: CGFloat
  /// How wide it is; nil is as wide as the line.
  let width: CGFloat?
  private let content: @MainActor () -> AnyView

  init(
    id: UUID, height: CGFloat, descender: CGFloat, width: CGFloat? = nil,
    content: @escaping @MainActor () -> AnyView
  ) {
    self.id = id
    self.height = height
    self.descender = descender
    self.width = width
    self.content = content
    super.init(data: nil, ofType: nil)
    allowsTextAttachmentView = true
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    preconditionFailure("A recording's attachment is made in code.")
  }

  override func viewProvider(
    for parentView: UIView?, location: any NSTextLocation, textContainer: NSTextContainer?
  ) -> NSTextAttachmentViewProvider? {
    let provider = Provider(
      textAttachment: self, parentView: parentView,
      textLayoutManager: textContainer?.textLayoutManager, location: location)
    provider.tracksTextAttachmentViewBounds = true
    return provider
  }

  /// The attachment's view across the line it is on.
  private final class Provider: NSTextAttachmentViewProvider {
    override func loadView() {
      guard let attachment = textAttachment as? RecordingAttachment else { return }
      let content = attachment.content
      // TextKit loads the views of a text view on the main thread.
      view = MainActor.assumeIsolated { RecordingAttachmentView(content: content()) }
    }

    override func attachmentBounds(
      for attributes: [NSAttributedString.Key: Any], location: any NSTextLocation,
      textContainer: NSTextContainer?, proposedLineFragment: CGRect, position: CGPoint
    ) -> CGRect {
      guard let attachment = textAttachment as? RecordingAttachment else { return .zero }
      return CGRect(
        x: 0, y: attachment.descender,
        width: attachment.width ?? textContainer?.size.width ?? proposedLineFragment.width,
        height: attachment.height)
    }
  }
}

/// A recording's view in the text.
final class RecordingAttachmentView: UIView {
  init(content: AnyView) {
    super.init(frame: .zero)
    let hosted = UIHostingConfiguration { content }.margins(.all, 0).makeContentView()
    hosted.frame = bounds
    hosted.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    addSubview(hosted)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) {
    preconditionFailure("A recording's view is made in code.")
  }
}

extension UITextView {
  /// The text's recordings, in order, in the text's UTF-16 offsets.
  var textRecordings: [BodyRecording] {
    var recordings: [BodyRecording] = []
    textStorage.enumerateAttribute(
      .attachment, in: NSRange(location: 0, length: textStorage.length)
    ) { value, range, _ in
      guard let attachment = value as? RecordingAttachment else { return }
      recordings.append(BodyRecording(id: attachment.id, location: range.location))
    }
    return recordings.fitted(to: text)
  }
}

extension NSAttributedString {
  var holdsARecording: Bool {
    var found = false
    enumerateAttribute(.attachment, in: NSRange(location: 0, length: length)) { value, _, stop in
      guard value is RecordingAttachment else { return }
      found = true
      stop.pointee = true
    }
    return found
  }

  /// Which recordings `withoutObjects(keepingRecordings:)` keeps.
  enum KeptRecordings {
    case none
    case all
    /// Those after the first line break.
    case afterTheFirstLine
  }

  /// Without the characters that stand for something in the text, other than the recordings kept.
  func withoutObjects(keepingRecordings kept: KeptRecordings) -> NSAttributedString {
    let copy = NSMutableAttributedString(attributedString: self)
    let text = string as NSString
    let firstKept =
      switch kept {
      case .none: length
      case .all: 0
      case .afterTheFirstLine: WritingText.firstLineBreak(in: text).location
      }
    for index in (0..<length).reversed()
    where text.substring(with: NSRange(location: index, length: 1)) == BodyRecording.character {
      let recording = attribute(.attachment, at: index, effectiveRange: nil) is RecordingAttachment
      guard !(recording && index >= firstKept) else { continue }
      copy.deleteCharacters(in: NSRange(location: index, length: 1))
    }
    return copy
  }
}
