import Foundation
import os

/// How long a recording is, and how loud it is along the way.
nonisolated struct RecordingInfo: Codable, Equatable, Sendable {
  /// In seconds.
  let duration: TimeInterval
  /// From 0, silent, to 1, the loudest: at most `kept`, evenly apart over the whole recording.
  let levels: [Float]

  static let kept = 64

  /// `levels`, as measured, made into at most `kept`: each the average of its stretch.
  init(duration: TimeInterval, measured levels: [Float]) {
    self.duration = duration
    self.levels = levels.averaged(in: min(Self.kept, levels.count))
  }
}

nonisolated extension [Float] {
  /// These levels cut into `count` stretches as even as can be, as the average of each. A stretch
  /// shorter than one level takes the level it falls in; no levels are silence.
  func averaged(in count: Int) -> [Float] {
    (0..<count).map { index in
      guard !isEmpty else { return 0 }
      let start = index * self.count / count
      let end = Swift.max(start + 1, (index + 1) * self.count / count)
      return self[start..<end].reduce(0, +) / Float(end - start)
    }
  }
}

/// Where the recordings made on the device are kept: each in a directory of its own named by its
/// ID, with its `RecordingInfo`, under complete file protection, so they can be read only while
/// the device is unlocked. A writing points at its recordings by these IDs.
nonisolated struct RecordingStore: Sendable {
  let directory: URL

  /// The store in the app's Application Support directory.
  static let onDevice = RecordingStore(
    directory: .applicationSupportDirectory.appending(
      path: "Recordings", directoryHint: .isDirectory))

  /// Moves the recording in `file` into the store as the one with `id`. It is there with `info`, or
  /// not at all, and then still in `file`.
  @concurrent func keep(_ file: URL, as id: UUID, info: RecordingInfo) async throws(UnkeptRecording)
  {
    let partial = directory.appending(
      path: ".\(id.uuidString).partial", directoryHint: .isDirectory)
    let protection: [FileAttributeKey: Any] = [.protectionKey: FileProtectionType.complete]
    let sound = partial.appending(path: Self.sound)
    do {
      try FileManager.default.createDirectory(
        at: partial, withIntermediateDirectories: true, attributes: protection)
      try JSONEncoder().encode(info).write(
        to: partial.appending(path: Self.info), options: .completeFileProtection)
      try FileManager.default.copyItem(at: file, to: sound)
      try FileManager.default.setAttributes(
        protection, ofItemAtPath: sound.path(percentEncoded: false))
      try FileManager.default.moveItem(at: partial, to: folder(of: id))
    } catch {
      remove(partial)
      throw UnkeptRecording(reason: error)
    }
    remove(file)
  }

  /// What is known of the recording with `id`, or nil when the device has no such recording or
  /// can't read it now.
  @concurrent func info(_ id: UUID) async -> RecordingInfo? {
    guard FileManager.default.isReadableFile(atPath: sound(of: id).path(percentEncoded: false))
    else { return nil }
    do {
      let data = try Data(contentsOf: folder(of: id).appending(path: Self.info))
      return try JSONDecoder().decode(RecordingInfo.self, from: data)
    } catch {
      recordingLogger.error("The info of recording \(id) couldn't be read: \(error)")
      return nil
    }
  }

  /// Removes the recording with `id`.
  func remove(_ id: UUID) {
    remove(folder(of: id))
  }

  /// The sound file of the recording with `id`.
  func sound(of id: UUID) -> URL {
    folder(of: id).appending(path: Self.sound)
  }

  private func folder(of id: UUID) -> URL {
    directory.appending(path: id.uuidString, directoryHint: .isDirectory)
  }

  private func remove(_ url: URL) {
    do {
      try FileManager.default.removeItem(at: url)
    } catch CocoaError.fileNoSuchFile {
      // Never made.
    } catch {
      recordingLogger.error("\(url.lastPathComponent) was left behind: \(error)")
    }
  }

  private static let sound = "recording.m4a"
  private static let info = "info.json"
}

/// A recording made that couldn't be kept on the device, so it isn't in the writing.
nonisolated struct UnkeptRecording: LocalizedError {
  let reason: any Error

  var errorDescription: String? {
    "録音を端末に残せませんでした。端末の空き容量を確かめて、もう一度保存してください。"
  }
}

nonisolated let recordingLogger = Logger(subsystem: "com.marromugi.mai", category: "recordings")
