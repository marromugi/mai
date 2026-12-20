import SwiftUI
import UIKit
internal import Typesetting

/// A recording in a line of the body: one line through its levels, as tall as the place,
/// with no mark beside it. A tap plays or pauses it.
struct InlineRecordingPill: View {
  let id: UUID
  let recordings: Recordings?
  @State private var info: RecordingInfo?

  /// The width of the recording's place in a line, at `height`.
  static func width(height: CGFloat) -> CGFloat { levels(height) + margin(height: height) * 2 }

  /// The space on each side.
  static func margin(height: CGFloat) -> CGFloat { height * 0.12 }

  private static func levels(_ height: CGFloat) -> CGFloat { height * 1.5 }

  var body: some View {
    let playback = recordings?.playback
    let current = playback?.current == id
    let playing = current && playback?.isPlaying == true
    GeometryReader { proxy in
      let height = proxy.size.height
      TimelineView(.animation(minimumInterval: 1 / 30, paused: !playing)) { _ in
        let played = current ? played(playback?.position(in: id)) : nil
        Button {
          guard let recordings else { return }
          recordings.playback.toggle(id, in: recordings.store.sound(of: id))
        } label: {
          line(0...1, played, width: Self.levels(height))
            .foregroundStyle(Color.palette(\.label))
            .frame(width: proxy.size.width, height: height)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(info == nil)
        .accessibilityLabel(playing ? "録音を一時停止" : "録音を再生")
      }
    }
    .task(id: id) { info = await recordings?.store.info(id) }
  }

  private func line(_ span: ClosedRange<Double>, _ played: Double?, width: CGFloat) -> some View {
    LevelsLine(
      levels: info?.levels ?? [], span: span, played: played, color: Color.palette(\.label)
    )
    .frame(width: width)
  }

  /// The part of the recording played, from 0 to 1.
  private func played(_ position: TimeInterval?) -> Double {
    guard let info, let position, info.duration > 0 else { return 0 }
    return min(position / info.duration, 1)
  }
}

/// One line through the part `span` of a recording's `levels`, swinging about the middle
/// as far as each is loud, the loudest to the place's edges. With `played`, the part not yet
/// played is faint.
private struct LevelsLine: View {
  let levels: [Float]
  let span: ClosedRange<Double>
  let played: Double?
  let color: Color

  var body: some View {
    let loudness = Loudness(levels: levels)
    Canvas { context, size in
      let length = span.upperBound - span.lowerBound
      let steps = Int(64 * length)
      let inset = 0.8
      var path = Path()
      for step in 0...steps {
        let at = span.lowerBound + length * Double(step) / Double(steps)
        let half = (size.height / 2 - inset) * (0.15 + 0.85 * loudness.level(at))
        let point = CGPoint(
          x: size.width * Double(step) / Double(steps),
          y: size.height / 2 - half * sin(at * .pi * 9))
        if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
      }
      func draw(_ opacity: Double) {
        context.stroke(
          path, with: .color(color.opacity(opacity)),
          style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
      }
      guard let played else { return draw(1) }
      draw(0.35)
      let part = min(max((played - span.lowerBound) / length, 0), 1)
      context.clip(to: Path(CGRect(x: 0, y: 0, width: size.width * part, height: size.height)))
      draw(1)
    }
  }
}

/// How loud a recording is along its length, from 0 to 1 of its loudest.
private nonisolated struct Loudness {
  let levels: [Float]

  /// At `at`, from 0 to 1 of the length, between the levels kept.
  func level(_ at: Double) -> Double {
    guard let loudest = levels.max(), loudest > 0 else { return 0.3 }
    let place = at * Double(levels.count - 1)
    let low = min(max(Int(place), 0), levels.count - 1)
    let high = min(low + 1, levels.count - 1)
    let part = place - Double(low)
    return (Double(levels[low]) * (1 - part) + Double(levels[high]) * part) / Double(loudest)
  }
}

/// Where a dot is drawn over each character of the body's mentions, in the text view's
/// visible bounds.
@Observable
final class MentionStrokes {
  struct Stroke: Equatable {
    let rect: CGRect
    let seed: UInt64
  }

  var strokes: [Stroke] = []
}

/// The dots over the characters of each mention of another writing.
struct MentionStrokesView: View {
  let model: MentionStrokes

