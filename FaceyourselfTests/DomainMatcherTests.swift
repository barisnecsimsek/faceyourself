import XCTest
@testable import FaceyourselfCore

final class DomainMatcherTests: XCTestCase {
    private let matcher = DomainMatcher()

    func testMatchesExactHost() {
        XCTAssertTrue(
            matcher.matches(urlString: "https://instagram.com/reels/123", domains: ["instagram.com"])
        )
    }

    func testMatchesSubdomainAndStripsWWW() {
        XCTAssertTrue(
            matcher.matches(urlString: "https://www.youtube.com/watch?v=1", domains: ["youtube.com"])
        )
        XCTAssertTrue(
            matcher.matches(urlString: "https://m.reddit.com/r/swift", domains: ["reddit.com"])
        )
    }

    func testDoesNotMatchLookalikeSuffix() {
        XCTAssertFalse(
            matcher.matches(urlString: "https://notyoutube.com/watch", domains: ["youtube.com"])
        )
    }

    func testNormalizesEditableDomains() {
        XCTAssertEqual(matcher.normalizedDomain(" https://www.TikTok.com/@face "), "tiktok.com")
        XCTAssertEqual(matcher.normalizedDomain("twitter.com:443/path"), "twitter.com")
    }
}
