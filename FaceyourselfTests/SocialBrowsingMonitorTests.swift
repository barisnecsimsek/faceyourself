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
}

private final class FakeBrowserURLReader: BrowserURLReading {
    var reading = BrowserReading.unsupported()

    func currentActiveBrowser() -> BrowserReading {
        reading
    }
}
