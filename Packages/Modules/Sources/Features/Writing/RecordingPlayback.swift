import AVFoundation
import Observation

/// Plays the page's recordings, one at a time.
@Observable final class RecordingPlayback {
  /// The recording playing or paused, if any.
  private(set) var current: UUID?
  private(set) var isPlaying = false
  @ObservationIgnored private var player: AVAudioPlayer?
  @ObservationIgnored private var finishing: Finishing?
  /// Names what plays apart from what played before it.
  @ObservationIgnored private(set) var turn = UUID()
  @ObservationIgnored private var observers: [any NSObjectProtocol] = []

  /// How far into the recording with `id` it is, in seconds; nil when it is neither playing nor
  /// paused.
  func position(in id: UUID) -> TimeInterval? {
    id == current ? player?.currentTime : nil
  }

  /// Plays the recording with `id`, whose sound is in `file`, from where it was paused or else its
  /// start; pauses it when it is playing. One already playing stops.
  func toggle(_ id: UUID, in file: URL) {
    if id == current, let player {
      if isPlaying {
        pause()
      } else {
        isPlaying = player.play()
      }
      return
    }
    stop()
    do {
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(.playback, mode: .default)
      try session.setActive(true)
      let player = try AVAudioPlayer(contentsOf: file)
      let turn = UUID()
      let finishing = Finishing { [weak self] in self?.ended(turn) }
      player.delegate = finishing
      guard player.play() else {
        recordingLogger.error("Recording \(id) didn't play.")
        AVAudioSession.deactivate()
        return
      }
      self.player = player
      self.finishing = finishing
      self.turn = turn
      current = id
      isPlaying = true
      observe()
    } catch {
      recordingLogger.error("Recording \(id) didn't play: \(error)")
      AVAudioSession.deactivate()
    }
  }

  /// Ends what plays if it is still the one of `turn`, which has come to its end.
  func ended(_ turn: UUID) {
    if turn == self.turn { stop() }
  }

  /// Moves what is playing or paused to `time`, in seconds, kept within its length.
  func seek(to time: TimeInterval) {
    guard let player else { return }
    player.currentTime = min(max(time, 0), player.duration)
  }

  func pause() {
    player?.pause()
    isPlaying = false
  }

  /// Ends what is playing or paused unless it is one of `recordings`.
  func stop(unlessIn recordings: [BodyRecording]) {
    if let current, !recordings.contains(where: { $0.id == current }) { stop() }
  }

  /// Ends what is playing or paused, back at its start.
  func stop() {
    guard let player else { return }
    player.stop()
    self.player = nil
    finishing = nil
    current = nil
    isPlaying = false
    for observer in observers { NotificationCenter.default.removeObserver(observer) }
    observers = []
    AVAudioSession.deactivate()
  }

  /// Pauses where the system has: as a call comes in, or the headphones come out.
  private func observe() {
    let center = NotificationCenter.default
    observers = [
      center.addObserver(
        forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
      ) { [weak self] note in
        guard note.began else { return }
        MainActor.assumeIsolated { self?.pause() }
      },
      center.addObserver(
        forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main
      ) { [weak self] note in
        guard
          note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue
        else { return }
        MainActor.assumeIsolated { self?.pause() }
      },
    ]
  }

  /// Hears the player's end for the playback, which is no `NSObject`.
  private final class Finishing: NSObject, AVAudioPlayerDelegate {
    private let finished: () -> Void

    init(finished: @escaping () -> Void) {
      self.finished = finished
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully: Bool) {
      Task { @MainActor in finished() }
    }
  }
}
