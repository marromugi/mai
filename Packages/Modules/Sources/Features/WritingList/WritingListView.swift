import SwiftUI
internal import Typesetting

/// The writings whose titles hold what is typed in the search field, in the order last chosen,
/// newest first until one is. The search field, the button that chooses the order, and the
/// settings button sit in a bar across the top, and a button that starts a writing floats over the
/// bottom trailing corner.
public struct WritingListView: View {
  private let rows: [WritingRow]
  private let now: Date
  private let open: (WritingRow) -> Void
  private let create: () -> Void
  private let openSettings: () -> Void
  @AppStorage("writingListOrder") private var order = WritingListOrder.newestFirst
  @State private var query = ""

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
      let shown = rows.matching(query)
      ScrollView {
        WritingListPage(rows: shown, now: now, order: order, width: proxy.size.width, open: open)
      }
      // So the last row can scroll out from under the button.
      .contentMargins(.bottom, NewWritingButton.side, for: .scrollContent)
      .scrollDismissesKeyboard(.immediately)
      .overlay {
        if shown.isEmpty && !rows.isEmpty {
          ContentUnavailableView.search(text: query)
        }
      }
      .safeAreaBar(edge: .top) {
        TopBar(
          width: proxy.size.width, query: $query, order: $order, openSettings: openSettings)
      }
      .overlay(alignment: .bottomTrailing) {
        NewWritingButton(
          width: proxy.size.width, safeArea: proxy.safeAreaInsets.bottom, create: create)
      }
    }
    .toolbar(.hidden, for: .navigationBar)
  }
}

/// A glass search field, then a round glass button that chooses `order`, then a round glass
/// settings button, 12 points apart, the row as far in from the screen's edges as the new writing
/// button.
private struct TopBar: View {
  let width: CGFloat
  @Binding var query: String
  @Binding var order: WritingListOrder
  let openSettings: () -> Void
  @EnvironmentTypeScale private var scale

  var body: some View {
    let side = TextButtonStyle.minimumSide
    HStack(spacing: 12) {
      HStack(spacing: scale.space(.xs)) {
        Image(systemName: "magnifyingglass")
          .foregroundStyle(.secondary)
        TextField("検索", text: $query)
          .submitLabel(.search)
          .autocorrectionDisabled()
        if !query.isEmpty {
          Button("消去", systemImage: "xmark.circle.fill") { query = "" }
            .labelStyle(.iconOnly)
            .foregroundStyle(.secondary)
            .buttonStyle(.plain)
        }
      }
      .padding(.horizontal, scale.space(.s))
      .frame(height: side)
      .glassEffect(.regular.interactive(), in: .capsule)
      OrderMenu(order: $order)
      Button(action: openSettings) {
        Image(systemName: "gearshape")
          .font(.title3.weight(.medium))
          .frame(width: side, height: side)
          .contentShape(.circle)
      }
      .buttonStyle(.plain)
      .glassEffect(.regular.interactive(), in: .circle)
      .accessibilityLabel("設定")
    }
    .padding(.horizontal, FloatingGlass.sidePadding(width: width, scale: scale))
    .padding(.vertical, scale.space(.xs))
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

/// The list in `order`, laid out across a screen `width` wide: text on the type area's margins,
/// rules past them.
struct WritingListPage: View {
  let rows: [WritingRow]
  let now: Date
  let order: WritingListOrder
  let width: CGFloat
  var open: (WritingRow) -> Void = { _ in }
  @EnvironmentTypeScale private var scale

  var body: some View {
    let area = scale.typeArea(width: width)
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
    .frame(width: area.lineLength, alignment: .leading)
    .padding(.horizontal, area.margin)
    .padding(.top, scale.space(.s))
  }
}

/// A round glass button showing the chosen order's icon, opening a menu of every order with the
/// chosen one checked.
private struct OrderMenu: View {
  @Binding var order: WritingListOrder

  var body: some View {
    let side = TextButtonStyle.minimumSide
    Menu {
      Picker("並べ替え", selection: $order) {
        ForEach(WritingListOrder.allCases) { Text(LocalizedStringKey($0.title)) }
      }
    } label: {
      Image(order.icon, bundle: .module)
        .resizable()
        .frame(width: 24, height: 24)
        .foregroundStyle(.primary)
        .frame(width: side, height: side)
        .contentShape(.circle)
    }
    .buttonStyle(.plain)
    .glassEffect(.regular.interactive(), in: .circle)
    .accessibilityLabel("並べ替え")
    .accessibilityValue(LocalizedStringKey(order.title))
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
