import SwiftUI
internal import Typesetting

/// The writings in the order last chosen, newest first until one is, with the settings button in
/// the navigation bar and a button that starts a writing floating over the bottom trailing corner.
public struct WritingListView: View {
  private let rows: [WritingRow]
  private let now: Date
  private let open: (WritingRow) -> Void
  private let create: () -> Void
  private let openSettings: () -> Void
  @AppStorage("writingListOrder") private var order = WritingListOrder.newestFirst

  /// Each row says how long before `now` it was updated. `open` is called with the row tapped,
  /// `create` when the new writing button is, and `openSettings` when the settings button is.
  public init(
    rows: [WritingRow], now: Date, open: @escaping (WritingRow) -> Void,
    create: @escaping () -> Void = {}, openSettings: @escaping () -> Void
  ) {
    self.rows = rows
    self.now = now
    self.open = open
    self.create = create
    self.openSettings = openSettings
  }

  public var body: some View {
    GeometryReader { proxy in
      ScrollView {
        WritingListPage(rows: rows, now: now, order: $order, width: proxy.size.width, open: open)
      }
      // So the last row can scroll out from under the button.
      .contentMargins(.bottom, NewWritingButton.side, for: .scrollContent)
      .overlay(alignment: .bottomTrailing) {
        NewWritingButton(
          width: proxy.size.width, safeArea: proxy.safeAreaInsets.bottom, create: create)
      }
    }
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement: .topBarTrailing) {
        Button("設定", systemImage: "gearshape", action: openSettings)
      }
    }
  }
}

/// A round glass button with a pencil at the trailing margin, above a bottom safe area `safeArea`
/// high.
private struct NewWritingButton: View {
  let width: CGFloat
  let safeArea: CGFloat
  let create: () -> Void
  @EnvironmentTypeScale private var scale

  var body: some View {
    Button(action: create) {
      Image(systemName: "square.and.pencil")
        .font(.title3.weight(.medium))
        .frame(width: Self.side, height: Self.side)
        .contentShape(.circle)
    }
    .buttonStyle(.plain)
    .glassEffect(.regular.interactive(), in: .circle)
    .accessibilityLabel("新しい文書")
    .padding(.trailing, FloatingGlass.sidePadding(width: width, scale: scale))
    .padding(.bottom, FloatingGlass.bottomPadding(safeArea: safeArea, scale: scale))
  }

  static let side: CGFloat = 56
}

/// The list laid out across a screen `width` wide: text on the type area's margins, rules past them,
/// under the control that chooses `order`.
struct WritingListPage: View {
  let rows: [WritingRow]
  let now: Date
  @Binding var order: WritingListOrder
  let width: CGFloat
  var open: (WritingRow) -> Void = { _ in }
  @EnvironmentTypeScale private var scale

  var body: some View {
    let area = scale.typeArea(width: width)
    VStack(alignment: .leading, spacing: 0) {
      OrderMenu(order: $order)
      // Lazy: a row is laid out once it comes near the screen.
      LazyVStack(alignment: .leading, spacing: 0) {
        ForEach(rows.sorted(order)) { row in
          Button {
            open(row)
          } label: {
            WritingRowView(row: row, now: now)
              .padding(.vertical, scale.space(.s))
              .contentShape(.rect)
          }
          .buttonStyle(.plain)
          DottedRule()
            .padding(.horizontal, -scale.ruleOverhang)
        }
      }
    }
    .frame(width: area.lineLength, alignment: .leading)
    .padding(.horizontal, area.margin)
    .padding(.top, scale.space(.s))
  }
}

/// The chosen order, opening a menu of every order with the chosen one checked.
private struct OrderMenu: View {
  @Binding var order: WritingListOrder

  var body: some View {
    Menu {
      Picker("並べ替え", selection: $order) {
        ForEach(WritingListOrder.allCases) { Text(LocalizedStringKey($0.title)) }
      }
    } label: {
      ButtonLabel(
        LocalizedStringKey(order.title),
        trailingIcon: Image(systemName: "chevron.up.chevron.down"))
    }
    .buttonStyle(.text)
  }
}

/// A dotted rule, a step fainter in dark mode, where light on black stands out more.
private struct DottedRule: View {
  @Environment(\.colorScheme) private var colorScheme

  var body: some View {
    Line()
      .stroke(
        colorScheme == .dark ? HierarchicalShapeStyle.quaternary : .tertiary,
        style: StrokeStyle(lineWidth: 1, dash: [3, 3])
      )
      .frame(height: 1)
  }

  private struct Line: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
      Path { path in
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
      }
    }
  }
}

#Preview {
  WritingListView(
    rows: WritingRow.samples(now: .now, calendar: .current), now: .now, open: { _ in },
    openSettings: {})
}
