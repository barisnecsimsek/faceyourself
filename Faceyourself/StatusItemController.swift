import AppKit
import Combine
import FaceyourselfCore

final class StatusItemController: NSObject, NSMenuDelegate {
    private let model: AppModel
    private let socialTimeCounter: SocialTimeCounter
    private let statusItem: NSStatusItem

    private let pauseItem = NSMenuItem(title: "Pause Detection", action: #selector(togglePause), keyEquivalent: "")
    private let dockIconItem = NSMenuItem(title: "Show in Dock", action: #selector(toggleDockIcon), keyEquivalent: "")
    private let socialTimeItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let resetSocialTimeItem = NSMenuItem(title: "Reset Timer", action: #selector(resetSocialCounter), keyEquivalent: "")
    private let settingsItem = NSMenuItem(title: "Settings...", action: #selector(openSettings), keyEquivalent: ",")
    private let checkUpdatesItem = NSMenuItem(title: "Check for Updates...", action: #selector(checkForUpdates), keyEquivalent: "")
    private let testOverlayItem = NSMenuItem(title: "Test Camera Overlay", action: #selector(testOverlay), keyEquivalent: "")
    private let hideOverlayItem = NSMenuItem(title: "Hide Camera Overlay", action: #selector(hideOverlay), keyEquivalent: "")
    private let statusMessageItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let lastURLItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let quitItem = NSMenuItem(title: "Quit Faceyourself", action: #selector(quit), keyEquivalent: "q")

    private var cancellables = Set<AnyCancellable>()

    init(model: AppModel, socialTimeCounter: SocialTimeCounter) {
        self.model = model
        self.socialTimeCounter = socialTimeCounter
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        configureStatusButton()
        configureMenu()
        bindModel()
        refresh()
    }

    private func configureStatusButton() {
        guard let button = statusItem.button else {
            return
        }

        button.title = "Faceyourself"
        button.imagePosition = .imageLeading
        button.toolTip = "Faceyourself"
    }

    private func configureMenu() {
        let menu = NSMenu()
        menu.delegate = self

        [
            pauseItem,
            dockIconItem,
            resetSocialTimeItem,
            settingsItem,
            checkUpdatesItem,
            testOverlayItem,
            hideOverlayItem,
            quitItem
        ].forEach { item in
            item.target = self
        }

        settingsItem.keyEquivalentModifierMask = [.command]
        quitItem.keyEquivalentModifierMask = [.command]

        statusMessageItem.isEnabled = false
        lastURLItem.isEnabled = false
        socialTimeItem.isEnabled = false

        menu.addItem(pauseItem)
        menu.addItem(dockIconItem)
        menu.addItem(.separator())
        menu.addItem(socialTimeItem)
        menu.addItem(resetSocialTimeItem)
        menu.addItem(.separator())
        menu.addItem(settingsItem)
        menu.addItem(checkUpdatesItem)
        menu.addItem(.separator())
        menu.addItem(testOverlayItem)
        menu.addItem(hideOverlayItem)
        menu.addItem(.separator())
        menu.addItem(statusMessageItem)
        menu.addItem(lastURLItem)
        menu.addItem(.separator())
        menu.addItem(quitItem)

        statusItem.menu = menu
    }

    private func bindModel() {
        model.$isPaused
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)

        model.$showDockIcon
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)

        model.$isOverlayVisible
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)

        model.$monitorMessage
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)

        model.$lastObservedURL
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)

        socialTimeCounter.$elapsedSeconds
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.refresh() }
            .store(in: &cancellables)
    }

    func menuWillOpen(_ menu: NSMenu) {
        refresh()
    }

    private func refresh() {
        refreshStatusButton()
        refreshMenuItems()
    }

    private func refreshStatusButton() {
        guard let button = statusItem.button else {
            return
        }

        let symbolName: String
        let accessibilityDescription: String

        if model.isPaused {
            symbolName = "eye.slash"
            accessibilityDescription = "Faceyourself paused"
        } else if model.isOverlayVisible {
            symbolName = "video.fill"
            accessibilityDescription = "Faceyourself camera overlay visible"
        } else {
            symbolName = "camera.viewfinder"
            accessibilityDescription = "Faceyourself running"
        }

        button.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: accessibilityDescription)
    }

    private func refreshMenuItems() {
        pauseItem.state = model.isPaused ? .on : .off
        dockIconItem.state = model.showDockIcon ? .on : .off
        hideOverlayItem.isEnabled = model.isOverlayVisible
        socialTimeItem.title = "Social Time \(Self.formattedElapsedTime(socialTimeCounter.elapsedSeconds))"
        statusMessageItem.title = model.monitorMessage

        if model.lastObservedURL.isEmpty {
            lastURLItem.isHidden = true
            lastURLItem.title = ""
        } else {
            lastURLItem.isHidden = false
            lastURLItem.title = model.lastObservedURL.truncatedMiddle(maxLength: 72)
        }
    }

    @objc private func togglePause() {
        model.isPaused.toggle()
    }

    @objc private func toggleDockIcon() {
        model.showDockIcon.toggle()
    }

    @objc private func openSettings() {
        model.actions.showSetup()
    }

    @objc private func checkForUpdates() {
        model.actions.checkForUpdates()
    }

    @objc private func testOverlay() {
        model.actions.showTestOverlay()
    }

    @objc private func hideOverlay() {
        model.actions.hideTestOverlay()
    }

    @objc private func resetSocialCounter() {
        model.actions.resetSocialCounter()
    }

    @objc private func quit() {
        model.actions.quit()
    }

    private static func formattedElapsedTime(_ totalSeconds: Int) -> String {
        let hours = totalSeconds / 3_600
        let minutes = (totalSeconds / 60) % 60
        let seconds = totalSeconds % 60

        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }
}

private extension String {
    func truncatedMiddle(maxLength: Int) -> String {
        guard count > maxLength, maxLength > 3 else {
            return self
        }

        let sideLength = (maxLength - 3) / 2
        return "\(prefix(sideLength))...\(suffix(sideLength))"
    }
}
