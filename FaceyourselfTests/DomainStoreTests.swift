import XCTest
@testable import FaceyourselfCore

final class DomainStoreTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "FaceyourselfTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removeObject(forKey: DomainStore.domainsKey)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testLoadsDefaultDomainsWhenNothingIsSaved() {
        let store = DomainStore(defaults: defaults)

        XCTAssertEqual(store.domains, DomainMatcher.defaultDomains)
    }

    func testAddsNormalizedUniqueDomainsAndPersists() {
        let store = DomainStore(defaults: defaults)

        store.add("https://www.example.com/path")
        store.add("example.com")

        XCTAssertEqual(store.domains.filter { $0 == "example.com" }.count, 1)

        let reloaded = DomainStore(defaults: defaults)
        XCTAssertTrue(reloaded.domains.contains("example.com"))
    }

    func testReplaceAllowsAnExplicitlyEmptyDomainList() {
        let store = DomainStore(defaults: defaults)

        store.replace(with: ["", "   "])

        XCTAssertEqual(store.domains, [])
    }

    func testReloadPreservesExplicitlyEmptyDomainList() {
        let store = DomainStore(defaults: defaults)

        store.replace(with: [])

        let reloaded = DomainStore(defaults: defaults)
        XCTAssertEqual(reloaded.domains, [])
    }
}
