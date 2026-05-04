import Foundation

public enum MonitorDecision: Equatable {
    case show(BrowserReading)
    case refresh(BrowserReading)
    case hide
    case keep
}

public struct MonitorSnapshot: Equatable {
    public let reading: BrowserReading
    public let isMatching: Bool
    public let isShowing: Bool
    public let message: String
}

public final class SocialBrowsingMonitor {
    public var onDecision: ((MonitorDecision) -> Void)?
    public var onSnapshot: ((MonitorSnapshot) -> Void)?

    private let urlReader: BrowserURLReading
    private let domainProvider: () -> [String]
    private let matcher: DomainMatcher
    private let pollInterval: TimeInterval
    private let hideDelay: TimeInterval

    private var timer: Timer?
    private var lastNonMatchingAt: Date?
    private var isShowing = false
    private var isPaused = false

    public init(
        urlReader: BrowserURLReading,
        domainProvider: @escaping () -> [String],
        matcher: DomainMatcher = DomainMatcher(),
        pollInterval: TimeInterval = 1,
        hideDelay: TimeInterval = 1.5
    ) {
        self.urlReader = urlReader
        self.domainProvider = domainProvider
        self.matcher = matcher
        self.pollInterval = pollInterval
        self.hideDelay = hideDelay
    }

    public func start() {
        stopTimerOnly()
        poll()

        let timer = Timer(timeInterval: pollInterval, repeats: true) { [weak self] _ in
            self?.poll()
        }

        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    public func stop() {
        stopTimerOnly()
        if isShowing {
            isShowing = false
            onDecision?(.hide)
        }
    }

    public func setPaused(_ isPaused: Bool) {
        self.isPaused = isPaused
        if isPaused, isShowing {
            isShowing = false
            lastNonMatchingAt = nil
            onDecision?(.hide)
        }
    }

    @discardableResult
    public func poll(now: Date = Date()) -> MonitorDecision {
        let decision = tick(now: now)
        onDecision?(decision)
        return decision
    }

    @discardableResult
    public func tick(now: Date = Date()) -> MonitorDecision {
        if isPaused {
            let reading = BrowserReading.unsupported()
            emitSnapshot(reading: reading, isMatching: false)
            return .keep
        }

        let reading = urlReader.currentActiveBrowser()
        let isMatching = reading.urlString.map {
            matcher.matches(urlString: $0, domains: domainProvider())
        } ?? false

        if isMatching {
            lastNonMatchingAt = nil
            let decision: MonitorDecision = isShowing ? .refresh(reading) : .show(reading)
            isShowing = true
            emitSnapshot(reading: reading, isMatching: true)
            return decision
        }

        if isShowing {
            if lastNonMatchingAt == nil {
                lastNonMatchingAt = now
            }

            if let lastNonMatchingAt, now.timeIntervalSince(lastNonMatchingAt) >= hideDelay {
                self.lastNonMatchingAt = nil
                isShowing = false
                emitSnapshot(reading: reading, isMatching: false)
                return .hide
            }
        }

        emitSnapshot(reading: reading, isMatching: false)
        return .keep
    }

    private func stopTimerOnly() {
        timer?.invalidate()
        timer = nil
    }

    private func emitSnapshot(reading: BrowserReading, isMatching: Bool) {
        let message: String

        if isPaused {
            message = "Detection paused"
        } else if let errorMessage = reading.errorMessage {
            message = "Browser automation issue: \(errorMessage)"
        } else if isMatching, let browser = reading.browser {
            message = "Showing on \(browser.displayName)"
        } else if reading.browser == nil {
            message = "Waiting for a supported browser"
        } else {
            message = "Waiting for a configured social site"
        }

        onSnapshot?(
            MonitorSnapshot(
                reading: reading,
                isMatching: isMatching,
                isShowing: isShowing,
                message: message
            )
        )
    }
}
