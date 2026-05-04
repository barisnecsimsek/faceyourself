import AppKit
import FaceyourselfCore
import SwiftUI

final class SetupWindowController: NSWindowController {
    init(model: AppModel, socialTimeCounter: SocialTimeCounter) {
        let hostingController = NSHostingController(
            rootView: SetupView(
                model: model,
                domainStore: model.domainStore,
                socialTimeCounter: socialTimeCounter
            )
        )

        let window = NSWindow(contentViewController: hostingController)
        window.title = "Faceyourself Settings"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.isReleasedWhenClosed = false
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.backgroundColor = NSColor(red: 0.13, green: 0.13, blue: 0.13, alpha: 1)
        window.setContentSize(NSSize(width: 700, height: 620))
        window.minSize = NSSize(width: 660, height: 560)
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