  var body: some View {
    Canvas { context, _ in
      for stroke in model.strokes {
        context.fill(Circle().path(in: stroke.rect), with: .color(.palette(\.label)))
      }
    }
    .allowsHitTesting(false)
  }
}

extension URL {
  /// A number that is the same for the same address on every run.
  nonisolated var seed: UInt64 {
    absoluteString.utf8.reduce(0xcbf2_9ce4_8422_2325) { ($0 ^ UInt64($1)) &* 0x0100_0000_01b3 }
  }
}

/// A photo as a small print `height` tall: a white frame with round corners and a shadow.
struct FramedPrint: View {
  let image: UIImage?
  let height: CGFloat

  static func width(height: CGFloat) -> CGFloat { height * 1.3 }

  var body: some View {
    let width = Self.width(height: height)
    let frame = max(1.5, height * 0.07)
    Color.white
      .overlay {
        Group {
          if let image {
            Image(uiImage: image).resizable().scaledToFill()
          } else {
            Color.palette(\.surface)
          }
        }
        .frame(width: width - frame * 2, height: height - frame * 2)
        .clipShape(.rect(cornerRadius: height * 0.06))
      }
      .frame(width: width, height: height)
      .clipShape(.rect(cornerRadius: height * 0.12))
      .shadow(color: .black.opacity(0.28), radius: 2.5, y: 1)
  }
}

extension Notification.Name {
  /// A tap on a photo of the page; the object is the photo's ID.
  static let photoPrintTapped = Notification.Name("photoPrintTapped")
}

/// A photo's print that opens the photo from where it stands when tapped.
struct PrintButton: View {
  let id: UUID
  let image: UIImage?
  let height: CGFloat
  @State private var frame = CGRect.zero

  var body: some View {
    Button {
      NotificationCenter.default.post(
        name: .photoPrintTapped, object: id, userInfo: ["frame": frame])
    } label: {
      FramedPrint(image: image, height: height)
    }
    .buttonStyle(.plain)
    .accessibilityLabel("写真")
    .onGeometryChange(for: CGRect.self) {
      $0.frame(in: .global)
    } action: {
      frame = $0
    }
  }
}

/// The photo with `id` as a print in a line of the body, with room around it for its
/// shadow. A tap opens it.
struct InlineBodyPhoto: View {
  let id: UUID
  let photos: WritingPhotos?
  @State private var thumbnail: UIImage?

  private static let room: CGFloat = 1
  private static let margin: CGFloat = 4

  /// The width of the print's place in a line, at `height`.
  static func width(height: CGFloat) -> CGFloat {
    FramedPrint.width(height: height - room * 2) + margin * 2
  }

  var body: some View {
    GeometryReader { proxy in
      PrintButton(id: id, image: thumbnail, height: proxy.size.height - Self.room * 2)
        .frame(width: proxy.size.width, height: proxy.size.height)
    }
    .task(id: id) { thumbnail = await photos?.read([id]).first?.thumbnail }
  }
}

/// Opens the one of the page's `photos` that was tapped, in a `PhotoPreview` that grows
/// from where the tapped print stands.
struct PhotoOpener: View {
  let photos: [PagePhoto]
  @State private var shown: PagePhoto?
  @State private var source = CGRect.zero

  var body: some View {
    Color.clear
      .onReceive(NotificationCenter.default.publisher(for: .photoPrintTapped)) { note in
        guard let id = note.object as? UUID, let photo = photos.first(where: { $0.id == id })
        else { return }
        source = note.userInfo?["frame"] as? CGRect ?? .zero
        // The preview grows by itself: the cover comes and goes without its slide.
        withoutAnimation { shown = photo }
      }
      .fullScreenCover(item: $shown) { photo in
        PhotoPreview(photo: photo, source: source) {
          withoutAnimation { shown = nil }
        }
        .presentationBackground(.clear)
      }
  }

  private func withoutAnimation(_ change: () -> Void) {
    var transaction = Transaction()
    transaction.disablesAnimations = true
    withTransaction(transaction, change)
  }
}

/// `photo` grown from `source`, its print's place on the screen, to as large as fits, over
/// what was behind it, blurred and dimmed. At the bottom: close, copy, share. `closed` is called
/// once the photo is back at `source`.
struct PhotoPreview: View {
  let photo: PagePhoto
  let source: CGRect
  let closed: () -> Void
  @State private var grown = false
  @State private var copied = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private static let side: CGFloat = 52

