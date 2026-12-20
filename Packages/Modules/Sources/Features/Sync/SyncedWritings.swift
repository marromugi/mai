import Foundation
internal import Sync
import Synchronization

/// The writings in `library` as the sync sees them, each sealed as its `Writing.Contents`. The
/// samples stay on the device: every device seeds its own, at its own first launch.
nonisolated final class SyncedWritings: PlainWritingStore {
  let library: WritingLibrary
  /// Each writing's updated time when the sync last read them, so it saves over none edited since.
  private let seen = Mutex<[Writing.ID: Date]>([:])

  init(library: WritingLibrary) {
    self.library = library
  }

  func all() async throws -> [PlainWriting] {
    let writings = try await library.forSync().filter { !$0.id.isSample }
    seen.withLock { seen in
      seen = Dictionary(uniqueKeysWithValues: writings.map { ($0.id, $0.updated) })
    }
    return try writings.map { writing in
      PlainWriting(
        id: writing.id, updated: writing.updated, contents: try Writing.Contents(writing).encoded())
    }
  }

  func save(_ writing: PlainWriting) async throws {
    try await takeIn(writing, keeping: nil)
  }

  func keepBoth(_ received: PlainWriting, copy: PlainWriting) async throws {
    try await takeIn(received, keeping: copy)
  }

  func photos(of writing: PlainWriting) -> [UUID] {
    (try? Self.writing(writing))?.photos ?? []
  }

  private func takeIn(_ received: PlainWriting, keeping copy: PlainWriting?) async throws {
    let writing = try Self.writing(received)
    let kept = try copy.map(Self.writing)
    let seenThen = seen.withLock { $0[received.id] }
    try await library.takeIn(writing, keeping: kept, seen: seenThen)
  }

  private static func writing(_ plain: PlainWriting) throws -> Writing {
    let contents: Writing.Contents
    do {
      contents = try JSONDecoder().decode(Writing.Contents.self, from: plain.contents)
    } catch {
      throw UnreadableContents(id: plain.id, reason: error)
    }
    return Writing(
      id: plain.id, title: contents.title, body: contents.body, links: contents.links,
      recordings: contents.recordings, photos: contents.photos,
      placedPhotos: contents.placedPhotos, updated: plain.updated)
  }
}

extension Writing {
  /// What a writing seals for the server: everything but its ID and updated time, which the
  /// sealed writing carries in its header. Every device reads it, so a field is only ever added,
  /// and a device ignores the ones it doesn't know. Links, recordings, and photos are read
  /// as `Writing` reads them. The photos are their IDs alone and the recordings their IDs and
  /// places: what each holds is kept apart from the writing. A writing with no recordings, or with
  /// no photo standing in its body, seals to the bytes it did before there were any, as the sync
  /// compares them.
  nonisolated struct Contents: Codable, Equatable {
    let title: String
    let body: String
    let links: [BodyLink]
    let recordings: [BodyRecording]
    let photos: [UUID]
    let placedPhotos: [BodyPhoto]

    init(_ writing: Writing) {
      title = writing.title
      body = writing.body
      links = writing.links
      recordings = writing.recordings
      photos = writing.photos
      placedPhotos = writing.placedPhotos
    }

    init(from decoder: any Decoder) throws {
      let container = try decoder.container(keyedBy: CodingKeys.self)
      title = try container.decode(String.self, forKey: .title)
      body = try container.decode(String.self, forKey: .body)
      let saved = (try? container.decodeIfPresent([ReadableLink].self, forKey: .links)) ?? nil
      links = (saved ?? []).compactMap(\.link).fitted(to: body)
      recordings = container.recordings(forKey: .recordings, in: body)
      photos = container.photoIDs(forKey: .photos)
      placedPhotos = container.placedPhotos(
        forKey: .placedPhotos, in: body, among: photos, beside: recordings)
    }

    func encode(to encoder: any Encoder) throws {
      var container = encoder.container(keyedBy: CodingKeys.self)
      try container.encode(title, forKey: .title)
      try container.encode(body, forKey: .body)
      try container.encode(links, forKey: .links)
      if !recordings.isEmpty { try container.encode(recordings, forKey: .recordings) }
      try container.encode(photos, forKey: .photos)
      if !placedPhotos.isEmpty { try container.encode(placedPhotos, forKey: .placedPhotos) }
    }

    private enum CodingKeys: CodingKey {
      case title, body, links, recordings, photos, placedPhotos
    }

    func encoded() throws -> Data {
      let encoder = JSONEncoder()
      encoder.outputFormatting = .sortedKeys
      return try encoder.encode(self)
    }
  }
}

/// A writing that came from the server opened, but whose contents aren't a writing's. The other
/// writings still sync.
nonisolated struct UnreadableContents: LocalizedError, OneWritingFailure {
  let id: Writing.ID
  let reason: any Error

  var errorDescription: String? {
    "同期で届いた文書の中身が読めませんでした。"
  }
}

/// A writing from the server not taken in because it was edited on the device while the sync
/// ran. The next sync sends the edit, or keeps both.
nonisolated struct EditedDuringSync: LocalizedError, OneWritingFailure {
  let id: Writing.ID

  var errorDescription: String? {
    "同期のあいだに書き換えた文書があります。次の同期でそろえます。"
  }
}
