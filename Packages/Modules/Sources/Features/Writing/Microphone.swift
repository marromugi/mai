import AVFoundation

/// What records on the writing page: the device's microphone, or a stand-in.
struct Microphone {
  /// Whether the app may record, asking the person the first time.
  let allowed: () async -> Bool
  /// Starts recording into the file, and answers the recording under way.
  let record: (_ file: URL) throws -> any SoundRecording
}

/// A recording under way.
protocol SoundRecording: AnyObject {
  /// How loud it is now, from 0, silent, to 1.
  var level: Float { get }
  /// How much is recorded, in seconds.
  var duration: TimeInterval { get }
  /// Called once if it ends on its own, as when a call comes in.
  var ended: () -> Void { get set }
  /// Ends it, with the file whole.
  func stop()
}

extension Microphone {
  static let device = Microphone(
    allowed: { await AVAudioApplication.requestRecordPermission() },
    record: { try DeviceRecording(to: $0) })
}

/// A recording by the device's microphone, as mono AAC.
private final class DeviceRecording: NSObject, SoundRecording, AVAudioRecorderDelegate {
  var ended: () -> Void = {}
  private let recorder: AVAudioRecorder
  private var interrupted: (any NSObjectProtocol)?

  init(to file: URL) throws {
    let session = AVAudioSession.sharedInstance()
    try session.setCategory(.record, mode: .default)
    try session.setActive(true)
    recorder = try AVAudioRecorder(
      url: file,
      settings: [
        AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1,
        AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
      ])
    super.init()
    recorder.delegate = self
    recorder.isMeteringEnabled = true
    guard recorder.record() else {
      AVAudioSession.deactivate()
      throw UnstartedRecording()
    }
    interrupted = NotificationCenter.default.addObserver(
      forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
    ) { [weak self] note in
      guard note.began else { return }
      MainActor.assumeIsolated { self?.end() }
    }
  }

  var level: Float {
    recorder.updateMeters()
    return Self.level(decibels: recorder.averagePower(forChannel: 0))
  }

  var duration: TimeInterval { recorder.currentTime }

  func stop() {
    if let interrupted { NotificationCenter.default.removeObserver(interrupted) }
    interrupted = nil
    recorder.delegate = nil
    recorder.stop()
    AVAudioSession.deactivate()
  }

  private func end() {
    guard interrupted != nil else { return }
    ended()
  }

  nonisolated func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully: Bool)
  {
    Task { @MainActor in end() }
  }

  nonisolated func audioRecorderEncodeErrorDidOccur(
    _ recorder: AVAudioRecorder, error: (any Error)?
  ) {
    recordingLogger.error("Recording stopped: \(error)")
    Task { @MainActor in end() }
  }

  /// `decibels` below full scale, from `quietest` up, as 0 to 1.
  static func level(decibels: Float) -> Float {
    let quietest: Float = -50
    return min(max(1 - decibels / quietest, 0), 1)
  }
}

/// A recording the device wouldn't start.
struct UnstartedRecording: Error {}

extension AVAudioSession {
  /// Lets go of the sound, so what was playing in another app goes on.
  static func deactivate() {
    do {
      try sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    } catch {
      recordingLogger.error("The audio session stayed active: \(error)")
    }
  }
}

nonisolated extension Notification {
  /// Whether an audio session interruption begins here.
  var began: Bool {
    userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
      == AVAudioSession.InterruptionType.began.rawValue
  }
}
