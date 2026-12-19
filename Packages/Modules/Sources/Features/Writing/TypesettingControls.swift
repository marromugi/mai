import SwiftUI
internal import Typesetting

/// The typesetting bar's content, on the glass the typesetting button grows into: the size, the
/// line height and the tracking of the environment's body setting, the line height as it is drawn,
/// the size as `drawnSize` reads while there is one, and the one `moving` names filled in; a menu that opens the gestures sheet; and a filled check
/// that calls `close`. A double tap on a value calls `reset` with it.
struct TypesettingControls: View {
  let moving: BodyAdjustment?
  var drawnSize: String?
  var reset: (BodyAdjustment) -> Void = { _ in }
  let close: () -> Void
  @State private var showingGestures = false
  @Environment(\.bodySetting) private var setting
  @Environment(\.drawnLineHeight) private var drawnLineHeight
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    HStack(spacing: 4) {
      ValueCell(
        label: "サイズ", value: drawnSize ?? setting.shown(.base), filled: moving == .base,
        whole: drawnSize != nil
      ) { reset(.base) }
      ValueCell(
        label: "行送り", value: setting.shown(.lineHeight, drawnLineHeight: drawnLineHeight),
        filled: moving == .lineHeight
      ) { reset(.lineHeight) }
      ValueCell(label: "字間", value: setting.shown(.tracking), filled: moving == .tracking) {
        reset(.tracking)
      }
      Menu {
        Button("ジェスチャーの説明", systemImage: "hand.draw") { showingGestures = true }
      } label: {
        Image(systemName: "ellipsis")
          .font(.body.weight(.semibold))
          .foregroundStyle(Color.palette(\.label))
          .frame(width: 44, height: Self.side)
          .contentShape(.rect)
      }
      .accessibilityLabel("組版のメニュー")
      Button(action: close) {
        Image(systemName: "checkmark")
          .font(.body.weight(.bold))
          .foregroundStyle(Color.palette(\.background))
          .frame(width: Self.side, height: Self.side)
          .background(Color.palette(\.label), in: .circle)
      }
      .buttonStyle(.plain)
      .accessibilityLabel("組版の調整を終える")
    }
    .padding(8)
    .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: moving)
    .sheet(isPresented: $showingGestures) {
      TypesettingGestures()
    }
  }

  private static let side: CGFloat = 48
}

/// One value of the bar: its name small over it. Filled, it lies larger on a dark capsule. `whole`,
/// it takes its value's whole width where the other cells leave room for it, clear of the
/// capsule's round ends, and they share what is left. A double tap anywhere on it calls `reset`.
private struct ValueCell: View {
  let label: LocalizedStringKey
  let value: String
  let filled: Bool
  var whole = false
  let reset: () -> Void

  var body: some View {
    VStack(spacing: 1) {
      Text(label)
        .font(.caption2)
        .opacity(0.7)
      Text(value)
        .font((filled ? Font.subheadline : Font.footnote).weight(.bold).monospacedDigit())
        .contentTransition(.numericText())
    }
    .lineLimit(1)
    .minimumScaleFactor(0.6)
    .foregroundStyle(filled ? Color.palette(\.background) : Color.palette(\.label))
    // Room for the capsule's round ends.
    .padding(.horizontal, whole ? 8 : 0)
    .frame(maxWidth: whole ? nil : .infinity, minHeight: 48)
    .background {
      Capsule().fill(Color.palette(\.label)).opacity(filled ? 1 : 0)
    }
    .layoutPriority(whole ? 1 : 0)
    .contentShape(.rect)
    .onTapGesture(count: 2, perform: reset)
    .accessibilityElement(children: .combine)
    .accessibilityAction(named: "既定に戻す", reset)
  }
}

/// The sheet that says how each typesetting gesture changes the body, with its icon. It scrolls,
/// and opens to the full height, where large text makes it longer than half the screen.
struct TypesettingGestures: View {
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 24) {
        Text("組版のジェスチャー")
          .font(.headline)
          .accessibilityAddTraits(.isHeader)
        GestureRow(
          icon: "gesture-drag-base", name: "上下にドラッグ",
          effect: "文字の大きさを変えます。上で大きく、下で小さくなります。")
        GestureRow(
          icon: "gesture-pinch-line-height", name: "縦にピンチ",
          effect: "行間を変えます。広げると開き、つまむと詰まります。")
        GestureRow(
          icon: "gesture-pinch-tracking", name: "横にピンチ",
          effect: "字間を変えます。広げると開き、つまむと詰まります。")
      }
      .padding(24)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .presentationDetents([.medium, .large])
    .presentationDragIndicator(.visible)
  }
}

private struct GestureRow: View {
  let icon: String
  let name: LocalizedStringKey
  let effect: LocalizedStringKey

  var body: some View {
    HStack(alignment: .top, spacing: 16) {
      Image(icon, bundle: .module)
        .foregroundStyle(.primary)
        .frame(width: 44, height: 44)
        .background(Color.palette(\.surface), in: .circle)
        .accessibilityHidden(true)
      VStack(alignment: .leading, spacing: 4) {
        Text(name)
          .font(.subheadline.weight(.semibold))
        Text(effect)
          .font(.subheadline)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .accessibilityElement(children: .combine)
  }
}

/// The page's outline in the typesetting mode: its sides and bottom, the bottom `lift` above the
/// frame's and its corners rounded by `cornerRadius`. The top runs a whole height above the frame,
/// so the page also covers the status bar.
struct PageShape: Shape {
  var cornerRadius: CGFloat
  var lift: CGFloat

  var animatableData: AnimatablePair<CGFloat, CGFloat> {
    get { AnimatablePair(cornerRadius, lift) }
    set { (cornerRadius, lift) = (newValue.first, newValue.second) }
  }

  nonisolated func path(in rect: CGRect) -> Path {
    let page = CGRect(
      x: rect.minX, y: rect.minY - rect.height, width: rect.width, height: rect.height * 2 - lift)
    return UnevenRoundedRectangle(
      bottomLeadingRadius: cornerRadius, bottomTrailingRadius: cornerRadius, style: .continuous
    ).path(in: page)
  }
}

#Preview("Bar") {
  TypesettingControls(moving: .lineHeight, close: {})
    .glassEffect(.regular, in: .capsule)
    .padding()
    .background(Color.palette(\.surface))
}

#Preview("Gestures") {
  Text("").sheet(isPresented: .constant(true)) {
    TypesettingGestures()
  }
}
