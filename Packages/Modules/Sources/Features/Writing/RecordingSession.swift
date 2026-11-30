import Foundation
import Observation

/// One recording being made with `microphone`, from asking for the microphone until it is kept in
/// `store` or thrown away.
@Observable final class RecordingSession: Identifiable {
  enum Phase {
    case asking
    /// The person hasn't let the app use the microphone.
    case denied
    case unstarted
    case recording
    case keeping
    case unkept(UnkeptRecording)
    /// Kept, or thrown away.
    case closed
  }

  /// The ID the recording is kept under.
  let id = UUID()
  private(set) var phase = Phase.asking
  /// How loud it has been, oldest first, one each `interval`.
  private(set) var levels: [Float] = []
  /// In seconds.
  private(set) var duration: TimeInterval = 0
  @ObservationIgnored private let microphone: Microphone
  @ObservationIgnored private let store: RecordingStore
  @ObservationIgnored private let file: URL
  @ObservationIgnored private let kept: (UUID) -> Void
  @ObservationIgnored private var recording: (any SoundRecording)?

  static let interval = Duration.milliseconds(33)

  /// `kept` hears the ID of the recording once it is in `store`.
  init(microphone: Microphone, store: RecordingStore, kept: @escaping (UUID) -> Void) {
    self.microphone = microphone
    self.store = store
    self.kept = kept
    file = .temporaryDirectory.appending(path: "\(UUID().uuidString).m4a")
  }

  /// Starts recording, and measures it until it ends or the task is cancelled.
  func run() async {
    guard case .asking = phase else { return }
    guard await microphone.allowed() else {
      phase = .denied
      return
    }
    // Closed while the person was asked.
    guard case .asking = phase, !Task.isCancelled else { return }
    do {
      let started = try microphone.record(file)
      started.ended = { [weak self] in Task { await self?.finish() } }
      recording = started
      phase = .recording
    } catch {
      recordingLogger.error("Recording didn't start: \(error)")
      phase = .unstarted
      return
    }
    while case .recording = phase, let recording {
      levels.append(recording.level)
      // An interrupted recorder answers 0: what was last measured holds then.
      duration = max(duration, recording.duration)
      do {
        try await Task.sleep(for: Self.interval)
      } catch {
        return
      }
    }
  }

  /// Ends the recording and keeps it in the store; from `unkept`, tries to keep it again.
  func finish() async {
    switch phase {
    case .recording:
      duration = max(duration, recording?.duration ?? 0)
      recording?.stop()
      recording = nil
    case .unkept: break
    default: return
    }
    phase = .keeping
    do {
      try await store.keep(
        file, as: id, info: RecordingInfo(duration: duration, measured: levels))
      phase = .closed
      kept(id)
    } catch {
      recordingLogger.error("A recording wasn't kept: \(error.reason)")
      phase = .unkept(error)
    }
  }

  /// Throws the recording away.
  func discard() {
    if case .keeping = phase { return }
    recording?.stop()
    recording = nil
    phase = .closed
    do {
      try FileManager.default.removeItem(at: file)
    } catch CocoaError.fileNoSuchFile {
      // Never started.
    } catch {
      recordingLogger.error("A discarded recording was left behind: \(error)")
    }
  }
}
