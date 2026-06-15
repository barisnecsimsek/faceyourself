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
    private let socialTimeCounter: SocialTimeCounter
    private let cameraStopScheduler: DeferredActionScheduler
    private let panelSize = CGSize(width: 360, height: 230)
    private let expandedTopOffset: CGFloat = 78
    private let collapsedTopOffset: CGFloat = 32
    private let collapsedScale = CGSize(width: 0.16, height: 0.06)
    private let expandedScale = CGSize(width: 1, height: 1)
    private let showDuration: TimeInterval = 0.24
    private let hideDuration: TimeInterval = 0.18
    private let repositionDuration: TimeInterval = 0.18

    private var panel: NSPanel?
    private var state: VisibilityState = .hidden
    private var latestFrames: OverlayFrames?
    private var lastPreferredBounds: BrowserWindowBounds?
    private var shouldStopCameraImmediatelyAfterCurrentHide = false
    private var animationGeneration = 0

    init(
        cameraController: CameraSessionController,
        socialTimeCounter: SocialTimeCounter,
        cameraStopScheduler: DeferredActionScheduler = DeferredActionScheduler(delay: 2)
    ) {
        self.cameraController = cameraController
        self.socialTimeCounter = socialTimeCounter
        self.cameraStopScheduler = cameraStopScheduler
    }

    func show(preferredBounds: BrowserWindowBounds?) {
        cameraStopScheduler.cancel()
        shouldStopCameraImmediatelyAfterCurrentHide = false

        let panel = makePanelIfNeeded()
        lastPreferredBounds = preferredBounds
        let frames = overlayFrames(preferredBounds: preferredBounds)
        latestFrames = frames
        cameraController.start()

        switch state {
        case .hidden:
            beginShowAnimation(panel, frames: frames)
        case .hiding:
            beginShowAnimation(panel, frames: frames)
        case .showing:
            break
        case .visible:
            repositionIfNeeded(panel, to: frames.expanded)
        }
    }

    func refresh(preferredBounds: BrowserWindowBounds?) {
        lastPreferredBounds = preferredBounds
        let frames = overlayFrames(preferredBounds: preferredBounds)
        latestFrames = frames

        guard let panel else {
            return
        }

        switch state {
        case .hidden, .hiding, .showing:
            break
        case .visible:
            repositionIfNeeded(panel, to: frames.expanded)
        }
    }

    func hide(stopCameraImmediately: Bool = false) {
        if stopCameraImmediately {
            cameraStopScheduler.cancel()
            shouldStopCameraImmediatelyAfterCurrentHide = true
        }

        guard let panel else {
            cameraController.stop()
            return
        }

        guard state != .hidden, state != .hiding else {
            if stopCameraImmediately || state == .hidden {
                cameraController.stop()
            }

            return
        }

        let frames = latestFrames ?? overlayFrames(preferredBounds: nil)
        beginHideAnimation(panel, frames: frames, stopCameraImmediately: stopCameraImmediately)
    }

    func screenConfigurationDidChange() {
        let frames = overlayFrames(preferredBounds: lastPreferredBounds)
        latestFrames = frames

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
                socialTimeCounter: socialTimeCounter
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
        socialTimeCounter.start()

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

    private func beginHideAnimation(
        _ panel: NSPanel,
        frames: OverlayFrames,
        stopCameraImmediately: Bool
    ) {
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
            self.socialTimeCounter.pause()

            let shouldStopImmediately = stopCameraImmediately || self.shouldStopCameraImmediatelyAfterCurrentHide
            self.shouldStopCameraImmediatelyAfterCurrentHide = false

            if shouldStopImmediately {
                self.cameraStopScheduler.cancel()
                self.cameraController.stop()
            } else {
                self.cameraStopScheduler.request { [weak self] in
                    self?.cameraController.stop()
                }
            }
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
    @ObservedObject var socialTimeCounter: SocialTimeCounter

    @State private var nudgeDeck = NudgeDeck()
    @State private var nudgeText = ""
    @State private var nudgeRotationTask: Task<Void, Never>?

    private let timeFormatter = OverlayTimeFormatter()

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
        .onAppear(perform: startNudgeRotation)
        .onDisappear(perform: stopNudgeRotation)
    }

    private var timerOverlay: some View {
        VStack {
            Spacer()

            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black.opacity(0.2), location: 0.28),
                    .init(color: .black.opacity(0.74), location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 82)
            .overlay(alignment: .bottom) {
                VStack(spacing: 6) {
                    AirportText(
                        text: formattedElapsedTime,
                        font: .system(size: 11, weight: .medium, design: .monospaced),
                        tracking: 1.1,
                        duration: 0.22
                    )
                    .foregroundStyle(.white.opacity(0.96))
                    .lineLimit(1)

                    AirportText(
                        text: nudgeText,
                        font: .system(size: 8.5, weight: .regular, design: .monospaced),
                        tracking: 1.05,
                        duration: 0.58
                    )
                    .foregroundStyle(.white.opacity(0.62))
                    .lineLimit(3)
                    .minimumScaleFactor(0.9)
                    .fixedSize(horizontal: false, vertical: true)
                }
                .multilineTextAlignment(.center)
                .shadow(color: .black.opacity(0.5), radius: 4, x: 0, y: 2)
                .padding(.horizontal, 18)
                .padding(.bottom, 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var formattedElapsedTime: String {
        timeFormatter.string(fromElapsedSeconds: socialTimeCounter.elapsedSeconds)
    }

    private func startNudgeRotation() {
        nudgeRotationTask?.cancel()

        if nudgeText.isEmpty {
            nudgeText = nudgeDeck.next()
        }

        nudgeRotationTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: randomNudgeInterval())

                if Task.isCancelled {
                    return
                }

                nudgeText = nudgeDeck.next()
            }
        }
    }

    private func stopNudgeRotation() {
        nudgeRotationTask?.cancel()
        nudgeRotationTask = nil
    }

    private func randomNudgeInterval() -> UInt64 {
        UInt64(Double.random(in: 10...15) * 1_000_000_000)
    }
}

private struct AirportText: View {
    let text: String
    let font: Font
    let tracking: CGFloat
    let duration: TimeInterval

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var renderedText = ""
    @State private var animationTask: Task<Void, Never>?

    private let model = AirportScrambleModel()
    private let glyphs = AirportScrambleModel.defaultGlyphs

    var body: some View {
        Text(renderedText.isEmpty ? text : renderedText)
            .font(font)
            .monospacedDigit()
            .kerning(tracking)
            .onAppear {
                renderedText = text
            }
            .onDisappear {
                animationTask?.cancel()
                animationTask = nil
            }
            .onChange(of: text) { _, newText in
                animate(to: newText)
            }
    }

    private func animate(to newText: String) {
        animationTask?.cancel()

        guard !reduceMotion, renderedText != newText else {
            renderedText = newText
            return
        }

        let previousText = renderedText.isEmpty ? text : renderedText
        let stepCount = max(1, Int(duration * 30))
        let frameDelay = UInt64(1_000_000_000 / 30)

        animationTask = Task { @MainActor in
            for step in 0..<stepCount {
                if Task.isCancelled {
                    return
                }

                let progress = Double(step) / Double(stepCount)
                renderedText = model.displayText(
                    previous: previousText,
                    target: newText,
                    progress: progress,
                    randomCharacter: randomGlyph
                )

                try? await Task.sleep(nanoseconds: frameDelay)
            }

            if !Task.isCancelled {
                renderedText = newText
            }
        }
    }

    private func randomGlyph(for _: Int) -> Character {
        glyphs.randomElement() ?? "#"
    }
}
