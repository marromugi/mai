import SwiftUI
import Testing
import Typesetting
import UIKit

@testable import Features

@MainActor
struct WritingCameraTests {
  /// Once the camera is tapped its screen is asked for, its photo reaches the page's handler, and
  /// the page closes the camera.
  @Test func aPhotoTakenReachesTheHandler() async throws {
    let photo = Camera.photo(.red)
    let takingPhoto = Flag()
    var shown = 0
    var taken: [UIImage] = []
    let page = HostedPage(
      screen(takingPhoto, camera: .standIn(taking: photo) { shown += 1 }) { taken.append($0) })
    // The handler is awaited in a task of its own, which a busy run starts late.
    try await page.settle(within: 30) { !takingPhoto.on && !taken.isEmpty }
    #expect(shown == 1)
    #expect(taken.count == 1)
    #expect(taken.first === photo)
    #expect(!takingPhoto.on)
  }

  /// The photo the handler kept goes into the body, at its end when there was no caret.
  @Test func thePhotoKeptGoesIntoTheBody() async throws {
    let kept = UUID(sample: 1)
    let takingPhoto = Flag()
    var written = Writing(title: "朝", body: "本文")
    let page = HostedPage(
      WritingScreen(
        writing: written, others: [], open: { _ in }, edit: { $0(&written) }, photos: [],
        setting: .constant(.standard), typesetting: .constant(false),
        takingPhoto: Binding {
          takingPhoto.on
        } set: {
          takingPhoto.on = $0
        },
        camera: .standIn(taking: Camera.photo(.red)) {},
        photoTaken: { _ in
          written.photos.append(kept)
          return kept
        }, leading: .standIn))
    try await page.settle(within: 30) { !written.placedPhotos.isEmpty }
    #expect(written.body == "本文\(BodyRecording.character)")
    #expect(written.placedPhotos == [BodyPhoto(id: kept, location: 2)])
    #expect(written.recordings == [])
  }

  /// Cancelled, the camera hands nothing on, and the page closes it.
  @Test func aCancelledCameraHandsNothingOn() async throws {
    let takingPhoto = Flag()
    var shown = 0
    var taken: [UIImage] = []
    let page = HostedPage(
      screen(takingPhoto, camera: .standIn(taking: nil) { shown += 1 }) { taken.append($0) })
    try await page.settle { !takingPhoto.on }
    #expect(shown == 1)
    #expect(taken.isEmpty)
    #expect(!takingPhoto.on)
  }
}

/// Whether the page's camera is open, starting just after it was tapped.
private final class Flag {
  var on = true
}

private func screen(
  _ takingPhoto: Flag, camera: Camera, photoTaken: @escaping (UIImage) -> Void
) -> WritingScreen {
  WritingScreen(
    writing: Writing(title: "間合いの調整", body: Writing.sampleBody), others: [], open: { _ in },
    edit: { _ in },
    photos: [],
    setting: .constant(.standard),
    typesetting: .constant(false),
    takingPhoto: Binding {
      takingPhoto.on
    } set: {
      takingPhoto.on = $0
    },
    camera: camera,
    photoTaken: {
      photoTaken($0)
      return nil
    }, leading: .standIn)
}
