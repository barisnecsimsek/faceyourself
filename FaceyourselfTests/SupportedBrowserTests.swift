import XCTest
@testable import FaceyourselfCore

final class SupportedBrowserTests: XCTestCase {
    func testCometIsTreatedAsChromiumBrowser() {
        let browser = SupportedBrowser(bundleIdentifier: "ai.perplexity.comet", displayName: "Comet")

        XCTAssertEqual(browser?.family, .chromium)
        XCTAssertEqual(browser?.displayName, "Comet")
    }
}
