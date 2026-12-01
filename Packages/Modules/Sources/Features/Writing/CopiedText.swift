import UIKit

/// Text copied with recordings in it.
nonisolated struct CopiedText: Codable, Equatable {
  let text: String
  /// The recordings in `text`, in its UTF-16 offsets.
  let recordings: [BodyRecording]

  /// What it is called on the pasteboard.
  static let type = "com.marromugi.mai.text-with-recordings"
}

extension PlaceholderTextView {
  /// Copies the selection with its recordings, and as text without them for elsewhere. False when it
  /// has none, or the pasteboard didn't take them.
  func copyWithRecordings() -> Bool {
    let selection = selectedRange
    let recordings = textRecordings.filter { NSLocationInRange($0.location, selection) }
    guard !recordings.isEmpty else { return false }
    let copied = CopiedText(
      text: (text as NSString).substring(with: selection),
      recordings: recordings.map {
        BodyRecording(id: $0.id, location: $0.location - selection.location)
      })
    guard let data = try? JSONEncoder().encode(copied) else { return false }
    let plain = textStorage.attributedSubstring(from: selection)
      .withoutObjects(keepingRecordings: .none)
    pasteboard.items = [[CopiedText.type: data, "public.utf8-plain-text": plain.string]]
    return pasteboard.contains(pasteboardTypes: [CopiedText.type])
  }

  /// What was copied with its recordings, as text to paste; nil when it is something else.
  var copiedWithRecordings: NSAttributedString? {
    guard let data = pasteboard.data(forPasteboardType: CopiedText.type),
      let copied = try? JSONDecoder().decode(CopiedText.self, from: data)
    else { return nil }
    let text = NSMutableAttributedString(string: copied.text)
    for recording in copied.recordings.fitted(to: copied.text) {
      text.addAttribute(
        .attachment, value: attachment(for: recording.id),
        range: NSRange(location: recording.location, length: 1))
    }
    return text
  }
}
