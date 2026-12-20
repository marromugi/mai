import SwiftUI

/// The half sheet a recording is made on: it starts recording as it opens, and shows how long it
/// has run over a wave that moves with its voice. 「完了」 keeps it, and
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
        .background {
          if showsWave {
            VoiceWave(level: level)
              .animation(.easeOut(duration: 0.3), value: level)
              .ignoresSafeArea()
          }
        }
        .navigationTitle("録音")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button("キャンセル", systemImage: "xmark") {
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
            Button("完了", systemImage: "checkmark") { Task { await session.finish() } }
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
      VStack {
        Text(verbatim: session.duration.clock)
          .font(.system(size: 40, weight: .medium).monospacedDigit())
          .accessibilityLabel("録音時間")
          .accessibilityValue(Text(verbatim: session.duration.clock))
          .padding(.top, 24)
        Spacer()
      }
    }
  }

  private var showsWave: Bool {
    switch session.phase {
    case .asking, .recording, .keeping, .closed: true
    case .denied, .unstarted, .unkept: false
    }
  }

  /// How loud the voice is now, from 0 to 1 of the loudest so far.
  private var level: Double {
    Double(session.levels.evenedAsHeard().last ?? 0)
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
