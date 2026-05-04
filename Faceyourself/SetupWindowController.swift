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
        window.backgroundColor = NSColor(red: 0.05, green: 0.052, blue: 0.058, alpha: 1)
        window.setContentSize(NSSize(width: 760, height: 640))
        window.minSize = NSSize(width: 720, height: 600)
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
