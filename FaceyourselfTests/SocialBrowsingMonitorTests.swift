import XCTest
@testable import FaceyourselfCore

final class SocialBrowsingMonitorTests: XCTestCase {
    func testShowsImmediatelyOnSocialURL() {
        let reader = FakeBrowserURLReader()
        reader.reading = BrowserReading(
            browser: SupportedBrowser(bundleIdentifier: "com.apple.Safari", displayName: "Safari"),
            urlString: "https://instagram.com",
            windowBounds: nil
        )
        let monitor = SocialBrowsingMonitor(
            urlReader: reader,
            domainProvider: { ["instagram.com"] },
            hideDelay: 1.5
        )

        XCTAssertEqual(monitor.tick(now: Date(timeIntervalSince1970: 0)), .show(reader.reading))
        XCTAssertEqual(monitor.tick(now: Date(timeIntervalSince1970: 1)), .refresh(reader.reading))
    }

    func testHidesAfterDebounceWhenLeavingSocialURL() {
        let reader = FakeBrowserURLReader()
        let monitor = SocialBrowsingMonitor(
            urlReader: reader,
            domainProvider: { ["instagram.com"] },
            hideDelay: 1.5
        )

        reader.reading = BrowserReading(
            browser: SupportedBrowser(bundleIdentifier: "com.apple.Safari", displayName: "Safari"),
            urlString: "https://instagram.com",
            windowBounds: nil
        )
        XCTAssertEqual(monitor.tick(now: Date(timeIntervalSince1970: 0)), .show(reader.reading))

        reader.reading = BrowserReading(
            browser: SupportedBrowser(bundleIdentifier: "com.apple.Safari", displayName: "Safari"),
            urlString: "https://apple.com",
            windowBounds: nil
        )
        XCTAssertEqual(monitor.tick(now: Date(timeIntervalSince1970: 1)), .keep)
        XCTAssertEqual(monitor.tick(now: Date(timeIntervalSince1970: 2.4)), .keep)
        XCTAssertEqual(monitor.tick(now: Date(timeIntervalSince1970: 2.5)), .hide)
    }

    func testPauseHidesVisibleOverlayAndSuppressesPollingMatch() {
        let reader = FakeBrowserURLReader()
        reader.reading = BrowserReading(
            browser: SupportedBrowser(bundleIdentifier: "com.apple.Safari", displayName: "Safari"),
            urlString: "https://instagram.com",
            windowBounds: nil
        )
        let monitor = SocialBrowsingMonitor(
            urlReader: reader,
            domainProvider: { ["instagram.com"] }
        )

        XCTAssertEqual(monitor.tick(), .show(reader.reading))
        monitor.setPaused(true)
        XCTAssertEqual(monitor.tick(), .keep)
    }

    func testQuickReturnToSocialDoesNotEmitHide() {
        let reader = FakeBrowserURLReader()
        let monitor = SocialBrowsingMonitor(
            urlReader: reader,
            domainProvider: { ["instagram.com"] },
            hideDelay: 0.8
        )

        reader.reading = BrowserReading(
            browser: SupportedBrowser(bundleIdentifier: "com.apple.Safari", displayName: "Safari"),
            urlString: "https://instagram.com",
            windowBounds: nil
        )
        XCTAssertEqual(monitor.tick(now: Date(timeIntervalSince1970: 0)), .show(reader.reading))

        reader.reading = BrowserReading(
            browser: SupportedBrowser(bundleIdentifier: "com.apple.Safari", displayName: "Safari"),
            urlString: "https://apple.com",
            windowBounds: nil
        )
        XCTAssertEqual(monitor.tick(now: Date(timeIntervalSince1970: 0.5)), .keep)

        reader.reading = BrowserReading(
            browser: SupportedBrowser(bundleIdentifier: "com.apple.Safari", displayName: "Safari"),
            urlString: "https://instagram.com/explore",
            windowBounds: nil
        )
        XCTAssertEqual(monitor.tick(now: Date(timeIntervalSince1970: 0.7)), .refresh(reader.reading))
    }

    func testNextIntervalIsActiveWhenMatchingSiteIsDetected() {
        let reader = FakeBrowserURLReader()
        let monitor = SocialBrowsingMonitor(
            urlReader: reader,
            domainProvider: { ["instagram.com"] },
            pollInterval: 0.5,
            activePollInterval: 0.35,
            idlePollInterval: 1.5
        )

        let reading = BrowserReading(
            browser: SupportedBrowser(bundleIdentifier: "com.apple.Safari", displayName: "Safari"),
            urlString: "https://instagram.com/feed",
            windowBounds: nil
        )

        // decide() flips isShowing to true on a match, which drives the active interval.
        _ = monitor.poll()
        reader.reading = reading
        _ = monitor.poll()

        XCTAssertEqual(monitor.nextInterval(after: reading), 0.35)
    }

    func testNextIntervalIsIdleWhenNoMatchingSite() {
        let reader = FakeBrowserURLReader()
        let monitor = SocialBrowsingMonitor(
            urlReader: reader,
            domainProvider: { ["instagram.com"] },
            pollInterval: 0.5,
            activePollInterval: 0.35,
            idlePollInterval: 1.5
        )

        // A browser is frontmost but on a non-configured site: idle.
        let reading = BrowserReading(
            browser: SupportedBrowser(bundleIdentifier: "com.apple.Safari", displayName: "Safari"),
            urlString: "https://apple.com",
            windowBounds: nil
        )

        XCTAssertEqual(monitor.nextInterval(after: reading), 1.5)
        XCTAssertEqual(monitor.nextInterval(after: .unsupported()), 1.5)
    }
}

private final class FakeBrowserURLReader: BrowserURLReading {
    var reading = BrowserReading.unsupported()

    func currentActiveBrowser() -> BrowserReading {
        reading
    }
}
