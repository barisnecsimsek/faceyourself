import AppKit
import AVFoundation
import Combine
import FaceyourselfCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    let appModel = AppModel(domainStore: DomainStore())

    private lazy var cameraController = CameraSessionController()
    private lazy var socialTimeCounter = SocialTimeCounter()
    private lazy var overlayController = NotchPanelController(
        cameraController: cameraController,
        socialTimeCounter: socialTimeCounter
    )
    private lazy var browserReader = AppleScriptBrowserURLReader()
    private lazy var monitor = SocialBrowsingMonitor(
        urlReader: browserReader,
        domainProvider: { [weak self] in
            self?.appModel.domainStore.domains ?? DomainMatcher.defaultDomains
        },
        activePollInterval: 3,
        idlePollInterval: 5
    )

    private var statusItemController: StatusItemController?
    private var setupWindowController: SetupWindowController?
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        configureActions()
        applyDockIconPreference(activate: false)
        statusItemController = StatusItemController(
            model: appModel,
            socialTimeCounter: socialTimeCounter
        )
        configureMonitor()
        configureSystemEventObservers()
        monitor.start()

        if !appModel.hasSeenSetup || appModel.showDockIcon {
            showSetupWindow()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSetupWindow()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor.stop()
        socialTimeCounter.pause()
        cameraController.stop()
        overlayController.hide(stopCameraImmediately: true)
    }

    private func configureActions() {
        appModel.actions = AppModel.Actions(
            showSetup: { [weak self] in self?.showSetupWindow() },
            closeSetup: { [weak self] in self?.setupWindowController?.close() },
            requestCameraAccess: { [weak self] in self?.requestCameraAccess() },
            checkAutomation: { [weak self] in self?.checkAutomation() },
            openAutomationSettings: { [weak self] in self?.openAutomationPrivacySettings() },
            openSocialTestSite: { [weak self] in self?.openSocialTestSite() },
            checkForUpdates: { [weak self] in self?.checkForUpdates() },
            showTestOverlay: { [weak self] in self?.overlayController.show(preferredBounds: nil) },
            hideTestOverlay: { [weak self] in self?.overlayController.hide() },
            resetSocialCounter: { [weak self] in self?.socialTimeCounter.reset() },
            quit: { NSApp.terminate(nil) }
        )

        appModel.$isPaused
            .removeDuplicates()
            .sink { [weak self] isPaused in
                guard let self else {
                    return
                }

                self.monitor.setPaused(isPaused)
                if isPaused {
                    self.overlayController.hide(stopCameraImmediately: true)
                    self.cameraController.stop()
                }
            }
            .store(in: &cancellables)

        appModel.$showDockIcon
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] _ in
                self?.applyDockIconPreference(activate: true)
            }
            .store(in: &cancellables)
    }

    private func configureSystemEventObservers() {
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.recoverFromScreenEnvironmentChange()
            }
            .store(in: &cancellables)

        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didWakeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.recoverFromScreenEnvironmentChange()
            }
            .store(in: &cancellables)

        NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.screensDidWakeNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.recoverFromScreenEnvironmentChange()
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.refreshCameraPermissionStatus()
            }
            .store(in: &cancellables)

        let workspaceNotifications = NSWorkspace.shared.notificationCenter
        workspaceNotifications.publisher(for: NSWorkspace.didActivateApplicationNotification)
            .merge(with: workspaceNotifications.publisher(for: NSWorkspace.didDeactivateApplicationNotification))
            .receive(on: DispatchQueue.main)
            .throttle(for: .milliseconds(100), scheduler: DispatchQueue.main, latest: true)
            .sink { [weak self] _ in
                self?.monitor.poll()
            }
            .store(in: &cancellables)
    }

    private func configureMonitor() {
        monitor.onDecision = { [weak self] decision in
            self?.performOnMain {
                self?.handle(decision)
            }
        }

        monitor.onSnapshot = { [weak self] snapshot in
            self?.performOnMain {
                self?.appModel.monitorMessage = snapshot.message
                self?.appModel.lastObservedURL = snapshot.reading.urlString ?? ""
                self?.appModel.isOverlayVisible = snapshot.isShowing
            }
        }
    }

    private func handle(_ decision: MonitorDecision) {
        switch decision {
        case .show(let reading):
            overlayController.show(preferredBounds: reading.windowBounds)
        case .refresh(let reading):
            overlayController.refresh(preferredBounds: reading.windowBounds)
        case .hide:
            overlayController.hide()
        case .keep:
            break
        }
    }

    private func performOnMain(_ work: @escaping () -> Void) {
        if Thread.isMainThread {
            work()
        } else {
            DispatchQueue.main.async(execute: work)
        }
    }

    private func recoverFromScreenEnvironmentChange() {
        cameraController.rebuildForCurrentHardware()
        overlayController.screenConfigurationDidChange()
        monitor.poll()
    }

    private func showSetupWindow() {
        if setupWindowController == nil {
            setupWindowController = SetupWindowController(
                model: appModel,
                socialTimeCounter: socialTimeCounter
            )
        }

        setupWindowController?.show()
        NSApp.activate(ignoringOtherApps: true)
    }

    private func applyDockIconPreference(activate: Bool) {
        NSApp.setActivationPolicy(appModel.showDockIcon ? .regular : .accessory)

        if activate, appModel.showDockIcon {
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func requestCameraAccess() {
        let currentStatus = AVCaptureDevice.authorizationStatus(for: .video)

        guard currentStatus == .notDetermined else {
            refreshCameraPermissionStatus()

            if currentStatus == .denied || currentStatus == .restricted {
                openCameraPrivacySettings()
            }

            return
        }

        cameraController.requestAccess { [weak self] _ in
            self?.refreshCameraPermissionStatus()
        }
    }

    private func refreshCameraPermissionStatus() {
        appModel.cameraPermissionStatus = CameraPermissionStatus(
            AVCaptureDevice.authorizationStatus(for: .video)
        )
    }

    private func openCameraPrivacySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") else {
            return
        }

        NSWorkspace.shared.open(url)
    }

    private func openAutomationPrivacySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") else {
            return
        }

        NSWorkspace.shared.open(url)
    }

    private func openSocialTestSite() {
        guard let url = URL(string: "https://x.com/") else {
            return
        }

        appModel.automationMessage = "Opening x.com. Allow browser automation if macOS asks, then verify browser."
        NSWorkspace.shared.open(url)

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.25) { [weak self] in
            self?.checkAutomation()
        }
    }

    private func checkForUpdates() {
        guard let url = URL(string: "https://github.com/keryilmaz/faceyourself/releases") else {
            return
        }

        NSWorkspace.shared.open(url)
    }

    private func checkAutomation() {
        // Immediate feedback so the button never looks dead while the
        // AppleScript runs on a background queue.
        appModel.automationMessage = "Checking browser automation…"

        let runningBrowsers = NSWorkspace.shared.runningApplications.compactMap {
            SupportedBrowser(bundleIdentifier: $0.bundleIdentifier, displayName: $0.localizedName)
        }

        guard let browser = runningBrowsers.first else {
            // Surface what *is* running to make "nothing happens" diagnosable.
            let runningNames = NSWorkspace.shared.runningApplications
                .compactMap { $0.localizedName }
                .joined(separator: ", ")
            appModel.automationMessage = "No supported browser detected. Open Safari, Chrome, Arc, Brave, Edge, or Comet, then check again. (Running: \(runningNames))"
            return
        }

        // Run off the main thread so the UI never freezes, and so the macOS
        // Automation prompt can appear.
        browserReader.readURL(for: browser) { [weak self] reading in
            guard let self else { return }

            if let errorMessage = reading.errorMessage {
                self.appModel.automationMessage = "Needs browser automation permission for \(browser.displayName): \(errorMessage)"
            } else if let resolved = reading.browser {
                self.appModel.automationMessage = "Automation can read \(resolved.displayName)."
            } else {
                self.appModel.automationMessage = "Could not read \(browser.displayName). Make sure a window is open, then check again."
            }
        }
    }
}
