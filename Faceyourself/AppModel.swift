import AVFoundation
import Combine
import FaceyourselfCore
import Foundation

enum CameraPermissionStatus: Equatable {
    case notDetermined
    case authorized
    case denied
    case restricted
    case unknown

    init(_ status: AVAuthorizationStatus) {
        switch status {
        case .notDetermined:
            self = .notDetermined
        case .authorized:
            self = .authorized
        case .denied:
            self = .denied
        case .restricted:
            self = .restricted
        @unknown default:
            self = .unknown
        }
    }

    var label: String {
        switch self {
        case .notDetermined:
            return "Not requested"
        case .authorized:
            return "Allowed"
        case .denied:
            return "Denied"
        case .restricted:
            return "Restricted"
        case .unknown:
            return "Unknown"
        }
    }
}

final class AppModel: ObservableObject {
    struct Actions {
        var showSetup: () -> Void = {}
        var closeSetup: () -> Void = {}
        var requestCameraAccess: () -> Void = {}
        var checkAutomation: () -> Void = {}
        var openAutomationSettings: () -> Void = {}
        var openSocialTestSite: () -> Void = {}
        var checkForUpdates: () -> Void = {}
        var showTestOverlay: () -> Void = {}
        var hideTestOverlay: () -> Void = {}
        var resetSocialCounter: () -> Void = {}
        var quit: () -> Void = {}
    }

    private static let hasSeenSetupKey = "Faceyourself.hasSeenSetup"
    private static let showDockIconKey = "Faceyourself.showDockIcon"

    let domainStore: DomainStore
    var actions = Actions()

    @Published var isPaused = false
    @Published var showDockIcon: Bool {
        didSet {
            UserDefaults.standard.set(showDockIcon, forKey: Self.showDockIconKey)
        }
    }

    @Published var isOverlayVisible = false
    @Published var monitorMessage = "Starting Faceyourself"
    @Published var lastObservedURL = ""
    @Published var automationMessage = "Not checked"
    @Published var cameraPermissionStatus = CameraPermissionStatus(
        AVCaptureDevice.authorizationStatus(for: .video)
    )

    var hasSeenSetup: Bool {
        UserDefaults.standard.bool(forKey: Self.hasSeenSetupKey)
    }

    init(domainStore: DomainStore) {
        self.domainStore = domainStore

        if UserDefaults.standard.object(forKey: Self.showDockIconKey) == nil {
            showDockIcon = true
        } else {
            showDockIcon = UserDefaults.standard.bool(forKey: Self.showDockIconKey)
        }
    }

    func markSetupSeen() {
        UserDefaults.standard.set(true, forKey: Self.hasSeenSetupKey)
    }
}
