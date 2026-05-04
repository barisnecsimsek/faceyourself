import AppKit
import SwiftUI

final class SetupWindowController: NSWindowController {
    init(model: AppModel) {
        let hostingController = NSHostingController(
            rootView: SetupView(model: model, domainStore: model.domainStore)
        )

        let window = NSWindow(contentViewController: hostingController)
        window.title = "Faceyourself Settings"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 520, height: 620))
        window.center()

        super.init(window: window)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show() {
        window?.center()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
