import Foundation
import Testing

@testable import Features

struct BodyPhotoTests {
  private let mark = BodyRecording.character
  private let first = UUID(sample: 1)
  private let second = UUID(sample: 2)

  /// A place stays only where the body has the object character, no recording stands, and its
  /// photo is one of the writing's, each photo once, in the body's order.
  @Test func placesAreFittedToTheBodyThePhotosAndTheRecordings() {
    let body = "朝\(mark)昼\(mark)夜\(mark)"
    let recordings = [BodyRecording(id: UUID(sample: 9), location: 5)]
    let saved = [
      BodyPhoto(id: second, location: 3),
      BodyPhoto(id: first, location: 1),
      // Not the object character.
      BodyPhoto(id: first, location: 0),
      // A recording stands there.
      BodyPhoto(id: first, location: 5),
      // Past the end, and before the start.
      BodyPhoto(id: first, location: 6),
      BodyPhoto(id: first, location: -1),
    ]
    #expect(
      saved.fitted(to: body, among: [first, second], beside: recordings) == [
        BodyPhoto(id: first, location: 1), BodyPhoto(id: second, location: 3),
      ])
    // Not one of the writing's photos.
    #expect(
      saved.fitted(to: body, among: [second], beside: recordings) == [
        BodyPhoto(id: second, location: 3)
      ])
    // The same photo twice stands at its first place alone.
    #expect(
      [BodyPhoto(id: first, location: 3), BodyPhoto(id: first, location: 1)]
        .fitted(to: body, among: [first], beside: []) == [BodyPhoto(id: first, location: 1)])
    // Two photos at one place: one stands there.
    #expect(
      [BodyPhoto(id: first, location: 1), BodyPhoto(id: second, location: 1)]
        .fitted(to: body, among: [first, second], beside: []).count == 1)
    // A photo whose only place is a recording's stands nowhere.
    #expect(
      [BodyPhoto(id: second, location: 5)]
        .fitted(to: body, among: [second], beside: recordings) == [])
  }

  /// The editor's objects are the recordings and the places together in the body's order, and
  /// taking them back files each by whether its ID is a photo's, a photo once.
  @Test func theEditorsObjectsAreFiledByWhatTheyAre() {
    let voice = UUID(sample: 9)
    var written = Writing(
      title: "題", body: "\(mark)声\(mark)", recordings: [BodyRecording(id: voice, location: 2)],
      photos: [first, second], placedPhotos: [BodyPhoto(id: first, location: 0)])
    #expect(
      written.bodyObjects == [
        BodyRecording(id: first, location: 0), BodyRecording(id: voice, location: 2),
      ])
    #expect(written.loosePhotos == [second])

    written.body = "\(mark)\(mark)声\(mark)\(mark)"
    written.setBodyObjects([
      BodyRecording(id: voice, location: 0), BodyRecording(id: second, location: 1),
      BodyRecording(id: first, location: 3), BodyRecording(id: second, location: 4),
    ])
    #expect(written.recordings == [BodyRecording(id: voice, location: 0)])
    #expect(
      written.placedPhotos == [
        BodyPhoto(id: second, location: 1), BodyPhoto(id: first, location: 3),
      ])
    #expect(written.loosePhotos == [])
  }

  /// Two writings that differ only in where a photo stands are not equal.
  @Test func writingsDifferByAPhotosPlace() {
    let written = Writing(
      title: "題", body: "\(mark)\(mark)", photos: [first],
      placedPhotos: [BodyPhoto(id: first, location: 0)],
      updated: Date(timeIntervalSinceReferenceDate: 1_000))
    var moved = written
    moved.placedPhotos = [BodyPhoto(id: first, location: 1)]
    #expect(written != moved)
  }

  /// A writing saved with places reads them back; one saved before there were any, or with places
  /// that can't be read, has none and is read all the same.
  @Test func aWritingReadsItsPhotosPlaces() throws {
    var written = Writing(
      title: "題", body: "写\(mark)真", photos: [first, second],
      updated: Date(timeIntervalSinceReferenceDate: 1_000))
    written.placedPhotos = [BodyPhoto(id: second, location: 1)]
    let read = try JSONDecoder().decode(Writing.self, from: JSONEncoder().encode(written))
    #expect(read == written)
    #expect(read.placedPhotos == [BodyPhoto(id: second, location: 1)])

    func saved(_ places: String) throws -> Writing {
      try JSONDecoder().decode(
        Writing.self,
        from: Data(
          """
          {"id":"\(UUID(sample: 4).uuidString)","title":"題","body":"写\(mark)真",\
          "photos":["\(first.uuidString)"],"updated":1000\(places)}
          """.utf8))
    }
    #expect(try saved("").placedPhotos == [])
    #expect(try saved(#","placedPhotos":"none""#).placedPhotos == [])
    #expect(
      try saved(#","placedPhotos":[{"id":"x","location":1},{"location":1}]"#).placedPhotos == [])
    #expect(
      try saved(#","placedPhotos":[{"id":"\#(first.uuidString)","location":1}]"#).placedPhotos
        == [BodyPhoto(id: first, location: 1)])
    // A place that doesn't fit the body is dropped on reading.
    #expect(
      try saved(#","placedPhotos":[{"id":"\#(first.uuidString)","location":0}]"#).placedPhotos
        == [])
    // A place that can't be read leaves the others.
    #expect(
      try saved(
        #","placedPhotos":[{"id":"x","location":1},{"id":"\#(first.uuidString)","location":1}]"#
      ).placedPhotos == [BodyPhoto(id: first, location: 1)])
  }

  /// What is sealed for sync holds the places only when there are any, so a writing without them
  /// seals to the bytes it did before, and a device reads them back as a writing does.
  @Test func theSealedContentsHoldThePlacesOnlyWhenThereAreAny() throws {
    var written = Writing(
      title: "題", body: "写\(mark)真", photos: [first],
      updated: Date(timeIntervalSinceReferenceDate: 1_000))
    let without = try Writing.Contents(written).encoded()
    #expect(!String(decoding: without, as: UTF8.self).contains("placedPhotos"))

    written.placedPhotos = [BodyPhoto(id: first, location: 1)]
    let with = try Writing.Contents(written).encoded()
    #expect(String(decoding: with, as: UTF8.self).contains("placedPhotos"))
    let read = try JSONDecoder().decode(Writing.Contents.self, from: with)
    #expect(read.placedPhotos == [BodyPhoto(id: first, location: 1)])
    #expect(read == Writing.Contents(written))
  }

  /// A change to the places alone is an edit.
  @Test func movingAPhotoIsAnEdit() {
    let written = Writing(
      title: "題", body: "写\(mark)真", photos: [first],
      updated: Date(timeIntervalSinceReferenceDate: 1_000))
    var writings = [written]
    let now = Date(timeIntervalSinceReferenceDate: 2_000)
    let edited = writings.edit(written.id, at: now) {
      $0.placedPhotos = [BodyPhoto(id: first, location: 1)]
    }
    #expect(edited?.updated == now)
    #expect(writings.edit(written.id, at: now) { _ in } == nil)
  }

  /// A row counts neither the recordings' nor the photos' characters.
  @Test func aRowDoesNotCountAPhotosCharacter() {
    var written = Writing(
      title: "題", body: "写\(mark)真\(mark)", photos: [first],
      updated: Date(timeIntervalSinceReferenceDate: 1_000))
    written.placedPhotos = [BodyPhoto(id: first, location: 1)]
    written.recordings = [BodyRecording(id: UUID(sample: 9), location: 3)]
    #expect(WritingRow(written).characterCount == 2)
  }
}
