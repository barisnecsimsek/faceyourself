import XCTest
@testable import FaceyourselfCore

final class SocialTimeCounterTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var now = Date(timeIntervalSince1970: 1_000)

    override func setUp() {
        super.setUp()
        suiteName = "FaceyourselfTests.SocialTimeCounter.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
        now = Date(timeIntervalSince1970: 1_000)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testCounterContinuesFromSavedElapsedTime() {
        defaults.set(125, forKey: SocialTimeCounter.elapsedSecondsKey)

        let counter = makeCounter()
        XCTAssertEqual(counter.elapsedSeconds, 125)

        counter.start()
        now = now.addingTimeInterval(35)
        counter.pause()

        XCTAssertEqual(counter.elapsedSeconds, 160)
        XCTAssertEqual(defaults.integer(forKey: SocialTimeCounter.elapsedSecondsKey), 160)
    }

    func testCounterKeepsAddingAcrossSeparateSocialSessions() {
        let counter = makeCounter()

        counter.start()
        now = now.addingTimeInterval(12)
        counter.pause()

        now = now.addingTimeInterval(300)
        counter.start()
        now = now.addingTimeInterval(18)
        counter.pause()

        XCTAssertEqual(counter.elapsedSeconds, 30)
    }

    func testResetClearsPersistedElapsedTimeAndContinuesActiveSession() {
        let counter = makeCounter()

        counter.start()
        now = now.addingTimeInterval(40)
        counter.reset()

        XCTAssertEqual(counter.elapsedSeconds, 0)
        XCTAssertEqual(defaults.integer(forKey: SocialTimeCounter.elapsedSecondsKey), 0)

        now = now.addingTimeInterval(9)
        counter.pause()

        XCTAssertEqual(counter.elapsedSeconds, 9)
        XCTAssertEqual(defaults.integer(forKey: SocialTimeCounter.elapsedSecondsKey), 9)
    }

    private func makeCounter() -> SocialTimeCounter {
        SocialTimeCounter(defaults: defaults, now: { self.now })
    }
}
