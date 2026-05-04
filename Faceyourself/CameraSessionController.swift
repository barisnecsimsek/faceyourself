import AVFoundation
import Combine
import Foundation

final class CameraSessionController: ObservableObject {
    let session = AVCaptureSession()

    private let sessionQueue = DispatchQueue(label: "com.faceyourself.camera.session")
    private var isConfigured = false

    func requestAccess(completion: @escaping (AVAuthorizationStatus) -> Void) {
        let currentStatus = AVCaptureDevice.authorizationStatus(for: .video)

        guard currentStatus == .notDetermined else {
            completion(currentStatus)
            return
        }

        AVCaptureDevice.requestAccess(for: .video) { _ in
            DispatchQueue.main.async {
                completion(AVCaptureDevice.authorizationStatus(for: .video))
            }
        }
    }

    func start() {
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else {
            return
        }

        sessionQueue.async { [weak self] in
            guard let self, self.configureIfNeeded(), !self.session.isRunning else {
                return
            }

            self.session.startRunning()
        }
    }

    func stop() {
        sessionQueue.async { [weak self] in
            guard let self, self.session.isRunning else {
                return
            }

            self.session.stopRunning()
        }
    }

    private func configureIfNeeded() -> Bool {
        guard !isConfigured else {
            return true
        }

        session.beginConfiguration()
        defer { session.commitConfiguration() }

        if session.canSetSessionPreset(.medium) {
            session.sessionPreset = .medium
        }

        guard
            let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .unspecified)
                ?? AVCaptureDevice.default(for: .video),
            let input = try? AVCaptureDeviceInput(device: camera),
            session.canAddInput(input)
        else {
            return false
        }

        session.addInput(input)
        isConfigured = true
        return true
    }
}
