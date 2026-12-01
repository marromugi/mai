import Foundation

/// A recording in a writing's body, standing for the `character` at `location`, in the body's
/// UTF-16 code units. `id` names it in the `RecordingStore`.
nonisolated struct BodyRecording: Equatable, Codable, Sendable {
  let id: UUID
  let location: Int

  /// The object replacement character: what stands in the text where a recording is.
  static let character = "\u{FFFC}"
}

extension [BodyRecording] {
  /// These recordings made to fit `body`: in order, one to a place, each where the body has
  /// `BodyRecording.character`. The rest are dropped.
  nonisolated func fitted(to body: String) -> [BodyRecording] {
    guard !isEmpty else { return [] }
    let text = body as NSString
    var fitted: [BodyRecording] = []
    for recording in sorted(by: { $0.location < $1.location })
    where recording.location >= 0 && recording.location < text.length
      && recording.location != fitted.last?.location
      && text.substring(with: NSRange(location: recording.location, length: 1))
        == BodyRecording.character
    {
      fitted.append(recording)
    }
    return fitted
  }
}

/// A saved recording, or nil where it can't be read as one.
nonisolated struct ReadableRecording: Decodable {
  let recording: BodyRecording?

  init(from decoder: any Decoder) throws {
    recording = try? BodyRecording(from: decoder)
  }
}

nonisolated extension KeyedDecodingContainer {
  /// The recordings under `key` that can be read and fit `body`. A value that isn't a list reads
  /// as none, so the writing is read whatever its recordings say.
  func recordings(forKey key: Key, in body: String) -> [BodyRecording] {
    let saved = (try? decodeIfPresent([ReadableRecording].self, forKey: key)) ?? nil
    return (saved ?? []).compactMap(\.recording).fitted(to: body)
  }
}
