import SwiftUI

/// Every color theme, iOS's own first, then the dark ones and the light ones, each with a sample
/// of its colors; the chosen one is checked, and tapping another shows the app in it at once.
struct ColorThemeView: View {
  @Binding var theme: ColorTheme
  @Environment(\.colorScheme) private var colorScheme

  var body: some View {
    PaletteList {
      section("標準", ColorTheme.standard)
      section("ダーク", ColorTheme.darkThemes)
      section("ライト", ColorTheme.lightThemes)
    }
    .navigationTitle("カラーテーマ")
  }

  private func section(_ title: LocalizedStringKey, _ themes: [ColorTheme]) -> some View {
    Section(title) {
      ForEach(themes) { choice in
        Button {
          theme = choice
        } label: {
          HStack(spacing: 12) {
            ColorThemeSample(palette: choice.palette)
              .environment(\.colorScheme, choice.colorScheme ?? colorScheme)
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
        .fill(palette.accent.map(Color.init(uiColor:)) ?? Color.accentColor)
        .frame(width: 7, height: 7)
    }
    .frame(width: 48, height: 32)
    .background(Color(uiColor: palette.background), in: .rect(cornerRadius: 8))
    .overlay {
      RoundedRectangle(cornerRadius: 8).strokeBorder(Color(uiColor: palette.surface), lineWidth: 2)
    }
    .accessibilityHidden(true)
  }
}

#Preview {
  @Previewable @State var theme = ColorTheme.tokyoNight
  NavigationStack {
    ColorThemeView(theme: $theme)
  }
  .colorTheme(theme)
}
