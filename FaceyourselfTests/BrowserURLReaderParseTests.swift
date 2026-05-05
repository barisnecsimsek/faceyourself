import XCTest
@testable import FaceyourselfCore

final class BrowserURLReaderParseTests: XCTestCase {
    func testParsesURLAndBounds() throws {
        let browser = try XCTUnwrap(SupportedBrowser(bundleIdentifier: "com.apple.Safari", displayName: "Safari"))
        let reading = AppleScriptBrowserURLReader.parse(
            "https://instagram.com\n10,20,800,600",
            browser: browser
        )

        XCTAssertEqual(reading.browser, browser)
        XCTAssertEqual(reading.urlString, "https://instagram.com")
        XCTAssertEqual(
            reading.windowBounds,
            BrowserWindowBounds(left: 10, top: 20, right: 800, bottom: 600)
        )
    }

    func testParsesURLWithoutBounds() throws {
        let browser = try XCTUnwrap(SupportedBrowser(bundleIdentifier: "com.apple.Safari", displayName: "Safari"))
        let reading = AppleScriptBrowserURLReader.parse("https://x.com", browser: browser)

        XCTAssertEqual(reading.urlString, "https://x.com")
        XCTAssertNil(reading.windowBounds)
    }

    func testTreatsBlankURLAsNil() throws {
        let browser = try XCTUnwrap(SupportedBrowser(bundleIdentifier: "com.apple.Safari", displayName: "Safari"))
        let reading = AppleScriptBrowserURLReader.parse("   \n10,20,800,600", browser: browser)

        XCTAssertNil(reading.urlString)
        XCTAssertEqual(
            reading.windowBounds,
            BrowserWindowBounds(left: 10, top: 20, right: 800, bottom: 600)
        )
    }

    func testTreatsMalformedBoundsAsNil() throws {
        let browser = try XCTUnwrap(SupportedBrowser(bundleIdentifier: "com.apple.Safari", displayName: "Safari"))
        let reading = AppleScriptBrowserURLReader.parse(
            "https://reddit.com\n10,not-a-number,800,600",
            browser: browser
        )

        XCTAssertEqual(reading.urlString, "https://reddit.com")
        XCTAssertNil(reading.windowBounds)
    }
}
