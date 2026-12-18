import SwiftUI

/// A `Form` in the palette's grouped colors.
struct PaletteForm<Content: View>: View {
  @ViewBuilder let content: Content

  var body: some View {
    Form {
      Group { content }.groupedRows()
    }
    .groupedBackground()
  }
}

/// A `List` in the palette's grouped colors.
struct PaletteList<Content: View>: View {
  @ViewBuilder let content: Content

  var body: some View {
    List {
      Group { content }.groupedRows()
    }
    .groupedBackground()
  }
}

extension View {
  /// Shows this grouped list over the palette's grouped background.
  func groupedBackground() -> some View {
    scrollContentBackground(.hidden).background(Color.palette(\.groupedBackground))
  }

  /// Shows these rows of a grouped list in the palette's row color.
  func groupedRows() -> some View {
    listRowBackground(Color.palette(\.groupedRow))
  }
}
