import SwiftUI
internal import Typesetting

/// The recording with `id` in the body: a capsule with a play button, the recording's voice as
/// a line of a letter, and its length. While it plays or is paused, the line past where it is is
/// dimmed, and the time is how far it is. A recording the device doesn't have can't be played.
struct RecordingPlayer: View {
  let id: UUID
  let recordings: Recordings?
  @State private var info: RecordingInfo?
  @State private var read = false
  @EnvironmentTypeScale private var scale

  var body: some View {
    let playback = recordings?.playback
    let playing = playback?.current == id && playback?.isPlaying == true
    TimelineView(.animation(minimumInterval: 1 / 30, paused: !playing)) { _ in
      RecordingPlayerFace(
        id: id, info: info, missing: read && info == nil, playing: playing,
        position: playback?.position(in: id)
      ) {
        guard let recordings else { return }
        recordings.playback.toggle(id, in: recordings.store.sound(of: id))
      }
    }
    .task(id: id) {
      let found = await recordings?.store.info(id)
      guard !Task.isCancelled else { return }
      info = found
      read = true
    }
  }

  /// The player's height, at `scale`.
  static func height(_ scale: TypeScale) -> CGFloat { 48 * unit(scale) }

  /// How large the player's parts are, at `scale`: no larger than leaves the letter room in a line.
  static func unit(_ scale: TypeScale) -> CGFloat { min(scale.scale, 1.6) }
}

/// How a `RecordingPlayer` looks: `position` is how far it has played, nil at rest.
struct RecordingPlayerFace: View {
  let id: UUID
  let info: RecordingInfo?
  let missing: Bool
  let playing: Bool
  let position: TimeInterval?
  let toggle: () -> Void
  @EnvironmentTypeScale private var scale

  var body: some View {
    let unit = RecordingPlayer.unit(scale)
    HStack(spacing: 0) {
      Button(action: toggle) {
        Image(systemName: playing ? "pause.fill" : "play.fill")
          .font(.system(size: 14 * unit))
          .foregroundStyle(Color.palette(\.label))
          .frame(width: 36 * unit, height: 36 * unit)
          .background(Color(Self.button), in: .circle)
          .contentShape(.rect.inset(by: -4))
      }
      .buttonStyle(.plain)
      .disabled(info == nil)
      .accessibilityLabel(playing ? "録音を一時停止" : "録音を再生")
      .accessibilityValue(Text(verbatim: missing ? "この端末にない録音" : time))
      .padding(.trailing, 14 * unit)
      if missing {
        Text("この端末にない録音")
          .font(.system(size: 13 * unit))
          .foregroundStyle(.secondary)
          .lineLimit(1)
          .minimumScaleFactor(0.5)
          .frame(maxWidth: .infinity, alignment: .leading)
          .accessibilityHidden(true)
      } else {
        VoiceLine(id: id, levels: info?.levels ?? [], played: played)
          .frame(height: 28 * unit)
          .accessibilityHidden(true)
        Text(verbatim: time)
          .font(.system(size: 14 * unit, weight: .medium).monospacedDigit())
          .foregroundStyle(Color.palette(\.label))
          .fixedSize()
          .padding(.leading, 12 * unit)
          .accessibilityHidden(true)
      }
    }
    .padding(.leading, 6 * unit)
    .padding(.trailing, 18 * unit)
    .frame(height: RecordingPlayer.height(scale))
    .background(Color.palette(\.surface), in: .capsule)
  }

  private var time: String {
    guard let info else { return "--:--" }
    return (position ?? info.duration).clock
  }

  /// The part of the recording played, from 0 to 1; all of it at rest.
  private var played: Double {
    guard let info, let position, info.duration > 0 else { return 1 }
    return min(position / info.duration, 1)
  }

  private static let button = UIColor { traits in
    traits.userInterfaceStyle == .dark ? .tertiarySystemBackground : .white
  }
}

/// The whole recording with `id` as a line of a letter. What is past `played` of the way is dimmed.
/// Nothing without `levels`.
private struct VoiceLine: View {
  let id: UUID
  let levels: [Float]
  let played: Double

  var body: some View {
    let levels = levels.evened()
    Canvas { context, size in
      // As wide however long the recording: a long one isn't a blur.
      let line = VoiceLetter.Line(
        rect: CGRect(origin: .zero, size: size), loops: Int(size.width / 8), start: 0)
      guard !levels.isEmpty, line.loops > 0 else { return }
      let strokes = VoiceLetter(id: id).strokes(line, to: Double(line.loops)) { loop in
        levels.level(at: loop / Double(line.loops) * Double(levels.count - 1))
      }
      let reached = size.width * played
      for (from, to, opacity) in [(0, reached, 1.0), (reached, size.width, 0.28)] where from < to {
        var part = context
        part.clip(to: Path(CGRect(x: from, y: 0, width: to - from, height: size.height)))
        part.draw(strokes, opacity: opacity)
      }
    }
  }
}

#Preview {
  VStack {
    RecordingPlayerFace(
      id: UUID(),
      info: RecordingInfo(duration: 131, measured: (0..<64).map { abs(sin(Float($0) / 3)) }),
      missing: false, playing: false, position: nil, toggle: {})
    RecordingPlayerFace(
      id: UUID(),
      info: RecordingInfo(duration: 131, measured: (0..<64).map { abs(sin(Float($0) / 3)) }),
      missing: false, playing: true, position: 50, toggle: {})
    RecordingPlayerFace(
      id: UUID(), info: nil, missing: true, playing: false, position: nil, toggle: {})
  }
  .padding()
}
