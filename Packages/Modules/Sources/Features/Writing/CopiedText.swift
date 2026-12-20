import UIKit

/// Text copied with recordings and photos in it.
nonisolated struct CopiedText: Codable, Equatable {
  let text: String
  /// The recordings and photos in `text`, in its UTF-16 offsets.
  let recordings: [BodyRecording]
  /// The IDs among `recordings` that are photos.
  let photos: Set<UUID>

  /// What it is called on the pasteboard.
  static let type = "com.marromugi.mai.text-with-recordings"

  init(text: String, recordings: [BodyRecording], photos: Set<UUID>) {
    self.text = text
    self.recordings = recordings
    self.photos = photos
  }

  /// What was copied before photos were told apart has none.
  init(from decoder: any Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    text = try container.decode(String.self, forKey: .text)
    recordings = try container.decode([BodyRecording].self, forKey: .recordings)
    photos = try container.decodeIfPresent(Set<UUID>.self, forKey: .photos) ?? []
  }
}

extension PlaceholderTextView {
  /// Copies the selection with its recordings and photos, and as text without them for elsewhere.
  /// False when it has none, or the pasteboard didn't take them.
  func copyWithRecordings() -> Bool {
    let selection = selectedRange
    let recordings = textRecordings.filter { NSLocationInRange($0.location, selection) }
    guard !recordings.isEmpty else { return false }
    let copied = CopiedText(
      text: (text as NSString).substring(with: selection),
      recordings: recordings.map {
        BodyRecording(id: $0.id, location: $0.location - selection.location)
      }, photos: photoIDs.intersection(recordings.map(\.id)))
    guard let data = try? JSONEncoder().encode(copied) else { return false }
    let plain = textStorage.attributedSubstring(from: selection)
      .withoutObjects(keepingRecordings: .none)
    pasteboard.items = [[CopiedText.type: data, "public.utf8-plain-text": plain.string]]
    return pasteboard.contains(pasteboardTypes: [CopiedText.type])
  }

  /// What was copied with its recordings and photos, as text to paste; nil when it is something
  /// else. A photo is pasted once, where it is one of this writing's and stands nowhere outside
  /// the selection; elsewhere its character is left out.
  var copiedWithRecordings: NSAttributedString? {
    guard let data = pasteboard.data(forPasteboardType: CopiedText.type),
      let copied = try? JSONDecoder().decode(CopiedText.self, from: data)
    else { return nil }
    let selection = selectedRange
    var standing = Set(
      textRecordings.filter { !NSLocationInRange($0.location, selection) }.map(\.id))
    let text = NSMutableAttributedString(string: copied.text)
    var leftOut: [Int] = []
    for recording in copied.recordings.fitted(to: copied.text) {
      if copied.photos.contains(recording.id),
        !photoIDs.contains(recording.id) || !standing.insert(recording.id).inserted
      {
        leftOut.append(recording.location)
        continue
      }
      text.addAttribute(
        .attachment, value: attachment(for: recording.id),
        range: NSRange(location: recording.location, length: 1))
    }
    for location in leftOut.reversed() {
      text.deleteCharacters(in: NSRange(location: location, length: 1))
    }
    return text
  }
}
