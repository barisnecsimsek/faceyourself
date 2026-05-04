import Combine
import Foundation

public final class SocialTimeCounter: ObservableObject {
    public static let elapsedSecondsKey = "Faceyourself.socialElapsedSeconds"

    @Published public private(set) var elapsedSeconds: Int

    private let defaults: UserDefaults
    private let now: () -> Date

    private var committedElapsedSeconds: Int
    private var activeStartDate: Date?
    private var timerCancellable: AnyCancellable?

    public init(
        defaults: UserDefaults = .standard,
        now: @escaping () -> Date = Date.init
    ) {
        self.defaults = defaults
        self.now = now

        let savedElapsedSeconds = max(0, defaults.integer(forKey: Self.elapsedSecondsKey))
        committedElapsedSeconds = savedElapsedSeconds
        elapsedSeconds = savedElapsedSeconds
    }

    public var isRunning: Bool {
        activeStartDate != nil
    }

    public func start() {
        guard activeStartDate == nil else {
            updateElapsedSeconds()
            return
        }

        activeStartDate = now()
        updateElapsedSeconds()

        timerCancellable?.cancel()
        timerCancellable = Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.updateElapsedSeconds()
            }
    }

    public func pause() {
        guard activeStartDate != nil else {
            persist(elapsedSeconds)
            return
        }

        updateElapsedSeconds()
        committedElapsedSeconds = elapsedSeconds
        activeStartDate = nil

        timerCancellable?.cancel()
        timerCancellable = nil
        persist(committedElapsedSeconds)
    }

    public func reset() {
        committedElapsedSeconds = 0
        elapsedSeconds = 0
        persist(0)

        if activeStartDate != nil {
            activeStartDate = now()
        }
    }

    private func updateElapsedSeconds() {
        let sessionElapsedSeconds: Int
        if let activeStartDate {
            sessionElapsedSeconds = max(0, Int(now().timeIntervalSince(activeStartDate)))
        } else {
            sessionElapsedSeconds = 0
        }

        elapsedSeconds = committedElapsedSeconds + sessionElapsedSeconds
        persist(elapsedSeconds)
    }

    private func persist(_ elapsedSeconds: Int) {
        defaults.set(max(0, elapsedSeconds), forKey: Self.elapsedSecondsKey)
    }
}
