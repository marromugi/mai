nonisolated extension [Float] {
  /// These levels smoothed, each against the loudest up to it, or `least`: what comes later doesn't
  /// change what came before.
  func evenedAsHeard(least: Float = 0.4) -> [Float] {
    var smooth: Float = 0
    var loudest = least
    return map { level in
      smooth += (level - smooth) * (level > smooth ? 0.6 : 0.35)
      loudest = Swift.max(loudest, smooth)
      return smooth / loudest
    }
  }
}
