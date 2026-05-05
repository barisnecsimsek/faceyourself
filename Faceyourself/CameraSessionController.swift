import AVFoundation
import Combine
import Foundation
import os

enum CameraSessionState: Equatable {
    case idle
    case requestingPermission
    case starting
    case running
    case denied
    case restricted
    case unavailable
    case waitingForCamera(String)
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
        case .waitingForCamera(let message):
            return message
        case .failed(let message):
            return message
        }
    }
}

final class CameraSessionController: NSObject, ObservableObject {
    let session = AVCaptureSession()
    @Published private(set) var state: CameraSessionState

    private let logger = Logger(subsystem: "com.faceyourself.Faceyourself", category: "Camera")
    private let sessionQueue = DispatchQueue(label: "com.faceyourself.camera.session")
    private let startTimeout: TimeInterval = 4
    private let retryInterval: TimeInterval = 2.5

    private var isConfigured = false
    private var wantsRunning = false
    private var activeCameraUniqueID: String?
    private var failedCameraUniqueIDs = Set<String>()
    private var startAttemptID = 0
    private var retryTimer: Timer?
    private var notificationObservers: [NSObjectProtocol] = []
    private var observesSystemPreferredCamera = false
    private var systemPreferredCameraObservationContext = 0

    override init() {
        state = Self.initialState()
        super.init()

        observeCaptureHardwareChanges()
        observeSystemPreferredCameraChanges()
    }

    deinit {
        if observesSystemPreferredCamera {
            AVCaptureDevice.self.removeObserver(
                self,
                forKeyPath: Self.systemPreferredCameraKeyPath,
                context: &systemPreferredCameraObservationContext
            )
        }

        notificationObservers.forEach(NotificationCenter.default.removeObserver)
    }

    override func observeValue(
        forKeyPath keyPath: String?,
        of object: Any?,
        change: [NSKeyValueChangeKey: Any]?,
        context: UnsafeMutableRawPointer?
    ) {
        if context == &systemPreferredCameraObservationContext {
            DispatchQueue.main.async { [weak self] in
                self?.rebuildForCurrentHardware(restartIfWanted: true)
            }
            return
        }

        super.observeValue(forKeyPath: keyPath, of: object, change: change, context: context)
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
        wantsRunning = true
        failedCameraUniqueIDs.removeAll()

        guard state != .requestingPermission, state != .starting, state != .running else {
            return
        }

        if case .waitingForCamera = state {
            scheduleRetryTimer()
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
            beginCaptureStart()
        case .denied:
            state = .denied
        case .restricted:
            state = .restricted
        @unknown default:
            state = .failed("Unknown camera permission state")
        }
    }

    func stop() {
        wantsRunning = false
        startAttemptID += 1
        cancelRetryTimer()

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

    func rebuildForCurrentHardware(restartIfWanted: Bool = false) {
        let shouldRestart = wantsRunning
            && (restartIfWanted || state == .running || state == .starting || state.isWaitingForCamera)

        failedCameraUniqueIDs.removeAll()

        if shouldRestart {
            state = .starting
        }

        startAttemptID += 1
        let rebuildAttemptID = startAttemptID
        cancelRetryTimer()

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
            self.activeCameraUniqueID = nil
            self.session.commitConfiguration()

            DispatchQueue.main.async {
                guard self.startAttemptID == rebuildAttemptID else {
                    return
                }

                if shouldRestart {
                    self.beginCaptureStart()
                } else if AVCaptureDevice.authorizationStatus(for: .video) == .authorized,
                          !self.wantsRunning,
                          self.state != .starting,
                          self.state != .running {
                    self.state = .idle
                }
            }
        }
    }

    private func beginCaptureStart() {
        cancelRetryTimer()
        startAttemptID += 1
        let attemptID = startAttemptID
        state = .starting
        scheduleStartTimeout(for: attemptID)

        sessionQueue.async { [weak self] in
            guard let self else {
                return
            }

            guard self.configureIfNeeded() else {
                DispatchQueue.main.async {
                    guard self.wantsRunning, self.startAttemptID == attemptID else {
                        return
                    }

                    self.state = .unavailable
                }
                return
            }

            guard !self.session.isRunning else {
                DispatchQueue.main.async {
                    guard self.wantsRunning, self.startAttemptID == attemptID else {
                        return
                    }

                    self.state = .running
                }
                return
            }

            self.session.startRunning()

            let canTryFallbackCamera: Bool
            if !self.session.isRunning, let activeCameraUniqueID = self.activeCameraUniqueID {
                self.logger.error("Camera failed to start; trying fallback camera. deviceID=\(activeCameraUniqueID, privacy: .public)")
                self.failedCameraUniqueIDs.insert(activeCameraUniqueID)
                self.clearCurrentConfiguration()
                canTryFallbackCamera = self.hasAvailableCameraCandidate
            } else {
                canTryFallbackCamera = false
            }

            DispatchQueue.main.async {
                guard self.wantsRunning, self.startAttemptID == attemptID else {
                    return
                }

                if self.session.isRunning {
                    self.state = .running
                } else if canTryFallbackCamera {
                    self.beginCaptureStart()
                } else {
                    self.enterWaitingForCamera("Camera is currently in use by another app")
                }
            }
        }
    }

