import AppKit
import AVFoundation
import Combine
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
    private let sessionTimer = OverlaySessionTimer()
    private let panelSize = CGSize(width: 360, height: 230)
    private let expandedTopOffset: CGFloat = 78
    private let collapsedTopOffset: CGFloat = 32
    private let collapsedScale = CGSize(width: 0.16, height: 0.06)
    private let expandedScale = CGSize(width: 1, height: 1)
    private let showDuration: TimeInterval = 0.42
    private let hideDuration: TimeInterval = 0.3
    private let repositionDuration: TimeInterval = 0.18

    private var panel: NSPanel?
    private var state: VisibilityState = .hidden
    private var latestFrames: OverlayFrames?
    private var pendingShowFrames: OverlayFrames?
    private var lastPreferredBounds: BrowserWindowBounds?
    private var animationGeneration = 0
    private var cancellables = Set<AnyCancellable>()

    init(cameraController: CameraSessionController) {
        self.cameraController = cameraController

        cameraController.$state
            .receive(on: DispatchQueue.main)
            .sink { [weak self] cameraState in
                self?.handleCameraState(cameraState)
            }
            .store(in: &cancellables)
    }

    func show(preferredBounds: BrowserWindowBounds?) {
        let panel = makePanelIfNeeded()
        lastPreferredBounds = preferredBounds
        let frames = overlayFrames(preferredBounds: preferredBounds)
        latestFrames = frames
        cameraController.start()

        switch state {
        case .hidden:
            guard cameraController.state.isReadyForOverlayDisplay else {
                pendingShowFrames = frames
                return
            }

            pendingShowFrames = nil
            beginShowAnimation(panel, frames: frames)
        case .hiding:
            pendingShowFrames = nil
            beginShowAnimation(panel, frames: frames)
        case .showing:
            break
        case .visible:
            repositionIfNeeded(panel, to: frames.expanded)
        }
    }

    func hide() {
        guard let panel else {
            pendingShowFrames = nil
            cameraController.stop()
            return
        }

        pendingShowFrames = nil

        guard state != .hidden, state != .hiding else {
            if state == .hidden {
                cameraController.stop()
            }

            return
        }

        let frames = latestFrames ?? overlayFrames(preferredBounds: nil)
        beginHideAnimation(panel, frames: frames)
    }

    func screenConfigurationDidChange() {
        let frames = overlayFrames(preferredBounds: lastPreferredBounds)
        latestFrames = frames

        if pendingShowFrames != nil {
            pendingShowFrames = frames
        }

        guard let panel else {
            return
        }

        switch state {
        case .hidden:
            panel.setFrame(frames.expanded, display: false)
        case .showing, .visible:
            animationGeneration += 1
            panel.orderFrontRegardless()
            panel.setFrame(frames.expanded, display: true)
            prepareContentLayer(panel)
            configureContentLayer(panel, scale: expandedScale, opacity: 1)
            state = .visible
        case .hiding:
            panel.setFrame(frames.collapsed, display: true)
        }
    }

    private func handleCameraState(_ cameraState: CameraSessionState) {
        guard let frames = pendingShowFrames, cameraState.isReadyForOverlayDisplay else {
            return
        }

        pendingShowFrames = nil
        beginShowAnimation(makePanelIfNeeded(), frames: frames)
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
            rootView: OverlayCameraView(
                cameraController: cameraController,
                sessionTimer: sessionTimer
            )
        )
        panel.contentView?.wantsLayer = true
        panel.contentView?.layer?.allowsEdgeAntialiasing = true
        panel.contentView?.layer?.backgroundColor = NSColor.clear.cgColor

        self.panel = panel
        return panel
    }

    private func beginShowAnimation(_ panel: NSPanel, frames: OverlayFrames) {
        animationGeneration += 1
        let generation = animationGeneration
        state = .showing
        sessionTimer.start()

        panel.setFrame(frames.collapsed, display: true)
        prepareContentLayer(panel)
        configureContentLayer(panel, scale: collapsedScale, opacity: 0)
        panel.orderFrontRegardless()
        animateContentLayer(
            panel,
            toScale: expandedScale,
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
            self.prepareContentLayer(panel)
            self.configureContentLayer(panel, scale: self.expandedScale, opacity: 1)
        }
    }

    private func beginHideAnimation(_ panel: NSPanel, frames: OverlayFrames) {
        animationGeneration += 1
        let generation = animationGeneration
        state = .hiding

        prepareContentLayer(panel)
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
            self.prepareContentLayer(panel)
            self.configureContentLayer(panel, scale: self.expandedScale, opacity: 1)
            self.state = .hidden
            self.sessionTimer.stopAndReset()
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

    private func prepareContentLayer(_ panel: NSPanel) {
        guard let contentView = panel.contentView, let layer = contentView.layer else {
            return
        }

        contentView.layoutSubtreeIfNeeded()

        let preservedFrame = layer.frame
        let topAnchorY: CGFloat = contentView.isFlipped ? 0 : 1

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.anchorPoint = CGPoint(x: 0.5, y: topAnchorY)
        layer.frame = preservedFrame
        layer.backgroundColor = NSColor.clear.cgColor
        CATransaction.commit()
    }

    private func configureContentLayer(_ panel: NSPanel, scale: CGSize, opacity: Float) {
        guard let layer = panel.contentView?.layer else {
            return
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.removeAnimation(forKey: Self.scaleAnimationKey)
        layer.removeAnimation(forKey: Self.opacityAnimationKey)
        layer.transform = CATransform3DMakeScale(scale.width, scale.height, 1)
        layer.opacity = opacity
        CATransaction.commit()
    }

    private func animateContentLayer(
        _ panel: NSPanel,
        toScale: CGSize,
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
        scaleAnimation.fromValue = CATransform3DMakeScale(fromScale.width, fromScale.height, 1)
        scaleAnimation.toValue = CATransform3DMakeScale(toScale.width, toScale.height, 1)
        scaleAnimation.duration = duration
        scaleAnimation.timingFunction = timingFunction

        let opacityAnimation = CABasicAnimation(keyPath: "opacity")
        opacityAnimation.fromValue = fromOpacity
        opacityAnimation.toValue = toOpacity
        opacityAnimation.duration = duration
        opacityAnimation.timingFunction = timingFunction

        layer.transform = CATransform3DMakeScale(toScale.width, toScale.height, 1)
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

        let x = clamped(
            screen.frame.midX - panelSize.width / 2,
            min: screen.frame.minX,
            max: screen.frame.maxX - panelSize.width
        )
        let y = clamped(
            screen.frame.maxY - panelSize.height - expandedTopOffset,
            min: screen.frame.minY,
            max: screen.frame.maxY - panelSize.height
        )
        let expanded = NSRect(x: x, y: y, width: panelSize.width, height: panelSize.height)
        let collapsedTopY = clamped(
            screen.frame.maxY - collapsedTopOffset,
            min: screen.frame.minY + panelSize.height,
            max: screen.frame.maxY
        )
        let collapsed = NSRect(
            x: x,
            y: collapsedTopY - panelSize.height,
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

        if let screen = NSScreen.screens.first(where: { screen in
            screen.frame.contains(cocoaPoint)
        }) {
            return screen
        }

        return NSScreen.screens.first { screen in
            screen.frame.contains(topLeftCenter)
        }
    }

    private func screenContainingMouse() -> NSScreen? {
        let mouseLocation = NSEvent.mouseLocation
        return NSScreen.screens.first { screen in
            screen.frame.contains(mouseLocation)
        }
    }

    private func clamped(_ value: CGFloat, min: CGFloat, max: CGFloat) -> CGFloat {
        guard min <= max else {
            return min
        }

        return Swift.max(min, Swift.min(value, max))
    }

    private static let scaleAnimationKey = "faceyourself.overlay.scale"
    private static let opacityAnimationKey = "faceyourself.overlay.opacity"

    private static let expandingTimingFunction = CAMediaTimingFunction(controlPoints: 0.18, 0.95, 0.22, 1)
    private static let collapsingTimingFunction = CAMediaTimingFunction(controlPoints: 0.36, 0, 0.66, 0.2)
    private static let repositionTimingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0, 0, 1)
}

private final class OverlaySessionTimer: ObservableObject {
    @Published private(set) var elapsedSeconds = 0

    private var startDate: Date?
    private var timerCancellable: AnyCancellable?

    func start() {
        guard startDate == nil else {
            updateElapsedSeconds()
            return
        }

        startDate = Date()
        updateElapsedSeconds()
        timerCancellable = Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.updateElapsedSeconds()
            }
    }

    func stopAndReset() {
        timerCancellable?.cancel()
        timerCancellable = nil
        startDate = nil
        elapsedSeconds = 0
    }

    private func updateElapsedSeconds() {
        guard let startDate else {
            elapsedSeconds = 0
            return
        }

        elapsedSeconds = max(0, Int(Date().timeIntervalSince(startDate)))
    }
}

