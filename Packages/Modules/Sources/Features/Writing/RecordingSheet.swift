import SwiftUI
internal import Typesetting

/// The half sheet a recording is made on: it starts recording as it opens, and shows how long it
/// has run over a letter its voice writes. 「完了」 keeps it, and
/// 「キャンセル」 asks before throwing it away. Leaving the app keeps it, as 「完了」 does. It closes
/// when the session does.
struct RecordingSheet: View {
  let session: RecordingSession
  let close: () -> Void
  @State private var confirmingDiscard = false
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.openURL) private var openURL

  var body: some View {
    NavigationStack {
      content
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
        .navigationTitle("録音")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button("キャンセル") {
              if hasSound { confirmingDiscard = true } else { discard() }
            }
            .confirmationDialog(
              "録音を破棄しますか？", isPresented: $confirmingDiscard, titleVisibility: .visible
            ) {
              Button("破棄", role: .destructive, action: discard)
              Button("録音に戻る", role: .cancel) {}
            }
          }
          ToolbarItem(placement: .confirmationAction) {
            Button("完了") { Task { await session.finish() } }
              .disabled(!isRecording)
          }
        }
    }
    .presentationDetents([.medium])
    .interactiveDismissDisabled(hasSound)
    .task { await session.run() }
    .onChange(of: scenePhase) { _, phase in
      guard phase == .background, isRecording else { return }
      Task { await session.finish() }
    }
    .onChange(of: isClosed) { _, closed in
      if closed { close() }
    }
  }

  @ViewBuilder private var content: some View {
    switch session.phase {
    case .asking:
      Color.clear
    case .denied:
      ContentUnavailableView {
        Label("マイクを使えません", systemImage: "mic.slash")
      } description: {
        Text("録音するには、設定でマイクを許可してください。")
      } actions: {
        Button("設定を開く") {
          if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
        }
      }
    case .unstarted:
      ContentUnavailableView(
        "録音を始められませんでした", systemImage: "mic.slash",
        description: Text("通話などでマイクが使われていないか確かめて、もう一度試してください。"))
    case .unkept(let unkept):
      ContentUnavailableView {
        Label("保存できませんでした", systemImage: "exclamationmark.triangle")
      } description: {
        Text(verbatim: unkept.localizedDescription)
      } actions: {
        Button("もう一度保存") { Task { await session.finish() } }
      }
    case .recording, .keeping, .closed:
      RecordingMeter(id: session.id, levels: session.levels, duration: session.duration)
    }
  }

  private func discard() {
    session.discard()
  }

  private var isRecording: Bool {
    if case .recording = session.phase { true } else { false }
  }

  private var isClosed: Bool {
    if case .closed = session.phase { true } else { false }
  }

  /// Whether closing would lose sound recorded.
  private var hasSound: Bool {
    switch session.phase {
    case .recording, .keeping, .unkept: true
    case .asking, .denied, .unstarted, .closed: false
    }
  }
}

/// How long the recording with `id` has run, over the letter its voice is writing.
struct RecordingMeter: View {
  let id: UUID
  /// One each `RecordingSession.interval`.
  let levels: [Float]
  let duration: TimeInterval
  @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 40

  var body: some View {
    VStack(spacing: 24) {
      Text(verbatim: duration.clock)
        .font(.system(size: size, weight: .medium).monospacedDigit())
        .minimumScaleFactor(0.5)
        .lineLimit(1)
        .accessibilityLabel("録音時間")
        .accessibilityValue(Text(verbatim: duration.clock))
      let levels = levels.evenedAsHeard()
      Canvas { context, canvas in
        let page = LetterPage(size: canvas, loop: Self.loop(of: levels.count - 1))
        let letter = VoiceLetter(id: id)
        func level(_ loop: Double) -> Double { levels.level(at: Self.position(of: loop)) }
        for (line, opacity) in page.lines {
          context.draw(letter.strokes(line, to: page.loop, level: level), opacity: opacity)
        }
        guard let line = page.lines.last?.line else { return }
        let loud = level(page.loop)
        let pen = letter.point(page.loop, in: line, level: loud)
        let radius = 1.2 + loud * 1.4
        context.fill(
          Path(ellipseIn: CGRect(origin: pen, size: .zero).insetBy(dx: -radius, dy: -radius)),
          with: .color(Color.palette(\.label)))
      }
      .frame(height: 150)
      .accessibilityHidden(true)
    }
  }

  /// How many seconds the pen takes for a loop.
  private static let pace = 0.14
  private static let interval = RecordingSession.interval / .seconds(1)

  /// The loop the pen is at for the level at `index`.
  private static func loop(of index: Int) -> Double { Double(max(index, 0)) * interval / pace }

  /// Where among the levels `loop` is.
  private static func position(of loop: Double) -> Double { loop * pace / interval }
}

/// Where the lines of a letter lie in `size` with the pen at `loop`: once the last has no room left,
/// the first fades away, and then the others move up by one.
nonisolated struct LetterPage {
  let size: CGSize
  let loop: Double

  private static let rows = 4
  /// How wide a loop of the pen is.
  private static let advance: CGFloat = 16.5
  /// How much of a line, at its end, the first fades and the others move up over.
  private static let turn = 0.2

  /// The lines seen, the one being written last.
  var lines: [(line: VoiceLetter.Line, opacity: Double)] {
    let loops = Int(size.width / Self.advance)
    guard loops > 0, size.height > 0 else { return [] }
    let written = loop / Double(loops)
    let current = Int(written.rounded(.down))
    let full = current >= Self.rows - 1
    let turned = full ? max((written - Double(current) - 1) / Self.turn + 1, 0) : 0
    let faded = min(turned * 2, 1)
    let moved = max(turned * 2 - 1, 0)
    let up = Double(max(current - Self.rows + 1, 0)) + moved * moved * (3 - 2 * moved)
    let pitch = size.height / Double(Self.rows)
    let first = max(current - Self.rows + 1, 0)
    return (first...current).map { index in
      let rect = CGRect(
        x: 0, y: (Double(index) - up) * pitch, width: size.width, height: pitch)
      return (
        VoiceLetter.Line(rect: rect, loops: loops, start: index * loops),
        index == first ? 1 - faded : 1
      )
    }
  }
}