  var body: some View {
    GeometryReader { proxy in
      let screen = proxy.frame(in: .global)
      let full = Self.fitted(photo.photo.size, in: screen)
      let from = source.isEmpty ? full : source
      let rect = grown ? full : from
      ZStack(alignment: .topLeading) {
        Rectangle()
          .fill(.ultraThinMaterial)
          .overlay(Color.black.opacity(0.25))
          .opacity(grown ? 1 : 0)
          .contentShape(.rect)
          .onTapGesture(perform: close)
          .accessibilityHidden(true)
        Image(uiImage: photo.photo)
          .resizable()
          .scaledToFill()
          .frame(width: rect.width, height: rect.height)
          .clipShape(.rect(cornerRadius: grown ? 14 : 2))
          .shadow(color: .black.opacity(grown ? 0.3 : 0), radius: 24, y: 10)
          .opacity(source.isEmpty && !grown ? 0 : 1)
          .offset(x: rect.minX - screen.minX, y: rect.minY - screen.minY)
          .accessibilityLabel("写真")
        buttons
          .opacity(grown ? 1 : 0)
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
          .padding(.bottom, proxy.safeAreaInsets.bottom + 20)
      }
    }
    .ignoresSafeArea()
    .onAppear { withAnimation(animation) { grown = true } }
  }

  private var animation: Animation? {
    reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.38, bounce: 0.16)
  }

  private var buttons: some View {
    GlassEffectContainer(spacing: 14) {
      HStack(spacing: 14) {
        Button(action: close) { icon("xmark") }
          .accessibilityLabel("閉じる")
        Button {
          UIPasteboard.general.image = photo.photo
          copied = true
          Task {
            try? await Task.sleep(for: .seconds(1.2))
            copied = false
          }
        } label: {
          icon(copied ? "checkmark" : "doc.on.doc")
            .contentTransition(.symbolEffect(.replace))
        }
        .accessibilityLabel(copied ? "コピーしました" : "コピー")
        ShareLink(
          item: Image(uiImage: photo.photo),
          preview: SharePreview("写真", image: Image(uiImage: photo.thumbnail))
        ) {
          icon("square.and.arrow.up")
        }
        .accessibilityLabel("共有")
      }
      .buttonStyle(.plain)
    }
  }

  private func icon(_ name: String) -> some View {
    Image(systemName: name)
      .font(.system(size: 19, weight: .medium))
      .frame(width: Self.side, height: Self.side)
      .contentShape(.circle)
      .glassEffect(.regular.interactive(), in: .circle)
  }

  private func close() {
    withAnimation(animation) {
      grown = false
    } completion: {
      closed()
    }
  }

  /// The largest place for a picture of `size` in `screen` that leaves the side margins and the
  /// room the buttons take at the bottom.
  static func fitted(_ size: CGSize, in screen: CGRect) -> CGRect {
    let top: CGFloat = 80
    let bottom: CGFloat = 150
    let room = CGSize(width: screen.width - 32, height: screen.height - top - bottom)
    guard size.width > 0, size.height > 0, room.width > 0, room.height > 0 else { return screen }
    let ratio = min(room.width / size.width, room.height / size.height)
    let fitted = CGSize(width: size.width * ratio, height: size.height * ratio)
    return CGRect(
      x: screen.midX - fitted.width / 2,
      y: screen.minY + top + (room.height - fitted.height) / 2,
      width: fitted.width, height: fitted.height)
  }
}

/// The photos that stand nowhere in the body, as prints in a row a line of the body tall.
/// A tap on one opens it.
struct InlinePhotoRow: View {
  let photos: [PagePhoto]
  @EnvironmentTypeScale private var scale

  var body: some View {
    let height = scale.lineHeight(.body) * 0.8 - 2
    HStack(spacing: scale.chars(0.5, of: .body)) {
      ForEach(photos) { photo in
        PrintButton(id: photo.id, image: photo.thumbnail, height: height)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .frame(height: scale.lineHeight(.body))
  }
}