    private func scheduleStartTimeout(for attemptID: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + startTimeout) { [weak self] in
            guard
                let self,
                self.wantsRunning,
                self.startAttemptID == attemptID,
                self.state == .starting
            else {
                return
            }

            self.enterWaitingForCamera("Camera is currently in use by another app")
        }
    }

    private func enterWaitingForCamera(_ message: String) {
        guard wantsRunning else {
            return
        }

        state = .waitingForCamera(message)
        scheduleRetryTimer()
    }

    private func scheduleRetryTimer() {
        guard wantsRunning, retryTimer == nil else {
            return
        }

        let timer = Timer(timeInterval: retryInterval, repeats: true) { [weak self] _ in
            self?.retryCameraStartIfNeeded()
        }
        RunLoop.main.add(timer, forMode: .common)
        retryTimer = timer
    }

    private func retryCameraStartIfNeeded() {
        guard wantsRunning else {
            cancelRetryTimer()
            return
        }

        guard state.isWaitingForCamera else {
            cancelRetryTimer()
            return
        }

        failedCameraUniqueIDs.removeAll()
        rebuildForCurrentHardware(restartIfWanted: true)
    }

    private func cancelRetryTimer() {
        retryTimer?.invalidate()
        retryTimer = nil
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

        for camera in cameraCandidates() where !failedCameraUniqueIDs.contains(camera.uniqueID) {
            let input: AVCaptureDeviceInput
            do {
                input = try AVCaptureDeviceInput(device: camera)
            } catch {
                logger.error("Could not create camera input for \(camera.localizedName, privacy: .public): \(String(describing: error), privacy: .public)")
                failedCameraUniqueIDs.insert(camera.uniqueID)
                continue
            }

            guard session.canAddInput(input) else {
                logger.error("Capture session rejected camera input for \(camera.localizedName, privacy: .public)")
                failedCameraUniqueIDs.insert(camera.uniqueID)
                continue
            }

            session.addInput(input)
            activeCameraUniqueID = camera.uniqueID
            isConfigured = true
            logger.info("Configured camera: \(camera.localizedName, privacy: .public)")
            return true
        }

        activeCameraUniqueID = nil
        return false
    }

    private var hasAvailableCameraCandidate: Bool {
        cameraCandidates().contains { !failedCameraUniqueIDs.contains($0.uniqueID) }
    }

    private func cameraCandidates() -> [AVCaptureDevice] {
        var devices: [AVCaptureDevice] = []

        append(AVCaptureDevice.default(for: .video), to: &devices)

        if #available(macOS 13.0, *) {
            append(AVCaptureDevice.systemPreferredCamera, to: &devices)
        }

        append(
            AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .unspecified),
            to: &devices
        )

        let discoverySession = AVCaptureDevice.DiscoverySession(
            deviceTypes: [
                .external,
                .builtInWideAngleCamera,
                .continuityCamera,
                .deskViewCamera
            ],
            mediaType: .video,
            position: .unspecified
        )

        discoverySession.devices.forEach { append($0, to: &devices) }
        return devices
    }

    private func append(_ device: AVCaptureDevice?, to devices: inout [AVCaptureDevice]) {
        guard let device, !devices.contains(where: { $0.uniqueID == device.uniqueID }) else {
            return
        }

        devices.append(device)
    }

    private func clearCurrentConfiguration() {
        if session.isRunning {
            session.stopRunning()
        }

        session.beginConfiguration()
        session.inputs.forEach { input in
            session.removeInput(input)
        }
        isConfigured = false
        activeCameraUniqueID = nil
        session.commitConfiguration()
    }

    private func observeCaptureHardwareChanges() {
        let center = NotificationCenter.default

        notificationObservers.append(
            center.addObserver(
                forName: AVCaptureDevice.wasConnectedNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.rebuildForCurrentHardware(restartIfWanted: true)
            }
        )

        notificationObservers.append(
            center.addObserver(
                forName: AVCaptureDevice.wasDisconnectedNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.rebuildForCurrentHardware(restartIfWanted: true)
            }
        )

        notificationObservers.append(
            center.addObserver(
                forName: AVCaptureSession.wasInterruptedNotification,
                object: session,
                queue: .main
            ) { [weak self] _ in
                self?.enterWaitingForCamera("Camera is currently in use by another app")
            }
        )

        notificationObservers.append(
            center.addObserver(
                forName: AVCaptureSession.interruptionEndedNotification,
                object: session,
                queue: .main
            ) { [weak self] _ in
                guard self?.wantsRunning == true else {
                    return
                }

                self?.rebuildForCurrentHardware(restartIfWanted: true)
            }
        )

        notificationObservers.append(
            center.addObserver(
                forName: AVCaptureSession.runtimeErrorNotification,
                object: session,
                queue: .main
            ) { [weak self] _ in
                self?.enterWaitingForCamera("Camera is temporarily unavailable")
            }
        )
    }

    private func observeSystemPreferredCameraChanges() {
        guard #available(macOS 13.0, *) else {
            return
        }

        AVCaptureDevice.self.addObserver(
            self,
            forKeyPath: Self.systemPreferredCameraKeyPath,
            options: [.new],
            context: &systemPreferredCameraObservationContext
        )
        observesSystemPreferredCamera = true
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

    private static func initialState() -> CameraSessionState {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            return .idle
        case .notDetermined:
            return .idle
        case .denied:
            return .denied
        case .restricted:
            return .restricted
        @unknown default:
            return .failed("Unknown camera permission state")
        }
    }

    private static let systemPreferredCameraKeyPath = "systemPreferredCamera"
}

private extension CameraSessionState {
    var isWaitingForCamera: Bool {
        if case .waitingForCamera = self {
            return true
        }

        return false
    }
}
