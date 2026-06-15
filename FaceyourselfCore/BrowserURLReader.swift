import AppKit
import Foundation

public enum BrowserFamily: Equatable {
    case safari
    case chromium
}

public struct SupportedBrowser: Equatable {
    public let bundleIdentifier: String
    public let displayName: String
    public let family: BrowserFamily

    public init?(bundleIdentifier: String?, displayName: String?) {
        guard let bundleIdentifier else {
            return nil
        }

        if Self.safariBundleIdentifiers.contains(bundleIdentifier) {
            self.bundleIdentifier = bundleIdentifier
            self.displayName = displayName ?? "Safari"
            self.family = .safari
            return
        }

        if Self.chromiumBundleIdentifiers.contains(bundleIdentifier) {
            self.bundleIdentifier = bundleIdentifier
            self.displayName = displayName ?? "Chromium Browser"
            self.family = .chromium
            return
        }

        return nil
    }

    private static let safariBundleIdentifiers: Set<String> = [
        "com.apple.Safari",
        "com.apple.SafariTechnologyPreview"
    ]

    private static let chromiumBundleIdentifiers: Set<String> = [
        "com.google.Chrome",
        "com.google.Chrome.beta",
        "com.google.Chrome.canary",
        "company.thebrowser.Browser",
        "ai.perplexity.comet",
        "com.brave.Browser",
        "com.microsoft.edgemac",
        "com.microsoft.edgemac.Beta",
        "com.microsoft.edgemac.Canary",
        "org.chromium.Chromium",
        "com.operasoftware.Opera",
        "com.vivaldi.Vivaldi"
    ]
}

public struct BrowserWindowBounds: Equatable {
    public let left: Double
    public let top: Double
    public let right: Double
    public let bottom: Double

    public init(left: Double, top: Double, right: Double, bottom: Double) {
        self.left = left
        self.top = top
        self.right = right
        self.bottom = bottom
    }
}

public struct BrowserReading: Equatable {
    public let browser: SupportedBrowser?
    public let urlString: String?
    public let windowBounds: BrowserWindowBounds?
    public let errorMessage: String?

    public init(
        browser: SupportedBrowser?,
        urlString: String?,
        windowBounds: BrowserWindowBounds?,
        errorMessage: String? = nil
    ) {
        self.browser = browser
        self.urlString = urlString
        self.windowBounds = windowBounds
        self.errorMessage = errorMessage
    }

    public static func unsupported() -> BrowserReading {
        BrowserReading(browser: nil, urlString: nil, windowBounds: nil)
    }
}

public protocol BrowserURLReading {
    func currentActiveBrowser() -> BrowserReading
}

public protocol AsyncBrowserURLReading: BrowserURLReading {
    func currentActiveBrowser(completion: @escaping (BrowserReading) -> Void)
}

public final class AppleScriptBrowserURLReader: AsyncBrowserURLReading {
    private let scriptQueue = DispatchQueue(label: "com.faceyourself.applescript", qos: .userInitiated)
    private let scriptQueueKey = DispatchSpecificKey<Bool>()
    private var compiledScripts: [String: NSAppleScript] = [:]

    public init() {
        scriptQueue.setSpecific(key: scriptQueueKey, value: true)
    }

    public func currentActiveBrowser() -> BrowserReading {
        guard let browser = Self.frontmostSupportedBrowser() else {
            return .unsupported()
        }

        return readURL(for: browser)
    }

    public func currentActiveBrowser(completion: @escaping (BrowserReading) -> Void) {
        if !Thread.isMainThread {
            DispatchQueue.main.async { [weak self] in
                self?.currentActiveBrowser(completion: completion)
            }
            return
        }

        guard let browser = Self.frontmostSupportedBrowser() else {
            completion(.unsupported())
            return
        }

        readURL(for: browser, completion: completion)
    }

    public func probeFirstAvailableBrowser() -> BrowserReading {
        let runningBrowsers = NSWorkspace.shared.runningApplications.compactMap {
            SupportedBrowser(bundleIdentifier: $0.bundleIdentifier, displayName: $0.localizedName)
        }

        guard let browser = runningBrowsers.first else {
            return .unsupported()
        }

        return readURL(for: browser)
    }

