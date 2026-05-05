import Foundation

public protocol ScheduledAction: AnyObject {
    func cancel()
}

public final class DeferredActionScheduler {
    public typealias Schedule = (_ delay: TimeInterval, _ action: @escaping () -> Void) -> ScheduledAction

    private let delay: TimeInterval
    private let schedule: Schedule
    private var pendingAction: ScheduledAction?
    private var pendingID: UUID?

    public init(
        delay: TimeInterval,
        schedule: @escaping Schedule = DeferredActionScheduler.dispatchMain
    ) {
        self.delay = delay
        self.schedule = schedule
    }

    deinit {
        cancel()
    }

    public func request(_ action: @escaping () -> Void) {
        cancel()

        let id = UUID()
        pendingID = id
        let scheduledAction = schedule(delay) { [weak self] in
            guard let self, self.pendingID == id else {
                return
            }

            self.pendingID = nil
            self.pendingAction = nil
            action()
        }
        pendingAction = scheduledAction
    }

    public func cancel() {
        pendingAction?.cancel()
        pendingAction = nil
        pendingID = nil
    }

    public static func dispatchMain(delay: TimeInterval, action: @escaping () -> Void) -> ScheduledAction {
        let workItem = DispatchWorkItem(block: action)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
        return workItem
    }
}

extension DispatchWorkItem: ScheduledAction {}
