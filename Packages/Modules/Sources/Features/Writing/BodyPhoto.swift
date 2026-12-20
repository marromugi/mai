import Foundation

/// A photo standing in a writing's body, for the `BodyRecording.character` at `location`, in the
/// body's UTF-16 code units. `id` is one of the writing's `photos`.
nonisolated struct BodyPhoto: Equatable, Codable, Sendable {
  let id: UUID
  let location: Int
}

extension [BodyPhoto] {
  /// These made to fit `body`: in order, one to a place and each of `photos` once, each where the
  /// body has `BodyRecording.character` and none of `recordings` stands. The rest are dropped.
  nonisolated func fitted(
    to body: String, among photos: [UUID], beside recordings: [BodyRecording]
  ) -> [BodyPhoto] {
    guard !isEmpty else { return [] }
    let text = body as NSString
    let taken = Set(recordings.map(\.location))
    var left = Set(photos)
    var fitted: [BodyPhoto] = []
    for photo in sorted(by: { $0.location < $1.location })
    where photo.location >= 0 && photo.location < text.length
      && photo.location != fitted.last?.location && !taken.contains(photo.location)
      && text.substring(with: NSRange(location: photo.location, length: 1))
        == BodyRecording.character
    {
      guard left.remove(photo.id) != nil else { continue }
      fitted.append(photo)
    }
    return fitted
  }
}

/// A saved photo's place, or nil where it can't be read as one.
nonisolated struct ReadableBodyPhoto: Decodable {
  let photo: BodyPhoto?

  init(from decoder: any Decoder) throws {
    photo = try? BodyPhoto(from: decoder)
  }
}

nonisolated extension KeyedDecodingContainer {
  /// The photos' places under `key` that can be read and fit `body`, as `fitted` leaves them. A
  /// value that isn't a list reads as none, so the writing is read whatever its places say.
  func placedPhotos(
    forKey key: Key, in body: String, among photos: [UUID], beside recordings: [BodyRecording]
  ) -> [BodyPhoto] {
    let saved = (try? decodeIfPresent([ReadableBodyPhoto].self, forKey: key)) ?? nil
    return (saved ?? []).compactMap(\.photo)
      .fitted(to: body, among: photos, beside: recordings)
  }
}

extension Writing {
  /// Its recordings and the photos standing in its body together, in the body's order, as the
  /// editor holds them: a photo is told from a recording by its ID being one of `photos`.
  nonisolated var bodyObjects: [BodyRecording] {
    (recordings + placedPhotos.map { BodyRecording(id: $0.id, location: $0.location) })
      .sorted { $0.location < $1.location }
  }

  /// Takes `objects`, the editor's for `body`, as its recordings and its photos' places: those
  /// with the ID of one of `photos` are places, fitted, and the rest recordings.
  nonisolated mutating func setBodyObjects(_ objects: [BodyRecording]) {
    let photos = Set(photos)
    recordings = objects.filter { !photos.contains($0.id) }
    placedPhotos = objects.filter { photos.contains($0.id) }
      .map { BodyPhoto(id: $0.id, location: $0.location) }
      .fitted(to: body, among: self.photos, beside: recordings)
  }

  /// Those of `photos` that stand nowhere in the body, in their order.
  nonisolated var loosePhotos: [UUID] {
    let placed = Set(placedPhotos.map(\.id))
    return photos.filter { !placed.contains($0) }
  }
}
