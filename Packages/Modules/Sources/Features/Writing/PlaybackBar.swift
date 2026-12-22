import SwiftUI
internal import Typesetting

/// The controls of the recording with `id`, which is playing or paused, on a glass capsule
/// across a screen `width` wide, no wider than `FloatingGlass.barInset` leaves it: play or pause, its levels filled as far as it has played, where
/// a touch moves the playing to, the time played and its length, and a button that ends it.
struct PlaybackBar: View {
  let recordings: Recordings
  let id: UUID
  let width: CGFloat
  @State private var info: RecordingInfo?
  /// Counts the moves made by touch, which draw the bar again while it is paused.
  @State private var moved = 0
  @Environment(\.colorScheme) private var colorScheme
  @EnvironmentTypeScale private var scale

  var body: some View {
    let playback = recordings.playback
    TimelineView(.animation(minimumInterval: 1 / 30, paused: !playback.isPlaying)) { _ in
      let position = playback.position(in: id) ?? 0
      let duration = info?.duration ?? 0
      HStack(spacing: 4) {
        Button {
          playback.toggle(id, in: recordings.store.sound(of: id))
        } label: {
          Image(systemName: playback.isPlaying ? "pause.fill" : "play.fill")
            .font(.system(size: 20))
            .frame(width: 48, height: 48)
            .contentShape(.rect)
        }
        .accessibilityLabel(playback.isPlaying ? "録音を一時停止" : "録音を再生")
        levels(played: duration > 0 ? min(position / duration, 1) : 0, duration: duration)
        time(position, of: duration)
          .padding(.leading, 8)
        Button {
          playback.stop()
        } label: {
          Image(systemName: "xmark")
            .font(.system(size: 15, weight: .semibold))
            .frame(width: 44, height: 48)
            .contentShape(.rect)
        }
        .accessibilityLabel("再生を終える")
      }
      .buttonStyle(.plain)
      .foregroundStyle(Color.palette(\.label))
      .padding(.horizontal, 6)
      .frame(height: 56)
      .glassEffect(.regular, in: .capsule)
      .id(moved)
    }
    .padding(
      .horizontal,
      FloatingGlass.sidePadding(width: width, scale: scale)
        + FloatingGlass.barInset(width: width, scale: scale)
    )
    .task(id: id) { info = await recordings.store.info(id) }
  }

  private func levels(played: Double, duration: TimeInterval) -> some View {
    GeometryReader { proxy in
      let levels = info?.levels ?? []
      Canvas { context, size in
        guard !levels.isEmpty else { return }
        // Thin bars at one pitch, however many levels were kept.
        let count = max(1, Int(size.width / 5))
        let step = size.width / CGFloat(count)
        for index in 0..<count {
          let at = (Double(index) + 0.5) / Double(count)
          let level = levels[min(levels.count - 1, Int(at * Double(levels.count)))]
          let height = max(3, CGFloat(level) * size.height)
          let bar = CGRect(
            x: CGFloat(index) * step + (step - 2.5) / 2, y: (size.height - height) / 2,
            width: 2.5, height: height)
          context.fill(
            Capsule().path(in: bar),
            with: .color(.palette(\.label).opacity(at <= played ? 1 : 0.28)))
        }
      }
      .contentShape(.rect)
      .gesture(
        DragGesture(minimumDistance: 0).onChanged { touch in
          guard duration > 0, proxy.size.width > 0 else { return }
          recordings.playback.seek(to: duration * touch.location.x / proxy.size.width)
          moved += 1
        })
    }
    .frame(height: 30)
    .accessibilityHidden(true)
  }

  private func time(_ position: TimeInterval, of duration: TimeInterval) -> Text {
    let text = Text(verbatim: "\(position.clock) / \(duration.clock)")
    guard let font = CountFont.digits(size: 13, heavier: colorScheme == .dark) else {
      return text.font(.system(size: 13).monospacedDigit())
    }
    return text.font(font)
  }
}
