import SwiftUI
internal import Typesetting

/// A wide screen: `page` always there, and while `listOpen` the list of `rows` over its leading
/// side, as a panel from under the page's leading button down to its bottom row, the row of the
/// writing `open` marked. The page is handed the button that opens the list, or closes it while it
/// is open. A tap outside the panel closes it too; the page is not dimmed, and takes no touches
/// until the list is closed. A tap on a row calls `choose` with it, on the panel's new writing
/// button `create`, and on its settings button `openSettings`; whoever places the screen closes
/// the list then, if it is to close.
struct WideScreen<Page: View>: View {
  let rows: [WritingRow]
  let open: WritingRow.ID?
  @Binding var listOpen: Bool
  let choose: (WritingRow) -> Void
  let create: () -> Void
  let openSettings: () -> Void
  @ViewBuilder let page: (LeadingButton) -> Page
  @State private var bottomRowHeight: CGFloat = 0
  @EnvironmentTypeScale private var scale

  var body: some View {
    page(leading)
      .onPreferenceChange(BottomRowHeight.self) { bottomRowHeight = $0 }
      .accessibilityHidden(listOpen)
      .overlay {
        if listOpen {
          Color.clear
            .contentShape(.rect)
            .onTapGesture { listOpen = false }
            .ignoresSafeArea()
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(LeadingButton.Kind.closeList.label)
        }
      }
      .overlay {
        // Inside the safe area, the keyboard's too: the panel ends above the keyboard.
        GeometryReader { proxy in
          if listOpen {
            let side = FloatingGlass.sidePadding(width: proxy.size.width, scale: scale)
            WritingListView(
              rows: rows, placement: .panel(open: open), open: choose, create: create,
              openSettings: openSettings
            )
            .frame(width: min(Self.panelWidth, proxy.size.width - side * 2))
            .padding(.leading, side)
            .padding(.top, WritingPage.unscaledTop + scale.space(.xs))
            .padding(.bottom, bottomRowHeight + scale.space(.xs))
            .transition(.opacity)
          }
        }
      }
  }

  private var leading: LeadingButton {
    LeadingButton(kind: listOpen ? .closeList : .openList) {
      if !listOpen { Self.closeKeyboard() }
      listOpen.toggle()
    }
  }

  /// The list takes the screen's attention: what is typed meanwhile wouldn't be watched.
  private static func closeKeyboard() {
    UIApplication.shared.sendAction(
      #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
  }

  static var panelWidth: CGFloat { 320 }
}

/// How high the writing page's bottom row stands above the bottom safe area.
struct BottomRowHeight: PreferenceKey {
  static let defaultValue: CGFloat = 0

  static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
    value = max(value, nextValue())
  }
}
