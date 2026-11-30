import SwiftUI

/// What the writing pages make, keep, and play recordings with.
struct Recordings {
  let store: RecordingStore
  let microphone: Microphone
  let playback: RecordingPlayback
}

extension EnvironmentValues {
  /// Nil where nothing can be recorded or played.
  @Entry var recordings: Recordings?
}

nonisolated extension TimeInterval {
  /// As minutes and seconds, 「02:11」; from an hour up, with hours, 「1:02:11」. Part of a second
  /// is dropped.
  var clock: String {
    let seconds = Int(self)
    let parts = (seconds / 3600, seconds / 60 % 60, seconds % 60)
    return parts.0 > 0
      ? String(format: "%d:%02d:%02d", parts.0, parts.1, parts.2)
      : String(format: "%02d:%02d", parts.1, parts.2)
  }
}
