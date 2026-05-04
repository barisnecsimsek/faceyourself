import Foundation

public struct DomainMatcher {
    public static let defaultDomains = [
        "instagram.com",
        "tiktok.com",
        "x.com",
        "twitter.com",
        "reddit.com",
        "youtube.com",
        "facebook.com",
        "threads.net",
        "linkedin.com",
        "pinterest.com"
    ]

    public init() {}

    public func matches(urlString: String, domains: [String]) -> Bool {
        guard let host = normalizedHost(fromURLString: urlString) else {
            return false
        }

        return domains
            .compactMap(normalizedDomain)
            .contains { domain in
                host == domain || host.hasSuffix(".\(domain)")
            }
    }

    public func normalizedHost(fromURLString urlString: String) -> String? {
        let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return nil
        }

        let candidate = trimmed.contains("://") ? trimmed : "https://\(trimmed)"
        guard let components = URLComponents(string: candidate), let host = components.host else {
            return nil
        }

        return stripCommonPrefix(host.lowercased())
    }

    public func normalizedDomain(_ rawDomain: String) -> String? {
        var text = rawDomain.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !text.isEmpty else {
            return nil
        }

        if text.contains("://"), let host = URLComponents(string: text)?.host {
            text = host
        }

        if let slashIndex = text.firstIndex(of: "/") {
            text = String(text[..<slashIndex])
        }

        if let colonIndex = text.firstIndex(of: ":") {
            text = String(text[..<colonIndex])
        }

        text = stripCommonPrefix(text)
        return text.isEmpty ? nil : text
    }

    private func stripCommonPrefix(_ host: String) -> String {
        host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}