    public func readURL(for browser: SupportedBrowser) -> BrowserReading {
        if isOnScriptQueue {
            return readURLOnScriptQueue(for: browser)
        }

        return scriptQueue.sync {
            readURLOnScriptQueue(for: browser)
        }
    }

    public func readURL(for browser: SupportedBrowser, completion: @escaping (BrowserReading) -> Void) {
        scriptQueue.async { [weak self] in
            guard let self else {
                return
            }

            let reading = self.readURLOnScriptQueue(for: browser)
            DispatchQueue.main.async {
                completion(reading)
            }
        }
    }

    private func readURLOnScriptQueue(for browser: SupportedBrowser) -> BrowserReading {
        guard let script = cachedScript(for: browser) else {
            return BrowserReading(
                browser: browser,
                urlString: nil,
                windowBounds: nil,
                errorMessage: "Could not create AppleScript."
            )
        }

        var error: NSDictionary?
        let output = script.executeAndReturnError(&error)

        if let error {
            let message = error["NSAppleScriptErrorMessage"] as? String ?? "AppleScript failed."
            return BrowserReading(
                browser: browser,
                urlString: nil,
                windowBounds: nil,
                errorMessage: message
            )
        }

        return Self.parse(output.stringValue ?? "", browser: browser)
    }

    private var isOnScriptQueue: Bool {
        DispatchQueue.getSpecific(key: scriptQueueKey) == true
    }

    private func cachedScript(for browser: SupportedBrowser) -> NSAppleScript? {
        if let script = compiledScripts[browser.bundleIdentifier] {
            return script
        }

        guard let script = NSAppleScript(source: scriptSource(for: browser)) else {
            return nil
        }

        var error: NSDictionary?
        guard script.compileAndReturnError(&error) else {
            return nil
        }

        compiledScripts[browser.bundleIdentifier] = script
        return script
    }

    private static func frontmostSupportedBrowser() -> SupportedBrowser? {
        guard let app = NSWorkspace.shared.frontmostApplication else {
            return nil
        }

        return SupportedBrowser(
            bundleIdentifier: app.bundleIdentifier,
            displayName: app.localizedName
        )
    }

    private func scriptSource(for browser: SupportedBrowser) -> String {
        switch browser.family {
        case .safari:
            return """
            tell application id "\(browser.bundleIdentifier)"
                if (count of windows) = 0 then return ""
                if (count of documents) = 0 then return ""
                set b to bounds of front window
                set currentURL to URL of front document
                return currentURL & linefeed & ((item 1 of b) as text) & "," & ((item 2 of b) as text) & "," & ((item 3 of b) as text) & "," & ((item 4 of b) as text)
            end tell
            """
        case .chromium:
            // Arc (and some Chromium variants) expose the active tab URL but not
            // `bounds of front window`. Treat bounds as best-effort: if they
            // can't be read, still return the URL so detection works and the
            // overlay falls back to a default position.
            return """
            tell application id "\(browser.bundleIdentifier)"
                if (count of windows) = 0 then return ""
                set currentURL to URL of active tab of front window
                set boundsText to ""
                try
                    set b to bounds of front window
                    set boundsText to ((item 1 of b) as text) & "," & ((item 2 of b) as text) & "," & ((item 3 of b) as text) & "," & ((item 4 of b) as text)
                end try
                return currentURL & linefeed & boundsText
            end tell
            """
        }
    }

    static func parse(_ rawOutput: String, browser: SupportedBrowser) -> BrowserReading {
        let lines = rawOutput.components(separatedBy: .newlines)
        let urlString = lines.first?.trimmingCharacters(in: .whitespacesAndNewlines)
        let bounds = lines.dropFirst().first.flatMap(parseBounds)

        return BrowserReading(
            browser: browser,
            urlString: urlString.flatMap { $0.isEmpty ? nil : $0 },
            windowBounds: bounds
        )
    }

    static func parseBounds(_ rawBounds: String) -> BrowserWindowBounds? {
        let values = rawBounds
            .split(separator: ",")
            .compactMap { Double($0.trimmingCharacters(in: .whitespacesAndNewlines)) }

        guard values.count == 4 else {
            return nil
        }

        return BrowserWindowBounds(
            left: values[0],
            top: values[1],
            right: values[2],
            bottom: values[3]
        )
    }
}
