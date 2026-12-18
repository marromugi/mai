import SwiftUI

/// Every color theme, iOS's own first, then the dark ones and the light ones, each with a sample
/// of its colors; the chosen one is checked, and tapping another shows the app in it at once.
struct ColorThemeView: View {
  @Binding var theme: ColorTheme

  var body: some View {
    PaletteList {
      section("標準", ColorTheme.standard)
      section("ダーク", ColorTheme.darkThemes)
      section("ライト", ColorTheme.lightThemes)
    }
    .navigationTitle("カラーテーマ")
  }

  /// `theme`'s colors at a glance; the theme that follows the device shows light and dark, half
  /// each.
  @ViewBuilder
  private func sample(of theme: ColorTheme) -> some View {
    if let colorScheme = theme.colorScheme {
      ColorThemeSample(palette: theme.palette).environment(\.colorScheme, colorScheme)
    } else {
      ColorThemeSample(palette: theme.palette)
        .environment(\.colorScheme, .light)
        .overlay {
          ColorThemeSample(palette: theme.palette)
            .environment(\.colorScheme, .dark)
            .mask(alignment: .trailing) { Rectangle().frame(width: ColorThemeSample.width / 2) }
        }
    }
  }

  private func section(_ title: LocalizedStringKey, _ themes: [ColorTheme]) -> some View {
    Section(title) {
      ForEach(themes) { choice in
        Button {
          theme = choice
        } label: {
          HStack(spacing: 12) {
            sample(of: choice)
            Text(verbatim: choice.title)
            Spacer()
            if choice == theme {
              Image(systemName: "checkmark")
                .fontWeight(.semibold)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            }
          }
          .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(choice == theme ? .isSelected : [])
      }
    }
  }
}

/// A palette at a glance: its page with a line of its text and a dot of its accent, on its
/// surface.
private struct ColorThemeSample: View {
  let palette: Palette

  var body: some View {
    HStack(spacing: 4) {
      Text(verbatim: "Aa")
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(Color(uiColor: palette.label))
      Circle()
        .fill(Color(uiColor: palette.accent ?? .systemBlue))
        .frame(width: 7, height: 7)
    }
    .frame(width: Self.width, height: 32)
    .background(Color(uiColor: palette.background), in: .rect(cornerRadius: 8))
    .overlay {
      RoundedRectangle(cornerRadius: 8).strokeBorder(Color(uiColor: palette.surface), lineWidth: 2)
    }
    .accessibilityHidden(true)
  }

  static let width: CGFloat = 48
}

#Preview {
  @Previewable @State var theme = ColorTheme.tokyoNight
  NavigationStack {
    ColorThemeView(theme: $theme)
  }
  .colorTheme(theme)
}
