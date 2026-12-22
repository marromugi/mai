import SwiftUI
internal import Typesetting

/// Where the list is placed.
nonisolated public enum WritingListPlacement: Hashable, Sendable {
  /// Over the whole screen, on the page's gradient.
  case page
  /// In the frame its placer gives it, on rounded glass, over the page of the writing `open`.
  case panel(open: WritingRow.ID?)

  /// The writing whose page the list is placed over.
  var openWriting: WritingRow.ID? {
    switch self {
    case .page: nil
    case .panel(let open): open
    }
  }

  /// The room beside the rows of a list `width` wide: the type area's margin on the page, and in
  /// the panel as much as its bar's buttons keep.
  @MainActor func rowMargin(width: CGFloat, scale: TypeScale) -> CGFloat {
    switch self {
    case .page: scale.typeArea(width: width).margin
    case .panel: FloatingGlass.sidePadding(width: width, scale: scale)
    }
  }

  /// How many lines a row's title may take: as many as it needs on the page, one in the panel.
  var titleLineLimit: Int? {
    switch self {
    case .page: nil
    case .panel: 1
    }
  }
}

/// The writings whose titles hold what is typed in the search field, in the order last chosen,
/// newest first until one is. The search field, the button that chooses the order, and the
/// settings button sit in a bar across the top, and a button that starts a writing floats over the
/// bottom trailing corner. It is drawn as its placement says.
public struct WritingListView: View {
  private let rows: [WritingRow]
  private let placement: WritingListPlacement
  private let open: (WritingRow) -> Void
  private let create: () -> Void
  private let openSettings: () -> Void
  @AppStorage("writingListOrder") private var order = WritingListOrder.newestFirst
  @State private var query = ""

  /// `open` is called with the row tapped, `create` when the new writing button is, and
  /// `openSettings` when the settings button is.
  public init(
    rows: [WritingRow], placement: WritingListPlacement = .page,
    open: @escaping (WritingRow) -> Void,
    create: @escaping () -> Void = {}, openSettings: @escaping () -> Void
  ) {
    self.rows = rows
    self.placement = placement
    self.open = open
    self.create = create
    self.openSettings = openSettings
  }

  public var body: some View {
    GeometryReader { proxy in
      let shown = rows.matching(query)
      ScrollView {
        WritingListPage(
          rows: shown, order: order, width: proxy.size.width, placement: placement, open: open)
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
          width: proxy.size.width,
          // A panel's bottom edge is its own, wherever on the screen it is placed.
          safeArea: placement == .page ? proxy.safeAreaInsets.bottom : 0, create: create)
      }
    }
    .modifier(Backdrop(placement: placement))
  }
}

/// What the list is drawn on: the page's grained gradient out to the screen's edges, with the
/// navigation bar hidden, or glass with rounded corners that cut off what reaches past them.
private struct Backdrop: ViewModifier {
  let placement: WritingListPlacement

  func body(content: Content) -> some View {
    switch placement {
    case .page:
      content
        .background {
          GrainedGradient(
            base: \.background, highlight: \.surface, strength: 0.15, grain: 0.7, drifts: true
          )
          .ignoresSafeArea()
        }
        .toolbar(.hidden, for: .navigationBar)
    case .panel:
      content
        .clipShape(Self.panel)
        // Behind the list, not around it: glass sets what it holds in its own colours.
        .background { Color.clear.glassEffect(.regular, in: Self.panel) }
    }
  }

  private static let panel = RoundedRectangle(cornerRadius: 28)
}

/// A glass search field, then a round glass button that chooses `order`, then a round glass
/// settings button, 12 points apart, the row as far in from the list's edges as the new writing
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

/// A round glass button with a pencil at the trailing edge, above a bottom safe area `safeArea`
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

/// The list in `order`, laid out across a screen or panel `width` wide, its rows as far in as
/// `placement` says. The row of the writing `placement` is over is set in bold and marked
/// selected.
struct WritingListPage: View {
  let rows: [WritingRow]
  let order: WritingListOrder
  let width: CGFloat
  var placement = WritingListPlacement.page
  var open: (WritingRow) -> Void = { _ in }
  @EnvironmentTypeScale private var scale
  @Environment(\.fontFamilies) private var families
  @Environment(\.colorScheme) private var colorScheme

  var body: some View {
    let margin = placement.rowMargin(width: width, scale: scale)
    let rule = Color.palette(\.label).opacity(0.2).frame(height: 1)
    table(rule: rule)
      .frame(width: width - margin * 2, alignment: .leading)
      .padding(.horizontal, margin)
      .padding(.top, scale.space(.s))
  }

  private func table(rule: some View) -> some View {
    // Lazy: a row is laid out once it comes near the screen.
    LazyVStack(alignment: .leading, spacing: 0) {
      ForEach(rows.sorted(order)) { row in
        Button {
          open(row)
        } label: {
          HStack(alignment: .firstTextBaseline, spacing: scale.chars(1, of: .listTitle)) {
            title(of: row)
              .textStyle(.listTitle)
              .lineLimit(placement.titleLineLimit)
              .frame(maxWidth: .infinity, alignment: .leading)
            count(of: row)
              .tracking(1)
              .textStyle(.meta)
              .monospacedDigit()
              .foregroundStyle(Color.palette(\.label).opacity(colorScheme == .dark ? 0.7 : 0.55))
              .accessibilityLabel("\(row.characterCount)字")
          }
          .padding(.vertical, scale.space(.m))
          .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(row.id == placement.openWriting ? .isSelected : [])
        rule
      }
    }
  }

  /// The row's character count, as a bare number.
  private func count(of row: WritingRow) -> Text {
    let size = scale.font(.meta, in: families).pointSize
    let digits = Text(verbatim: row.characterCount.formatted())
    guard let font = CountFont.digits(size: size, heavier: colorScheme == .dark) else {
      return digits
    }
    return digits.font(font)
  }

  /// The row's title, in the bold face when its writing is the open one.
  private func title(of row: WritingRow) -> Text {
    var title = AttributedString(row.title.isEmpty ? "無題" : row.title)
    title.foregroundColor = row.title.isEmpty ? .secondary : .primary
    title.languageIdentifier = AttributedString.bodyLanguage
    let font =
      row.id == placement.openWriting
      ? scale.font(.listTitle, in: families) : scale.mediumFont(.listTitle, in: families)
    return Text(title).font(Font(font))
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

#Preview {
  WritingListView(
    rows: WritingRow.samples(now: .now, calendar: .current), open: { _ in }, openSettings: {})
}
