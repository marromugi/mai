import AVFoundation
import SwiftUI
import UIKit

/// The camera's screen: its view on a rounded card over a blurred page, a close button and
/// a button that turns the camera around above it, the flash's button in the card's corner, and
/// the shutter below.
struct CameraScreen: View {
  let taken: (UIImage) -> Void
  let cancelled: () -> Void
  @State private var camera = CameraSession()

  private static let side: CGFloat = 48

  var body: some View {
    VStack(spacing: 16) {
      HStack {
        Button(action: cancelled) { icon("xmark") }
          .accessibilityLabel("閉じる")
        Spacer()
        Text("写真を撮る")
          .font(.system(size: 17, weight: .semibold))
          .foregroundStyle(Color.palette(\.label))
        Spacer()
        Button(action: camera.turnAround) { icon("arrow.triangle.2.circlepath") }
          .accessibilityLabel("カメラを切り替える")
          .disabled(!camera.isReady)
      }
      card
      Button {
        camera.take(taken)
      } label: {
        Circle()
          .fill(Color.palette(\.label))
          .padding(7)
          .frame(width: 76, height: 76)
          .contentShape(.circle)
          .glassEffect(.regular.interactive(), in: .circle)
      }
      .accessibilityLabel("撮影")
      .disabled(!camera.isReady)
      .padding(.top, 4)
    }
    .buttonStyle(.plain)
    .padding(.horizontal, 16)
    .padding(.top, 8)
    .padding(.bottom, 12)
    .background {
      Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
    }
    .presentationBackground(.clear)
    .task { await camera.start() }
    .onDisappear(perform: camera.stop)
  }

  private var card: some View {
    ZStack(alignment: .bottomTrailing) {
      Color.black
      if camera.isReady {
        CameraPreview(session: camera.session)
      } else if camera.isRefused {
        Text("設定でカメラの使用を許可してください")
          .font(.system(size: 15))
          .foregroundStyle(.white.opacity(0.7))
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
      Button {
        camera.flash.toggle()
      } label: {
        icon(camera.flash ? "bolt.fill" : "bolt.slash")
          .contentTransition(.symbolEffect(.replace))
          .environment(\.colorScheme, .dark)
      }
      .accessibilityLabel(camera.flash ? "フラッシュを切る" : "フラッシュを使う")
      .disabled(!camera.isReady)
      .padding(14)
    }
    .clipShape(.rect(cornerRadius: 32))
    .shadow(color: .black.opacity(0.18), radius: 18, y: 8)
  }

  private func icon(_ name: String) -> some View {
    Image(systemName: name)
      .font(.system(size: 18, weight: .medium))
      .foregroundStyle(Color.palette(\.label))
      .frame(width: Self.side, height: Self.side)
      .contentShape(.circle)
      .glassEffect(.regular.interactive(), in: .circle)
  }
}

private nonisolated struct Unchecked<Value>: @unchecked Sendable {
  let value: Value
}

/// The device's camera, taking one photo at a time.
@MainActor @Observable
final class CameraSession: NSObject, AVCapturePhotoCaptureDelegate {
  @ObservationIgnored let session = AVCaptureSession()
  @ObservationIgnored private let output = AVCapturePhotoOutput()
  @ObservationIgnored private var taken: ((UIImage) -> Void)?
  private var position = AVCaptureDevice.Position.back
  private(set) var isReady = false
  private(set) var isRefused = false
  var flash = false

  func start() async {
    guard await AVCaptureDevice.requestAccess(for: .video) else {
      isRefused = true
      return
    }
    session.sessionPreset = .photo
    guard connect(position), session.canAddOutput(output) else { return }
    session.addOutput(output)
    let session = Unchecked(value: session)
    await Task.detached { session.value.startRunning() }.value
    isReady = true
  }

  func stop() {
    let session = Unchecked(value: session)
    Task.detached { session.value.stopRunning() }
  }

  func turnAround() {
    let other: AVCaptureDevice.Position = position == .back ? .front : .back
    session.beginConfiguration()
    let old = session.inputs
    old.forEach(session.removeInput)
    if connect(other) {
      position = other
    } else {
      old.forEach(session.addInput)
    }
    session.commitConfiguration()
  }

  func take(_ taken: @escaping (UIImage) -> Void) {
    guard self.taken == nil else { return }
    self.taken = taken
    let settings = AVCapturePhotoSettings()
    if output.supportedFlashModes.contains(.on) { settings.flashMode = flash ? .on : .off }
    output.capturePhoto(with: settings, delegate: self)
  }

  /// Puts the camera facing `position` in the session, or returns false where there is none.
  private func connect(_ position: AVCaptureDevice.Position) -> Bool {
    guard
      let device = AVCaptureDevice.default(
        .builtInWideAngleCamera, for: .video, position: position),
      let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input)
    else { return false }
    session.addInput(input)
    return true
  }

  nonisolated func photoOutput(
    _ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?
  ) {
    let data = photo.fileDataRepresentation()
    Task { @MainActor in
      let taken = self.taken
      self.taken = nil
      guard let data, let image = UIImage(data: data) else { return }
      taken?(image)
    }
  }
}

/// What `session`'s camera sees, filling the view.
private struct CameraPreview: UIViewRepresentable {
  let session: AVCaptureSession

  final class Layered: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
  }

  func makeUIView(context: Context) -> Layered {
    let view = Layered()
    guard let layer = view.layer as? AVCaptureVideoPreviewLayer else { return view }
    layer.session = session
    layer.videoGravity = .resizeAspectFill
    return view
  }

  func updateUIView(_ view: Layered, context: Context) {}
}
