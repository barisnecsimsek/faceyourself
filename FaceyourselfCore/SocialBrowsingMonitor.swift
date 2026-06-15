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
    private let activePollInterval: TimeInterval
    private let idlePollInterval: TimeInterval
    private let hideDelay: TimeInterval

    private var timer: Timer?
    private var isRunning = false
    private var isPollInFlight = false
    private var shouldPollAgainAfterInFlight = false
    private var pollAttemptID = 0
    private var lastNonMatchingAt: Date?
    private var isShowing = false
    private var isPaused = false

    public init(
        urlReader: BrowserURLReading,
        domainProvider: @escaping () -> [String],
        matcher: DomainMatcher = DomainMatcher(),
        pollInterval: TimeInterval = 0.5,
        activePollInterval: TimeInterval? = nil,
        idlePollInterval: TimeInterval? = nil,
        hideDelay: TimeInterval = 0.8
    ) {
        self.urlReader = urlReader
        self.domainProvider = domainProvider
        self.matcher = matcher
        self.activePollInterval = activePollInterval ?? pollInterval
        self.idlePollInterval = idlePollInterval ?? max(1.5, pollInterval)
        self.hideDelay = hideDelay
    }

    public func start() {
        stopTimerOnly()
        isRunning = true
        poll()
    }

    public func stop() {
        isRunning = false
        stopTimerOnly()
        isPollInFlight = false
        shouldPollAgainAfterInFlight = false
        pollAttemptID += 1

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
        stopTimerOnly()

        if let asyncReader = urlReader as? AsyncBrowserURLReading {
            return pollAsync(with: asyncReader, now: now)
        }

        let reading = urlReader.currentActiveBrowser()
        let decision = finish(reading: reading, now: now)
        scheduleNextPoll(after: nextInterval(after: reading))
        return decision
    }

    @discardableResult
    public func tick(now: Date = Date()) -> MonitorDecision {
        if isPaused {
            let reading = BrowserReading.unsupported()
            return decide(reading: reading, now: now)
        }

        let reading = urlReader.currentActiveBrowser()
        return decide(reading: reading, now: now)
    }

    func nextInterval(after reading: BrowserReading) -> TimeInterval {
        // Poll quickly while a configured site is detected (overlay showing),
        // and back off while idle (no match) to keep CPU low.
        isShowing ? activePollInterval : idlePollInterval
    }

    private func pollAsync(with asyncReader: AsyncBrowserURLReading, now: Date) -> MonitorDecision {
        if isPaused {
            let reading = BrowserReading.unsupported()
            let decision = finish(reading: reading, now: now)
            scheduleNextPoll(after: nextInterval(after: reading))
            return decision
        }

        guard !isPollInFlight else {
            shouldPollAgainAfterInFlight = true
            return .keep
        }

        isPollInFlight = true
        pollAttemptID += 1
        let attemptID = pollAttemptID
        asyncReader.currentActiveBrowser { [weak self] reading in
            DispatchQueue.main.async {
                guard let self, self.pollAttemptID == attemptID else {
                    return
                }

                self.isPollInFlight = false
                _ = self.finish(reading: reading, now: Date())

                if self.shouldPollAgainAfterInFlight {
                    self.shouldPollAgainAfterInFlight = false
                    _ = self.poll()
                    return
                }

                self.scheduleNextPoll(after: self.nextInterval(after: reading))
            }
        }

        return .keep
    }

    @discardableResult
    private func finish(reading: BrowserReading, now: Date) -> MonitorDecision {
        let decision = decide(reading: reading, now: now)
        onDecision?(decision)
        return decision
    }

    @discardableResult
    private func decide(reading: BrowserReading, now: Date) -> MonitorDecision {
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

    private func scheduleNextPoll(after interval: TimeInterval) {
        guard isRunning else {
            return
        }

        stopTimerOnly()

        let timer = Timer(timeInterval: interval, repeats: false) { [weak self] _ in
            self?.poll()
        }

        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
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
