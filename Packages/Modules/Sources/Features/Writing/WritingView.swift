import SwiftUI
internal import Typesetting

extension EnvironmentValues {
  /// Whether a keyboard coming up is for what lies over the writing page in this subtree, not
  /// for the page: the page then stays as it is with no keyboard.
  @Entry var typingElsewhere = false
}

/// A writing's page: its title, body, and `photos` on the type area, under the `leading` button,
/// over the bottom row. The title and body are always editable, each change handed to `edit`. The row's
/// typesetting button enters the typesetting mode, and a tap or the bar's check leaves it; its camera takes a
/// photo with `camera` and hands it to `photoTaken`, and its microphone makes a recording with the
/// environment's `recordings` and puts it in the body. Where one of `others`' titles appears in the
/// body, it links to that writing, and a tap on it calls `open` with it. The body's own links open
/// their pages, and a web address pasted into it becomes one. When `startsTyping`, it opens with the
/// caret in the title and the keyboard up.
struct WritingView: View {
  let writing: Writing
  let others: [Writing]
  let open: (Writing) -> Void
  let edit: (_ change: (inout Writing) -> Void) -> Void
  let photos: [PagePhoto]
  @Binding var setting: BodySetting
  let camera: Camera
  let photoTaken: (UIImage) async -> UUID?
  let leading: LeadingButton
  var startsTyping = false
  var dayTitle: String?
  @State private var typesetting = false
  @State private var takingPhoto = false

  var body: some View {
    WritingScreen(
      writing: writing, others: others, open: open, edit: edit, photos: photos,
      setting: $setting, typesetting: $typesetting,
      takingPhoto: $takingPhoto, camera: camera, photoTaken: photoTaken, leading: leading,
      startsTyping: startsTyping, dayTitle: dayTitle)
  }
}