private extension CALayer {
    var currentScale: CGSize {
        let xScale = CGFloat(transform.m11)
        let ySkew = CGFloat(transform.m12)
        let x = sqrt((xScale * xScale) + (ySkew * ySkew))

        let xSkew = CGFloat(transform.m21)
        let yScale = CGFloat(transform.m22)
        let y = sqrt((xSkew * xSkew) + (yScale * yScale))

        return CGSize(
            width: x.isFinite && x > 0 ? x : 1,
            height: y.isFinite && y > 0 ? y : 1
        )
    }
}

private extension CameraSessionState {
    var isReadyForOverlayDisplay: Bool {
        switch self {
        case .running, .denied, .restricted, .unavailable, .waitingForCamera, .failed:
            return true
        case .idle, .requestingPermission, .starting:
            return false
        }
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
    @ObservedObject var sessionTimer: OverlaySessionTimer

    var body: some View {
        ZStack {
            CameraPreviewView(session: cameraController.session)
                .scaleEffect(x: -1, y: 1)

            timerOverlay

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
        .frame(width: 360, height: 230)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .shadow(color: .black.opacity(0.32), radius: 14, x: 0, y: 7)
    }

    private var timerOverlay: some View {
        VStack {
            Spacer()

            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black.opacity(0.34), location: 0.42),
                    .init(color: .black.opacity(0.7), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 86)
            .overlay(alignment: .bottom) {
                Text(formattedElapsedTime)
                    .font(.system(size: 34, weight: .light, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.96))
                    .shadow(color: .black.opacity(0.42), radius: 5, x: 0, y: 2)
                    .padding(.bottom, 18)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .allowsHitTesting(false)
    }

    private var formattedElapsedTime: String {
        let totalSeconds = sessionTimer.elapsedSeconds
        let hours = totalSeconds / 3_600
        let minutes = (totalSeconds / 60) % 60
        let seconds = totalSeconds % 60

        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }
}
