import AppKit
import AVFoundation
import FaceyourselfCore
import QuartzCore
import SwiftUI

final class NotchPanelController {
    private enum VisibilityState {
        case hidden
        case showing
        case visible
        case hiding
    }

    private struct OverlayFrames {
        let expanded: NSRect
        let collapsed: NSRect
    }

    private let cameraController: CameraSessionController
    private let panelSize = CGSize(width: 360, height: 230)
    private let expandedTopOffset: CGFloat = 78
    private let collapsedCenterTopOffset: CGFloat = 34
    private let collapsedScale: CGFloat = 0.18
    private let showDuration: TimeInterval = 0.36
    private let hideDuration: TimeInterval = 0.24
    private let repositionDuration: TimeInterval = 0.18

    private var panel: NSPanel?
    private var state: VisibilityState = .hidden
    private var latestFrames: OverlayFrames?
    private var animationGeneration = 0

    init(cameraController: CameraSessionController) {
        self.cameraController = cameraController
    }

    func show(preferredBounds: BrowserWindowBounds?) {
        let panel = makePanelIfNeeded()
        let frames = overlayFrames(preferredBounds: preferredBounds)
        latestFrames = frames
        cameraController.start()

        switch state {
        case .hidden, .hiding:
            beginShowAnimation(panel, frames: frames)
        case .showing:
            break
        case .visible:
            repositionIfNeeded(panel, to: frames.expanded)
        }
    }

    func hide() {
        guard let panel else {
            cameraController.stop()
            return
        }

        guard state != .hidden, state != .hiding else {
            return
        }

        let frames = latestFrames ?? overlayFrames(preferredBounds: nil)
        beginHideAnimation(panel, frames: frames)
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
        panel.hasShadow = false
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
        panel.contentView?.wantsLayer = true
        panel.contentView?.layer?.allowsEdgeAntialiasing = true

        self.panel = panel
        return panel
    }

    private func beginShowAnimation(_ panel: NSPanel, frames: OverlayFrames) {
        animationGeneration += 1
        let generation = animationGeneration
        state = .showing

        panel.setFrame(frames.collapsed, display: true)
        configureContentLayer(panel, scale: collapsedScale, opacity: 0)
        panel.orderFrontRegardless()
        animateContentLayer(
            panel,
            toScale: 1,
            toOpacity: 1,
            duration: showDuration,
            timingFunction: Self.expandingTimingFunction
        )

        animatePanel(
            panel,
            to: frames.expanded,
            duration: showDuration,
            timingFunction: Self.expandingTimingFunction
        ) { [weak self] in
            guard let self, generation == self.animationGeneration else {
                return
            }

            self.state = .visible
            panel.setFrame(frames.expanded, display: true)
            self.configureContentLayer(panel, scale: 1, opacity: 1)
        }
    }

    private func beginHideAnimation(_ panel: NSPanel, frames: OverlayFrames) {
        animationGeneration += 1
        let generation = animationGeneration
        state = .hiding

        animateContentLayer(
            panel,
            toScale: collapsedScale,
            toOpacity: 0,
            duration: hideDuration,
            timingFunction: Self.collapsingTimingFunction
        )

        animatePanel(
            panel,
            to: frames.collapsed,
            duration: hideDuration,
            timingFunction: Self.collapsingTimingFunction
        ) { [weak self] in
            guard let self, generation == self.animationGeneration else {
                return
            }

            panel.orderOut(nil)
            panel.setFrame(frames.expanded, display: false)
            self.configureContentLayer(panel, scale: 1, opacity: 1)
            self.state = .hidden
            self.cameraController.stop()
        }
    }

    private func repositionIfNeeded(_ panel: NSPanel, to frame: NSRect) {
        guard !panel.frame.isNearlyEqual(to: frame) else {
            return
        }

        animationGeneration += 1
        animatePanel(
            panel,
            to: frame,
            duration: repositionDuration,
            timingFunction: Self.repositionTimingFunction
        ) { [weak panel] in
            panel?.setFrame(frame, display: true)
        }
    }

