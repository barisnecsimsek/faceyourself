import Foundation
import Combine

public final class DomainStore: ObservableObject {
    public static let domainsKey = "Faceyourself.socialDomains"

    private let defaults: UserDefaults
    private let matcher: DomainMatcher

    @Published public private(set) var domains: [String]

    public init(
        defaults: UserDefaults = .standard,
        matcher: DomainMatcher = DomainMatcher()
    ) {
        self.defaults = defaults
        self.matcher = matcher

        let saved = defaults.stringArray(forKey: Self.domainsKey) ?? []
        if saved.isEmpty {
            self.domains = DomainMatcher.defaultDomains
        } else {
            self.domains = Self.cleaned(saved, matcher: matcher)
        }
    }

    public func add(_ rawDomain: String) {
        guard let domain = matcher.normalizedDomain(rawDomain), !domains.contains(domain) else {
            return
        }

        domains.append(domain)
        persist()
    }

    public func remove(_ domain: String) {
        guard let normalized = matcher.normalizedDomain(domain) else {
            return
        }

        domains.removeAll { $0 == normalized }
        persist()
    }

    public func replace(with rawDomains: [String]) {
        domains = Self.cleaned(rawDomains, matcher: matcher)
        persist()
    }

    public func resetToDefaults() {
        domains = DomainMatcher.defaultDomains
        persist()
    }

    private func persist() {
        defaults.set(domains, forKey: Self.domainsKey)
    }

    private static func cleaned(_ rawDomains: [String], matcher: DomainMatcher) -> [String] {
        var seen = Set<String>()
        var cleanedDomains: [String] = []

        for rawDomain in rawDomains {
            guard let domain = matcher.normalizedDomain(rawDomain), !seen.contains(domain) else {
                continue
            }

            seen.insert(domain)
            cleanedDomains.append(domain)
        }

        return cleanedDomains.isEmpty ? DomainMatcher.defaultDomains : cleanedDomains
    }
}
