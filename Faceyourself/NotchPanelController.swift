import AppKit
import AVFoundation
import FaceyourselfCore
import SwiftUI

final class NotchPanelController {
    private let cameraController: CameraSessionController
    private let panelSize = CGSize(width: 220, height: 84)
    private var panel: NSPanel?

    init(cameraController: CameraSessionController) {
        self.cameraController = cameraController
    }

    func show(preferredBounds: BrowserWindowBounds?) {
        let panel = makePanelIfNeeded()
        position(panel, preferredBounds: preferredBounds)
        panel.orderFrontRegardless()
        cameraController.start()
    }

    func hide() {
        panel?.orderOut(nil)
        cameraController.stop()
    }

    private func makePanelIfNeeded() -> NSPanel {
        if let panel {
            return panel
        }

        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]
        panel.contentViewController = NSHostingController(
            rootView: OverlayCameraView(session: cameraController.session)
        )

        self.panel = panel
        return panel
    }

    private func position(_ panel: NSPanel, preferredBounds: BrowserWindowBounds?) {
        let screen = screen(for: preferredBounds) ?? screenContainingMouse() ?? NSScreen.main ?? NSScreen.screens.first
        guard let screen else {
            return
        }

        let x = screen.frame.midX - panelSize.width / 2
        let y = screen.frame.maxY - panelSize.height - 8
        panel.setFrame(NSRect(x: x, y: y, width: panelSize.width, height: panelSize.height), display: true)
    }

    private func screen(for bounds: BrowserWindowBounds?) -> NSScreen? {
        guard let bounds else {
            return nil
        }

        let maxY = NSScreen.screens.map(\.frame.maxY).max() ?? 0
        let topLeftCenter = CGPoint(
            x: (bounds.left + bounds.right) / 2,
            y: (bounds.top + bounds.bottom) / 2
        )
        let cocoaPoint = CGPoint(x: topLeftCenter.x, y: maxY - topLeftCenter.y)

        return NSScreen.screens.first { screen in
            screen.frame.contains(cocoaPoint)
        }
    }

    private func screenContainingMouse() -> NSScreen? {
        let mouseLocation = NSEvent.mouseLocation
        return NSScreen.screens.first { screen in
            screen.frame.contains(mouseLocation)
        }
    }
}

private struct OverlayCameraView: View {
    let session: AVCaptureSession

    var body: some View {
        CameraPreviewView(session: session)
            .scaleEffect(x: -1, y: 1)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(.white.opacity(0.18), lineWidth: 1)
            }
            .background {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(.black.opacity(0.92))
            }
            .padding(4)
            .frame(width: 220, height: 84)
    }
}