    private func animatePanel(
        _ panel: NSPanel,
        to frame: NSRect,
        duration: TimeInterval,
        timingFunction: CAMediaTimingFunction,
        completion: @escaping () -> Void
    ) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            context.timingFunction = timingFunction
            context.allowsImplicitAnimation = true
            panel.animator().setFrame(frame, display: true)
        } completionHandler: {
            completion()
        }
    }

    private func configureContentLayer(_ panel: NSPanel, scale: CGFloat, opacity: Float) {
        guard let layer = panel.contentView?.layer else {
            return
        }

        layer.removeAnimation(forKey: Self.scaleAnimationKey)
        layer.removeAnimation(forKey: Self.opacityAnimationKey)
        layer.transform = CATransform3DMakeScale(scale, scale, 1)
        layer.opacity = opacity
    }

    private func animateContentLayer(
        _ panel: NSPanel,
        toScale: CGFloat,
        toOpacity: Float,
        duration: TimeInterval,
        timingFunction: CAMediaTimingFunction
    ) {
        guard let layer = panel.contentView?.layer else {
            return
        }

        let fromScale = layer.presentation()?.currentScale ?? layer.currentScale
        let fromOpacity = layer.presentation()?.opacity ?? layer.opacity

        let scaleAnimation = CABasicAnimation(keyPath: "transform")
        scaleAnimation.fromValue = CATransform3DMakeScale(fromScale, fromScale, 1)
        scaleAnimation.toValue = CATransform3DMakeScale(toScale, toScale, 1)
        scaleAnimation.duration = duration
        scaleAnimation.timingFunction = timingFunction

        let opacityAnimation = CABasicAnimation(keyPath: "opacity")
        opacityAnimation.fromValue = fromOpacity
        opacityAnimation.toValue = toOpacity
        opacityAnimation.duration = duration
        opacityAnimation.timingFunction = timingFunction

        layer.transform = CATransform3DMakeScale(toScale, toScale, 1)
        layer.opacity = toOpacity
        layer.add(scaleAnimation, forKey: Self.scaleAnimationKey)
        layer.add(opacityAnimation, forKey: Self.opacityAnimationKey)
    }

    private func overlayFrames(preferredBounds: BrowserWindowBounds?) -> OverlayFrames {
        let screen = screen(for: preferredBounds) ?? screenContainingMouse() ?? NSScreen.main ?? NSScreen.screens.first
        guard let screen else {
            let fallbackFrame = NSRect(origin: .zero, size: panelSize)
            return OverlayFrames(expanded: fallbackFrame, collapsed: fallbackFrame)
        }

        let x = screen.frame.midX - panelSize.width / 2
        let y = screen.frame.maxY - panelSize.height - expandedTopOffset
        let expanded = NSRect(x: x, y: y, width: panelSize.width, height: panelSize.height)
        let collapsedCenter = CGPoint(
            x: expanded.midX,
            y: screen.frame.maxY - collapsedCenterTopOffset
        )
        let collapsed = NSRect(
            x: collapsedCenter.x - panelSize.width / 2,
            y: collapsedCenter.y - panelSize.height / 2,
            width: panelSize.width,
            height: panelSize.height
        )

        return OverlayFrames(expanded: expanded, collapsed: collapsed)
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

    private static let scaleAnimationKey = "faceyourself.overlay.scale"
    private static let opacityAnimationKey = "faceyourself.overlay.opacity"

    private static let expandingTimingFunction = CAMediaTimingFunction(controlPoints: 0.18, 0.95, 0.22, 1)
    private static let collapsingTimingFunction = CAMediaTimingFunction(controlPoints: 0.36, 0, 0.66, 0.2)
    private static let repositionTimingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0, 0, 1)
}

private extension CALayer {
    var currentScale: CGFloat {
        let xScale = CGFloat(transform.m11)
        let ySkew = CGFloat(transform.m12)
        let scale = sqrt((xScale * xScale) + (ySkew * ySkew))
        return scale.isFinite && scale > 0 ? scale : 1
    }
}

private extension NSRect {
    func isNearlyEqual(to other: NSRect, tolerance: CGFloat = 0.5) -> Bool {
        abs(origin.x - other.origin.x) <= tolerance
            && abs(origin.y - other.origin.y) <= tolerance
            && abs(size.width - other.size.width) <= tolerance
            && abs(size.height - other.size.height) <= tolerance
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
