import XCTest
@testable import FaceyourselfCore

final class DeferredActionSchedulerTests: XCTestCase {
    func testCancelBeforeFireSuppressesAction() {
        let manualScheduler = ManualDeferredScheduler()
        let scheduler = DeferredActionScheduler(delay: 2, schedule: manualScheduler.schedule)
        var fireCount = 0

        scheduler.request {
            fireCount += 1
        }
        scheduler.cancel()
        manualScheduler.fireAll()

        XCTAssertEqual(fireCount, 0)
    }

    func testFireCallsActionOnce() {
        let manualScheduler = ManualDeferredScheduler()
        let scheduler = DeferredActionScheduler(delay: 2, schedule: manualScheduler.schedule)
        var fireCount = 0

        scheduler.request {
            fireCount += 1
        }
        manualScheduler.fireAll()
        manualScheduler.fireAll()

        XCTAssertEqual(fireCount, 1)
    }

    func testRequestReplacesPriorAction() {
        let manualScheduler = ManualDeferredScheduler()
        let scheduler = DeferredActionScheduler(delay: 2, schedule: manualScheduler.schedule)
        var events: [String] = []

        scheduler.request {
            events.append("first")
        }
        scheduler.request {
            events.append("second")
        }
        manualScheduler.fireAll()

        XCTAssertEqual(events, ["second"])
    }
}

private final class ManualDeferredScheduler {
    private var actions: [ManualScheduledAction] = []

    func schedule(delay: TimeInterval, action: @escaping () -> Void) -> ScheduledAction {
        let scheduledAction = ManualScheduledAction(action: action)
        actions.append(scheduledAction)
        return scheduledAction
    }

    func fireAll() {
        let pendingActions = actions
        actions.removeAll()
        pendingActions.forEach { $0.fire() }
    }
}

private final class ManualScheduledAction: ScheduledAction {
    private let action: () -> Void
    private var isCancelled = false
    private var hasFired = false

    init(action: @escaping () -> Void) {
        self.action = action
    }

    func cancel() {
        isCancelled = true
    }

    func fire() {
        guard !isCancelled, !hasFired else {
            return
        }

        hasFired = true
        action()
    }
}
