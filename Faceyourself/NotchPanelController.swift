import AppKit
import AVFoundation
import FaceyourselfCore
import SwiftUI

final class NotchPanelController {
    private let cameraController: CameraSessionController
    private let panelSize = CGSize(width: 360, height: 230)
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
            rootView: OverlayCameraView(cameraController: cameraController)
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
        let y = screen.frame.maxY - panelSize.height - 78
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
    @ObservedObject var cameraController: CameraSessionController

    var body: some View {
        ZStack {
            CameraPreviewView(session: cameraController.session)
                .scaleEffect(x: -1, y: 1)

            if let message = cameraController.state.overlayMessage {
                VStack(spacing: 10) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 28, weight: .semibold))
                    Text(message)
                        .font(.system(size: 14, weight: .medium))
                        .multilineTextAlignment(.center)
                }
                .foregroundStyle(.white.opacity(0.9))
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.black.opacity(0.7))
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(.white.opacity(0.72), lineWidth: 2)
        }
        .shadow(color: .black.opacity(0.55), radius: 18, x: 0, y: 8)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(.black.opacity(0.96))
        }
        .padding(2)
        .frame(width: 360, height: 230)
    }
}
