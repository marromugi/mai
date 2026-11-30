import Foundation

@testable import Features

extension Microphone {
  /// A microphone that always may record, whose recordings are `recording`.
  static func standIn(_ recording: StandInRecording, allowed: Bool = true) -> Microphone {
    Microphone(allowed: { allowed }) { file in
      try Data("sound".utf8).write(to: file)
      recording.file = file
      return recording
    }
  }
}

/// A recording that is as loud and as long as it is told.
final class StandInRecording: SoundRecording {
  var level: Float = 0.5
  var duration: TimeInterval = 0
  var ended: () -> Void = {}
  var file: URL?
  private(set) var stops = 0

  func stop() {
    stops += 1
    duration = 0
  }
}