/// The writing's page, with its `photos`, in or out of the typesetting mode. The title and body are
/// editable and each change goes to `edit`. As the title scrolls
/// off the top, the header fades in to stand in for it. While the keyboard is up, the header slides
/// up, leaving its fade, which comes in as the back mark scrolls off, and the bottom row slides down
/// under the keyboard, fading, and a button over the page's bottom trailing corner closes it. In the mode the page stops scrolling and lifts off the desk
/// above the typesetting bar, the typesetting gestures over it step `setting`, and a tap or the
/// bar's check leaves the mode. A drag on the size draws the page larger or smaller, and sets the
/// size once on release, the page faded out while its lines break anew. A double tap on one of the bar's values sets it back to the default setting's. The bottom row's camera sets `takingPhoto`, which covers the
/// page with `camera`'s screen until it takes a photo or is cancelled. Its microphone opens the
/// recording sheet, and the recording kept goes into the body where the caret was, or at its end. A tap on a mention of one of
/// `others` in the body calls `open` with it. When `startsTyping`, it opens with the caret in the
/// title and the keyboard up. A `dayTitle` is offered as the title, as `WritingEditor` offers it.
struct WritingScreen: View {
  let writing: Writing
  let others: [Writing]
  let open: (Writing) -> Void
  let edit: (_ change: (inout Writing) -> Void) -> Void
  let photos: [PagePhoto]
  @Binding var setting: BodySetting
  @Binding var typesetting: Bool
  @Binding var takingPhoto: Bool
  let camera: Camera
  let photoTaken: (UIImage) async -> UUID?
  let leading: LeadingButton
  var startsTyping = false
  var dayTitle: String?
  @State private var titleCutOff: CGFloat = 0
  @State private var topCutOff: CGFloat = 0
  @State private var keyboardShown = false
  @State private var recording: RecordingSession?
  /// Where the photo being taken goes in the text.
  @State private var photoPlace: Int?
  @State private var editor = EditorHandle()
  /// Found once per body and set of others, not at every update: the scroll updates the screen
  /// each frame. While the body changes, found once it rests for `FoundMentions.rest`.
  @State private var found: FoundMentions?
  /// The bottom row's height, as laid out.
  @State private var rowHeight: CGFloat = 0
  /// The value a typesetting gesture is moving, while one is.
  @State private var moving: BodyAdjustment?
  /// The body's line height between steps, while a pinch moves it and it eases onto a step.
  @State private var drawnLineHeight: CGFloat?
  /// The drag on the base, from when it starts until its size is set.
  @State private var sizing: BodyDrag?
  /// Whether the page is faded out, while a drag's size is set.
  @State private var pageFaded = false
  @AppStorage(StoredBodySetting.key) private var defaultSetting = StoredBodySetting.standard
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.recordings) private var recordings
  @Environment(\.typingElsewhere) private var typingElsewhere
  @Environment(\.dynamicTypeSize) private var dynamicTypeSize

  var body: some View {
    GeometryReader { proxy in
      WritingPage(
        writing: writing, found: found, edit: edit, photos: photos,
        width: proxy.size.width, scrolls: !typesetting, editor: editor, dayTitle: dayTitle,
        leading: leading, titleCutOff: { titleCutOff = $0 }, topCutOff: { topCutOff = $0 }
      )
      // Drawn at the drag's size from the page's own top, under the status bar, keeping in place
      // the line that setting the size keeps, and the lines' starts.
      .scaleEffect(sizing?.scale ?? 1, anchor: .topLeading)
      .offset(sizing.map(shift(drawing:)) ?? .zero)
      // Scrolls under the status bar and the glass at the bottom, as the page's insets let it.
      .ignoresSafeArea(.container, edges: .vertical)
      .opacity(pageFaded ? 0 : 1)
      .environment(\.openURL, .opening(found?.mentions ?? [], with: open))
      .task(id: MentionSource(body: writing.body, others: others)) {
        if found != nil {
          do {
            try await Task.sleep(for: FoundMentions.rest)
          } catch {
            return
          }
        }
        found = FoundMentions(body: writing.body, mentions: writing.body.titleMentions(of: others))
      }
      .overlay(alignment: .bottom) {
        if !typesetting {
          EdgeFade(edge: .bottom)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .ignoresSafeArea(.container, edges: .bottom)
        }
      }
      .clipShape(pageShape(below: rowHeight + proxy.safeAreaInsets.bottom))
      .background {
        pageShape(below: rowHeight + proxy.safeAreaInsets.bottom)
          .fill(
            Color.palette(\.background)
              .shadow(.inner(color: .black.opacity(typesetting ? 0.2 : 0), radius: 10)))
      }
      .overlay(alignment: .top) {
        // Faded by the scroll, not animated: an animation running as the mode starts moves the
        // page. While the keyboard is up it is slid away and only its fade stays, under the status
        // bar, as much of it as the back mark is scrolled off, so the mark at rest is seen.
        if titleCutOff > 0 || keyboardShown {
          let usable = !keyboardShown && titleCutOff == 1
          WritingHeader(
            title: writing.title, width: proxy.size.width, away: keyboardShown, leading: leading
          )
          // Faded as one picture: the bar and the status bar's background overlap.
          .compositingGroup()
          .opacity(keyboardShown ? topCutOff : titleCutOff)
          // Taken in only once whole, so a faint bar neither closes the page nor holds a drag.
          .allowsHitTesting(usable)
          .accessibilityHidden(!usable)
          .transition(.opacity)
        }
      }
      .accessibilityHidden(typesetting)
      .overlay {
        if typesetting {
          Color.clear
            .contentShape(.rect)
            .bodySettingGestures(
              $setting, moving: $moving, lineHeight: $drawnLineHeight, sizing: $sizing,
              resize: resize
            )
            .onTapGesture(perform: leaveTypesetting)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("組版の調整を終える")
            // Gone at once on leaving, so a touch right after the tap scrolls the page.
            .transition(.identity)
        }
      }
      .safeAreaInset(edge: .bottom, spacing: 0) {
        // Kept in the mode, where its typesetting button's glass grows into the bar, at the same
        // height: the inset stays, so the scroll offset isn't clamped. Removed while the keyboard
        // is up, so its height goes to the page.
        let row = BottomRow(
          width: proxy.size.width, safeArea: proxy.safeAreaInsets.bottom,
          cameraAvailable: camera.isAvailable,
          microphoneAvailable: recordings != nil,
          takePhoto: takePhoto,
          record: record,
          adjustTypesetting: {
            closeKeyboard()
            withAnimation(reduceMotion ? nil : Self.enterMode) { typesetting = true }
          },
          typesetting: typesetting, moving: moving,
          drawnSize: sizing.map { drawnSize($0, width: proxy.size.width) },
          resetTypesetting: reset, leaveTypesetting: leaveTypesetting)
        let playing = typesetting ? nil : recordings?.playback.current
        Group {
          if typesetting || !keyboardShown {
            VStack(spacing: 10) {
              if let recordings, let playing {
                PlaybackBar(recordings: recordings, id: playing, width: proxy.size.width)
                  .transition(.move(edge: .bottom).combined(with: .opacity))
              }
              row
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
          }
        }
        .animation(reduceMotion ? nil : .snappy, value: playing)
        .onGeometryChange(for: CGFloat.self, of: \.size.height) { rowHeight = $0 }
        .preference(key: BottomRowHeight.self, value: rowHeight)
      }
      // The keyboard comes up over the page, which the editor keeps the text clear of: resized under
      // it, the page would be cut short at once, above where the keyboard is still to come.
      .ignoresSafeArea(.keyboard)
      .overlay(alignment: .bottom) {
        if keyboardShown {
          KeyboardFade()
            // Gone at once on closing, so it doesn't stay over the text the keyboard uncovers.
            .transition(.asymmetric(insertion: .opacity, removal: .identity))
        }
      }
      .overlay(alignment: .bottomTrailing) {
        if keyboardShown {
          CloseKeyboardButton(width: proxy.size.width, close: closeKeyboard)
            .transition(.opacity)
        }
      }
      .overlay(alignment: .bottomLeading) {
        if keyboardShown {
          KeyboardTools(
            width: proxy.size.width, cameraAvailable: camera.isAvailable,
            microphoneAvailable: recordings != nil, takePhoto: takePhoto, record: record
          )
          .transition(.opacity)
        }
      }
    }
    .background { GrainedGradient().ignoresSafeArea() }
    .background(Color.palette(\.surface), ignoresSafeAreaEdges: .all)
    .onReceive(keyboard(UIResponder.keyboardWillShowNotification)) { _ in
      guard !typingElsewhere else { return }
      withAnimation(.easeOut(duration: 0.2)) { keyboardShown = true }
    }
    .onReceive(keyboard(UIResponder.keyboardWillHideNotification)) { _ in
      withAnimation(.easeInOut) { keyboardShown = false }
    }
    .fullScreenCover(isPresented: $takingPhoto) {
      camera.screen(
        { photo in
          takingPhoto = false
          let place = photoPlace
          Task {
            guard let taken = await photoTaken(photo) else { return }
            editor.insertPhoto(taken, at: place)
          }
        },
        { takingPhoto = false })
    }
    .sheet(item: $recording) { session in
      RecordingSheet(session: session) { recording = nil }
        // Closed by a drag, before there is sound to lose.
        .onDisappear(perform: session.discard)
    }
    .onDisappear { recordings?.playback.stop() }
    .task {
      guard startsTyping else { return }
      // The editor is on screen a frame or so after the page appears.
      while !editor.typeTitle() {
        do {
          try await Task.sleep(for: .milliseconds(16))
        } catch {
          return
        }
      }
    }
    .onChange(of: writing.recordings) { _, standing in
      recordings?.playback.stop(unlessIn: standing)
    }
    .drawingLineHeight(drawnLineHeight ?? CGFloat(setting.lineHeight))
    .environment(\.bodySetting, setting)
    .toolbar(.hidden, for: .navigationBar)
  }

  private func keyboard(_ name: Notification.Name) -> NotificationCenter.Publisher {
    NotificationCenter.default.publisher(for: name)
  }

  /// Opens the camera; the photo it takes goes into the body where the caret is now, or at its
  /// end.
  private func takePhoto() {
    recordings?.playback.stop()
    photoPlace = editor.caret
    takingPhoto = true
  }

  private func record() {
    guard let recordings else { return }
    recordings.playback.stop()
    let place = editor.caret
    recording = RecordingSession(microphone: recordings.microphone, store: recordings.store) {
      [editor] id in editor.insert(id, at: place)
    }
  }

  /// What the bar's size cell reads while `drag` draws the page: the size it sets on release, and
  /// the characters a line across `width` holds at it.
  private func drawnSize(_ drag: BodyDrag, width: CGFloat) -> String {
    setting.shownSize(drawnBy: drag, across: width, at: dynamicTypeSize)
  }

  /// How far the page drawn at `drag`'s scale from its top leading corner moves so the start of
  /// the line that setting the size keeps stays where it is.
  private func shift(drawing drag: BodyDrag) -> CGSize {
    let kept = editor.keptLineStart(keepingTop: WritingPage.unscaledTop) ?? .zero
    return CGSize(width: drag.shift(keeping: kept.x), height: drag.shift(keeping: kept.y))
  }

  /// Sets `nearest`'s base, with the page faded out while its lines break anew. A drag that ends
  /// on the base it started at changes nothing.
  private func resize(_ nearest: BodySetting) {
    guard nearest.base != setting.base else {
      sizing = nil
      return
    }
    let set = {
      setting = setting.taking(.base, from: nearest)
      sizing = nil
    }
    guard !reduceMotion else {
      set()
      return
    }
    withAnimation(Self.fadeOut) {
      pageFaded = true
    } completion: {
      set()
      withAnimation(Self.fadeIn) { pageFaded = false }
    }
  }

  /// Sets `adjustment` back to the default setting's, the size as a drag's is set. Not while a
  /// gesture is on.
  private func reset(_ adjustment: BodyAdjustment) {
    guard moving == nil, sizing == nil else { return }
    let standing = setting.taking(adjustment, from: defaultSetting.setting)
    switch adjustment {
    case .base: resize(standing)
    case .lineHeight, .tracking: setting = standing
    }
  }

  private func leaveTypesetting() {
    withAnimation(reduceMotion ? nil : Self.leaveMode) {
      typesetting = false
      moving = nil
    }
    // A drag still on as the mode closes may never end.
    sizing = nil
  }

  private func closeKeyboard() {
    UIApplication.shared.sendAction(
      #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
  }

  /// The page's outline: in the typesetting mode its bottom lifts off the desk with rounded corners,
  /// so the paper's edge shows; out of it, the page fills the screen.
  /// `below` is how far the screen runs on under the page's frame: out of the mode the page's
  /// bottom is there, behind the glass.
  private func pageShape(below: CGFloat) -> PageShape {
    typesetting ? PageShape(cornerRadius: 36, lift: 36) : PageShape(cornerRadius: 0, lift: -below)
  }

  /// Into the typesetting mode with a little bounce, out of it quick and still.
  private static let enterMode = Animation.bouncy(duration: 0.5, extraBounce: 0.1)
  private static let leaveMode = Animation.smooth(duration: 0.35)
  private static let fadeOut = Animation.easeIn(duration: 0.08)
  private static let fadeIn = Animation.easeOut(duration: 0.18)
}

/// A round glass button that closes the keyboard, over where the typesetting button is.
private struct CloseKeyboardButton: View {
  let width: CGFloat
  let close: () -> Void
  @EnvironmentTypeScale private var scale

  var body: some View {
    Button(action: close) {
      Image(systemName: "keyboard.chevron.compact.down")
        .font(.body.weight(.medium))
        .foregroundStyle(.secondary)
        .frame(width: TextButtonStyle.minimumSide, height: TextButtonStyle.minimumSide)
        .contentShape(.circle)
    }
    .buttonStyle(.plain)
    .glassEffect(.regular.interactive(), in: .circle)
    .accessibilityLabel("キーボードを閉じる")
    .padding(.trailing, FloatingGlass.sidePadding(width: width, scale: scale))
    .padding(.bottom, scale.space(.s))
  }
}

/// The camera and the microphone on one glass capsule over the keyboard's top, at the
/// leading edge of a screen `width` wide.
private struct KeyboardTools: View {
  let width: CGFloat
  let cameraAvailable: Bool
  let microphoneAvailable: Bool
  let takePhoto: () -> Void
  let record: () -> Void
  @EnvironmentTypeScale private var scale

  var body: some View {
    HStack(spacing: 0) {
      button("camera", label: "写真を撮る", action: takePhoto)
        .disabled(!cameraAvailable)
      button("microphone", label: "録音する", action: record)
        .disabled(!microphoneAvailable)
    }
    .padding(.horizontal, 4)
    .glassEffect(.regular.interactive(), in: .capsule)
    .padding(.leading, FloatingGlass.sidePadding(width: width, scale: scale))
    .padding(.bottom, scale.space(.s))
  }

  private func button(
    _ icon: String, label: LocalizedStringKey, action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      Image(icon, bundle: .module)
        .resizable()
        .frame(width: 24, height: 24)
        .frame(width: TextButtonStyle.minimumSide, height: TextButtonStyle.minimumSide)
        .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(label)
  }
}

/// The page's fade over the keyboard's top, and the page's background down behind the keyboard,
/// which the text, running on under it, would show through.
private struct KeyboardFade: View {
  var body: some View {
    VStack(spacing: 0) {
      EdgeFade(edge: .bottom)
      Color.clear
        .frame(height: 0)
        .background {
          Color.palette(\.background).ignoresSafeArea(.all, edges: .bottom)
        }
    }
  }
}

/// The camera and the microphone on one glass capsule at the leading edge, and the typesetting
/// button on a glass circle at the trailing one, floating over the page above a bottom safe area
/// `safeArea` high. The camera and the microphone are dimmed where there is none. While
/// `typesetting`, the typesetting button's glass grows into the typesetting bar, with `moving`
/// filled in, its size cell reading `drawnSize` while there is one, and a double tap on a value
/// calling `resetTypesetting` with it, and the camera and
/// microphone's glass goes; the row keeps its height, and the bar
/// runs up past its top.
struct BottomRow: View {
  let width: CGFloat
  let safeArea: CGFloat
  let cameraAvailable: Bool
  let microphoneAvailable: Bool
  let takePhoto: () -> Void
  let record: () -> Void
  let adjustTypesetting: () -> Void
  var typesetting = false
  var moving: BodyAdjustment?
  var drawnSize: String?
  var resetTypesetting: (BodyAdjustment) -> Void = { _ in }
  var leaveTypesetting: () -> Void = {}
  @EnvironmentTypeScale private var scale
  @Namespace private var glass

  var body: some View {
    GlassEffectContainer(spacing: 16) {
      HStack(spacing: 0) {
        if typesetting {
          // The hidden button keeps the row's height; the bar runs up past it.
          GlassIconButton(icon: "typesetting", label: "組版を調整", action: {})
            .hidden()
            .frame(maxWidth: .infinity)
            .overlay(alignment: .bottom) {
              TypesettingControls(
                moving: moving, drawnSize: drawnSize, reset: resetTypesetting,
                close: leaveTypesetting
              )
              .glassEffect(.regular, in: .capsule)
              .glassEffectID(GlassID.typesetting, in: glass)
              .padding(.horizontal, FloatingGlass.barInset(width: width, scale: scale))
            }
        } else {
          HStack(spacing: 0) {
            GlassIconButton(icon: "camera", label: "写真を撮る", action: takePhoto)
              .disabled(!cameraAvailable)
            GlassIconButton(icon: "microphone", label: "録音する", action: record)
              .disabled(!microphoneAvailable)
          }
          .padding(.horizontal, 4)
          .glassEffect(.regular.interactive(), in: .capsule)
          .glassEffectID(GlassID.tools, in: glass)
          Spacer(minLength: 0)
          GlassIconButton(icon: "typesetting", label: "組版を調整", action: adjustTypesetting)
            .glassEffect(.regular.interactive(), in: .circle)
            .glassEffectID(GlassID.typesetting, in: glass)
        }
      }
    }
    .padding(.horizontal, FloatingGlass.sidePadding(width: width, scale: scale))
    .padding(.bottom, FloatingGlass.bottomPadding(safeArea: safeArea, scale: scale))
    .dynamicTypeSize(...Self.largestIcon)
  }

  private static let largestIcon = DynamicTypeSize.accessibility1

  private nonisolated enum GlassID {
    case tools, typesetting
  }
}

/// One of the app's own icons, `icon` in the asset catalog, as a button to lay on glass.
private struct GlassIconButton: View {
  let icon: String
  let label: LocalizedStringKey
  let action: () -> Void
  @ScaledMetric(relativeTo: .body) private var iconSide: CGFloat = 28
  @ScaledMetric(relativeTo: .body) private var side: CGFloat = 48

  var body: some View {
    Button(action: action) {
      Image(icon, bundle: .module)
        .resizable()
        .frame(width: iconSide, height: iconSide)
        .frame(
          width: max(side, TextButtonStyle.minimumSide),
          height: max(side, TextButtonStyle.minimumSide))
    }
    .buttonStyle(.text)
    .accessibilityLabel(label)
  }
}

/// The page laid out across a screen `width` wide, scrolling while `scrolls`: the `leading` button,
/// here called the back mark, then the title, the body with the mentions `found` in it linked, and the photos placed nowhere in
/// the body after its last paragraph, as a row of prints, on the type area, with a fade's height
/// of room below them at the page's end, where the caret stops too. The title and body are one editor, and each change goes to `edit`. `titleCutOff`
/// hears how much of the title has scrolled above the page's top, from 0 to 1, and `topCutOff` how
/// much of the back mark and the room below it has.
struct WritingPage: View {
  /// How much of the page's top keeps its height at every size: the back mark's side. The space
  /// below it grows with the size.
  static let unscaledTop = TextButtonStyle.minimumSide

  let writing: Writing
  var found: FoundMentions?
  var edit: (_ change: (inout Writing) -> Void) -> Void = { _ in }
  let photos: [PagePhoto]
  let width: CGFloat
  var scrolls = true
  var editor: EditorHandle?
  var dayTitle: String?
  let leading: LeadingButton
  let titleCutOff: (CGFloat) -> Void
  var topCutOff: (CGFloat) -> Void = { _ in }
  @EnvironmentTypeScale private var scale

  var body: some View {
    let area = scale.typeArea(width: width)
    let text = WritingText(
      title: writing.title, body: writing.body, links: writing.links,
      recordings: writing.bodyObjects)
    WritingEditor(
      writing: text, found: found, scrolls: scrolls, bottomMargin: EdgeFade.height(scale),
      titleCutOff: titleCutOff, topCutOff: topCutOff, handle: editor,
      photoIDs: Set(writing.photos), dayTitle: dayTitle
    ) { text in
      edit {
        $0.title = text.title
        $0.body = text.body
        $0.links = text.links
        $0.setBodyObjects(text.recordings)
      }
    } top: {
      PageMark(leading: leading)
        .padding(.leading, FloatingGlass.sidePadding(width: width, scale: scale))
        .padding(.bottom, scale.space(.l))
        .frame(maxWidth: .infinity, alignment: .leading)
    } bottom: {
      let unplaced = Set(writing.loosePhotos)
      let loose = photos.filter { unplaced.contains($0.id) }
      VStack(spacing: 0) {
        if !loose.isEmpty {
          InlinePhotoRow(photos: loose)
        }
      }
      .frame(width: area.lineLength)
      .background { PhotoOpener(photos: photos) }
      .padding(.bottom, scale.space(.xl))
    }
  }
}

/// The round glass button at the page's top: `leading`'s symbol, and a tap does its action.
struct PageMark: View {
  let leading: LeadingButton

  var body: some View {
    let side = WritingPage.unscaledTop
    Button(action: leading.action) {
      Image(systemName: leading.kind.symbol)
        .font(.title3.weight(.medium))
        .frame(width: side, height: side)
        .contentShape(.circle)
    }
    .buttonStyle(.plain)
    .glassEffect(.regular.interactive(), in: .circle)
    .accessibilityLabel(leading.kind.label)
  }
}

/// The bar at the top once the title scrolls off: the `leading` button by the screen's edge and the
/// title centred on one line, stepped down the size series to fit, over a fade the body passes
/// under. The title grows with neither Dynamic Type nor the body setting past its size at the
/// standard scale.
/// When `away`, the bar is slid up under the status bar with its button and title faded out,
/// leaving its fade right below it.
struct WritingHeader: View {
  let title: String
  let width: CGFloat
  var away = false
  let leading: LeadingButton
  @State private var barHeight: CGFloat = 0
  @EnvironmentTypeScale private var scale
  @Environment(\.fontFamilies) private var families

  var body: some View {
    VStack(spacing: 0) {
      ViewThatFits(in: .horizontal) {
        // The title's own size, then the series' next steps down to the caption's: the first at
        // which the whole title fits, or the last, cut short at its end.
        centred(at: .title)
        centred(at: .meta)
        centred(at: .caption)
      }
      .padding(.horizontal, Self.sidePadding(width: width, scale: scale))
      .opacity(away ? 0 : 1)
      .background(Color.palette(\.background), ignoresSafeAreaEdges: .top)
      .onGeometryChange(for: CGFloat.self, of: \.size.height) { barHeight = $0 }
      EdgeFade(edge: .top)
    }
    .offset(y: away ? -barHeight : 0)
    // The status bar's background, kept in place over the bar sliding under it.
    .overlay(alignment: .top) {
      Color.clear
        .frame(height: 0)
        .background(Color.palette(\.background), ignoresSafeAreaEdges: .top)
    }
  }

  /// The room beside the bar's buttons: the button centred on the margin line of a type area with
  /// no cap on its columns, as the page's back mark is, unless that would push it past the screen's
  /// edge.
  static func sidePadding(width: CGFloat, scale: TypeScale) -> CGFloat {
    max(0, scale.typeArea(width: width).uncappedMargin - TextButtonStyle.minimumSide / 2)
  }

  /// The leading button, the title at `step`'s size, and the button's hidden twin, which gives the
  /// trailing side the same space and keeps the title centred.
  private func centred(at step: TextRole) -> some View {
    HStack(spacing: scale.space(.s)) {
      leadingButton
      titleText(at: step).frame(maxWidth: .infinity)
      leadingButton.hidden()
    }
  }

  private var leadingButton: some View {
    Button(action: leading.action) {
      Image(systemName: leading.kind.symbol)
        .fontWeight(.semibold)
        .foregroundStyle(.secondary)
    }
    .buttonStyle(.text)
    .accessibilityLabel(leading.kind.barLabel)
  }

  /// The title on one line in the title's bold, at `step`'s size.
  private func titleText(at step: TextRole) -> some View {
    let size = min(scale.size(step), TypeScale.standard.size(step))
    return Text(verbatim: title)
      .font(Font(scale.font(.title, in: families).withSize(size)))
      .lineLimit(1)
      .accessibilityAddTraits(.isHeader)
  }
}

/// The page's background fading out away from `edge`, for the body to pass under at that edge of
/// the screen. It takes no touches.
struct EdgeFade: View {
  let edge: VerticalEdge
  @EnvironmentTypeScale private var scale

  var body: some View {
    LinearGradient(
      colors: [Color.palette(\.background), Color.palette(\.background).opacity(0)],
      startPoint: edge == .top ? .top : .bottom, endPoint: edge == .top ? .bottom : .top
    )
    .frame(height: Self.height(scale))
    .allowsHitTesting(false)
  }

  static func height(_ scale: TypeScale) -> CGFloat {
    scale.space(.l)
  }
}

/// The mentions of other writings' titles found in `body`.
nonisolated struct FoundMentions: Equatable, Sendable {
  let body: String
  let mentions: [TitleMention]

  static func == (lhs: FoundMentions, rhs: FoundMentions) -> Bool {
    lhs.body.isSameText(as: rhs.body) && lhs.mentions == rhs.mentions
  }

  /// How long the body rests unchanged before its mentions are found again.
  static let rest = Duration.milliseconds(400)
}

/// What a body's mentions are found from.
private struct MentionSource: Equatable {
  let body: String
  let others: [Writing]

  static func == (lhs: MentionSource, rhs: MentionSource) -> Bool {
    lhs.body.isSameText(as: rhs.body) && lhs.others == rhs.others
  }
}

extension OpenURLAction {
  /// Calls `open` with the writing a link among `mentions` names, and hands any other link to the
  /// system.
  static func opening(_ mentions: [TitleMention], with open: @escaping (Writing) -> Void)
    -> OpenURLAction
  {
    OpenURLAction { url in
      guard let writing = mentions.writing(linkedBy: url) else { return .systemAction }
      open(writing)
      return .handled
    }
  }
}

#Preview {
  @Previewable @State var setting = BodySetting.standard
  NavigationStack {
    WritingView(
      writing: Writing(title: "間合いの調整", body: Writing.sampleBody), others: [],
      open: { _ in }, edit: { _ in }, photos: [],
      setting: $setting, camera: .device, photoTaken: { _ in nil },
      leading: LeadingButton(kind: .back, action: {}))
  }
}
