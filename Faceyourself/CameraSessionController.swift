import AVFoundation
import Combine
import Foundation

enum CameraSessionState: Equatable {
    case idle
    case requestingPermission
    case starting
    case running
    case denied
    case restricted
    case unavailable
    case failed(String)

    var overlayMessage: String? {
        switch self {
        case .idle:
            return nil
        case .requestingPermission:
            return "Waiting for camera permission"
        case .starting:
            return "Starting camera"
        case .running:
            return nil
        case .denied:
            return "Camera access is denied"
        case .restricted:
            return "Camera access is restricted"
        case .unavailable:
            return "No camera found"
        case .failed(let message):
            return message
        }
    }
}

final class CameraSessionController: ObservableObject {
    let session = AVCaptureSession()
    @Published private(set) var state: CameraSessionState

    private let sessionQueue = DispatchQueue(label: "com.faceyourself.camera.session")
    private var isConfigured = false
    private var notificationObservers: [NSObjectProtocol] = []

    init() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            state = .idle
        case .notDetermined:
            state = .idle
        case .denied:
            state = .denied
        case .restricted:
            state = .restricted
        @unknown default:
            state = .failed("Unknown camera permission state")
        }

        observeCaptureHardwareChanges()
    }

    deinit {
        notificationObservers.forEach(NotificationCenter.default.removeObserver)
    }

    func requestAccess(completion: @escaping (AVAuthorizationStatus) -> Void) {
        let currentStatus = AVCaptureDevice.authorizationStatus(for: .video)

        guard currentStatus == .notDetermined else {
            updateState(for: currentStatus)
            completion(currentStatus)
            return
        }

        state = .requestingPermission
        AVCaptureDevice.requestAccess(for: .video) { _ in
            DispatchQueue.main.async {
                let status = AVCaptureDevice.authorizationStatus(for: .video)
                self.updateState(for: status)
                completion(status)
            }
        }
    }

    func start() {
        guard state != .requestingPermission, state != .starting, state != .running else {
            return
        }

        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .notDetermined:
            requestAccess { [weak self] status in
                guard status == .authorized else {
                    return
                }

                self?.start()
            }
            return
        case .authorized:
            state = .starting
        case .denied:
            state = .denied
            return
        case .restricted:
            state = .restricted
            return
        @unknown default:
            state = .failed("Unknown camera permission state")
            return
        }

        sessionQueue.async { [weak self] in
            guard let self else {
                return
            }

            guard self.configureIfNeeded() else {
                DispatchQueue.main.async {
                    self.state = .unavailable
                }
                return
            }

            guard !self.session.isRunning else {
                DispatchQueue.main.async {
                    self.state = .running
                }
                return
            }

            self.session.startRunning()
            DispatchQueue.main.async {
                self.state = self.session.isRunning ? .running : .failed("Camera did not start")
            }
        }
    }

    func stop() {
        sessionQueue.async { [weak self] in
            guard let self else {
                return
            }

            if self.session.isRunning {
                self.session.stopRunning()
            }

            DispatchQueue.main.async {
                if AVCaptureDevice.authorizationStatus(for: .video) == .authorized {
                    self.state = .idle
                }
            }
        }
    }

    func rebuildForCurrentHardware() {
        let shouldRestart = state == .running || state == .starting

        if shouldRestart {
            state = .starting
        }

        sessionQueue.async { [weak self] in
            guard let self else {
                return
            }

            if self.session.isRunning {
                self.session.stopRunning()
            }

            self.session.beginConfiguration()
            self.session.inputs.forEach { input in
                self.session.removeInput(input)
            }
            self.isConfigured = false
            self.session.commitConfiguration()

            DispatchQueue.main.async {
                if shouldRestart {
                    self.start()
                } else if AVCaptureDevice.authorizationStatus(for: .video) == .authorized,
                          self.state != .starting,
                          self.state != .running {
                    self.state = .idle
                }
            }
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

    private func observeCaptureHardwareChanges() {
        let center = NotificationCenter.default

        notificationObservers.append(
            center.addObserver(
                forName: AVCaptureDevice.wasDisconnectedNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.rebuildForCurrentHardware()
            }
        )

        notificationObservers.append(
            center.addObserver(
                forName: AVCaptureSession.runtimeErrorNotification,
                object: session,
                queue: .main
            ) { [weak self] _ in
                self?.rebuildForCurrentHardware()
            }
        )
    }

    private func updateState(for status: AVAuthorizationStatus) {
        switch status {
        case .authorized:
            state = .idle
        case .notDetermined:
            state = .idle
        case .denied:
            state = .denied
        case .restricted:
            state = .restricted
        @unknown default:
            state = .failed("Unknown camera permission state")
        }
    }
}
