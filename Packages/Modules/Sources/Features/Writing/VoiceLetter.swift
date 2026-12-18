import SwiftUI

/// A voice drawn as handwriting no one can read: its letters are large where the voice is loud, and
/// the pen lifts where it is silent. The same `seed` always writes the same hand.
nonisolated struct VoiceLetter {
  let seed: UInt32

  struct Stroke: Equatable {
    var path: Path
    let width: CGFloat
  }

  /// A line of the letter, as it lies in `rect`.
  struct Line {
    let rect: CGRect
    /// How many loops of the pen the line is wide.
    let loops: Int
    /// The loop its leading edge is at.
    let start: Int
  }

  /// The level under which the pen is lifted.
  static let quiet = 0.35
  /// How many points a loop is drawn through.
  private static let points = 24
  /// How many loops of the pen a stroke of one width is.
  private static let part = 0.5

  /// `line` written as far as the loop `end`, within its rect. `level` is how loud the voice is at a
  /// loop, from 0 to 1.
  func strokes(_ line: Line, to end: Double, level: (_ loop: Double) -> Double) -> [Stroke] {
    let last = min(
      Int(((end - Double(line.start)) * Double(Self.points)).rounded(.down)),
      line.loops * Self.points)
    guard line.loops > 0, last > 0, !line.rect.isEmpty else { return [] }
    var strokes: [Stroke] = []
    var before: CGPoint?
    var part = -1
    for index in 0...last {
      let loop = Double(line.start) + Double(index) / Double(Self.points)
      let level = level(loop)
      guard level >= Self.quiet else {
        before = nil
        continue
      }
      let point = point(loop, in: line, level: level)
      defer { before = point }
      guard let before else {
        part = -1
        continue
      }
      let here = Int((loop / Self.part).rounded(.down))
      if here != part {
        part = here
        var path = Path()
        path.move(to: before)
        let heft = 0.4 + noise(loop * 1.25, 1, 0)
        strokes.append(Stroke(path: path, width: 0.65 + level * 0.8 * heft))
      }
      strokes[strokes.count - 1].path.addLine(to: point)
    }
    return strokes
  }

  /// Where the pen is at `loop` of `line`.
  func point(_ loop: Double, in line: Line, level: Double) -> CGPoint {
    let rect = line.rect
    let index = Int(loop.rounded(.down))
    let into = loop - loop.rounded(.down)
    let turn = loop * 2 * .pi
    /// What `layer` has for this loop, going smoothly over into the next one's.
    func blend(_ layer: UInt32) -> Double {
      let eased = into * into * (3 - 2 * into)
      let (from, to) = (chance(index, 0, layer), chance(index + 1, 0, layer))
      return from + (to - from) * eased
    }
    func height(_ index: Int) -> Double { chance(index, 0, 40) > 0.8 ? 1.25 : 0.62 }
    let tall = height(index) + (height(index + 1) - height(index)) * into
    let loud = min(max((level - Self.quiet) / (1 - Self.quiet), 0), 1)
    let size = rect.height * 0.38 * (0.35 + loud * 0.65) * tall * (0.65 + blend(3) * 0.6)
    // Room at both ends for the widest swing.
    let advance = rect.width / (Double(line.loops) + 1.8)
    let swing = sin(turn + blend(5) * 1.6) * advance * (0.34 + blend(7) * 0.42)
    let along = rect.minX + (0.9 + loop - Double(line.start)) * advance + swing
    let away = size * (0.12 - 0.9 * cos(turn)) + (blend(9) - 0.5) * rect.height * 0.07
    // Never past the edges.
    let reach = rect.height / 2 - 1.5
    return CGPoint(x: along, y: rect.midY + reach * tanh(away / reach))
  }

  /// Between 0 and 1, changing smoothly with `x` and `y`.
  private func noise(_ x: Double, _ y: Double, _ layer: UInt32) -> Double {
    let (left, top) = (x.rounded(.down), y.rounded(.down))
    let (column, row) = (Int(left), Int(top))
    func eased(_ part: Double) -> Double { part * part * (3 - 2 * part) }
    let (across, down) = (eased(x - left), eased(y - top))
    func corner(_ right: Int, _ below: Int) -> Double {
      chance(column + right, row + below, layer + 100)
    }
    let above = corner(0, 0) + (corner(1, 0) - corner(0, 0)) * across
    let under = corner(0, 1) + (corner(1, 1) - corner(0, 1)) * across
    return above + (under - above) * down
  }

  /// Between 0 and 1, the same for the same numbers and seed.
  private func chance(_ a: Int, _ b: Int, _ layer: UInt32) -> Double {
    var hash = UInt32(truncatingIfNeeded: a) &* 374_761_393
    hash = hash &+ UInt32(truncatingIfNeeded: b) &* 668_265_263
    hash = hash &+ (seed &+ layer) &* 2_147_483_647
    hash = (hash ^ (hash >> 13)) &* 1_274_126_177
    return Double(hash ^ (hash >> 16)) / Double(UInt32.max)
  }
}

nonisolated extension VoiceLetter {
  /// The letter of the recording with `id`.
  init(id: UUID) {
    let bytes = withUnsafeBytes(of: id.uuid) { Array($0) }
    // FNV-1a.
    seed = bytes.reduce(2_166_136_261) { ($0 ^ UInt32($1)) &* 16_777_619 }
  }
}

nonisolated extension [Float] {
  /// These levels with the loudest as 1, or with `least` as 1 when none is that loud, so that near
  /// silence isn't drawn as a voice.
  func evened(least: Float = 0.4) -> [Float] {
    let loudest = Swift.max(self.max() ?? 0, least)
    return map { $0 / loudest }
  }

  /// These levels smoothed, each against the loudest up to it, or `least`: what comes later doesn't
  /// change what is already drawn.
  func evenedAsHeard(least: Float = 0.4) -> [Float] {
    var smooth: Float = 0
    var loudest = least
    return map { level in
      smooth += (level - smooth) * (level > smooth ? 0.6 : 0.35)
      loudest = Swift.max(loudest, smooth)
      return smooth / loudest
    }
  }

  /// The level at `position`, counted in levels, between its neighbours; past an end, that end's.
  func level(at position: Double) -> Double {
    func level(_ index: Int) -> Double {
      isEmpty ? 0 : Double(self[Swift.min(Swift.max(index, 0), count - 1)])
    }
    let index = Int(position.rounded(.down))
    return level(index) + (level(index + 1) - level(index)) * (position - position.rounded(.down))
  }
}

extension GraphicsContext {
  /// Draws `strokes` in the palette's label colour.
  func draw(_ strokes: [VoiceLetter.Stroke], opacity: Double = 1) {
    for stroke in strokes {
      self.stroke(
        stroke.path, with: .color(Color.palette(\.label).opacity(opacity)),
        style: StrokeStyle(lineWidth: stroke.width, lineCap: .round, lineJoin: .round))
    }
  }
}
