import UIKit

/// Which app performs the actual install. iOS does not let one app install
/// another, so SideDeck builds the SideStore/AltStore URL and hands off.
enum InstallTarget: String, Codable, CaseIterable, Identifiable {
    case sideStore
    case altStore
    case browser

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sideStore: return "SideStore"
        case .altStore: return "AltStore"
        case .browser: return "Safari"
        }
    }

    var detail: String {
        switch self {
        case .sideStore: return "Recommended. Refreshes apps in the background over Wi-Fi."
        case .altStore: return "AltStore Classic. Needs AltServer running on a computer."
        case .browser: return "Only opens the link — you install it by hand."
        }
    }
}

enum Installer {

    // MARK: - URL building

    /// `sidestore://install?url=...` / `altstore://install?url=...`
    static func installURL(ipa: String, target: InstallTarget) -> URL? {
        switch target {
        case .browser:
            return webURL(ipa)
        case .sideStore:
            return deepLink(scheme: "sidestore", host: "install", value: ipa)
        case .altStore:
            return deepLink(scheme: "altstore", host: "install", value: ipa)
        }
    }

    /// `sidestore://source?url=...`
    static func addSourceURL(source: String, target: InstallTarget) -> URL? {
        switch target {
        case .browser:
            return webURL(source)
        case .sideStore:
            return deepLink(scheme: "sidestore", host: "source", value: source)
        case .altStore:
            return deepLink(scheme: "altstore", host: "source", value: source)
        }
    }

    private static func deepLink(scheme: String, host: String, value: String) -> URL? {
        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        components.queryItems = [URLQueryItem(name: "url", value: value)]
        return components.url
    }

    // MARK: - Handing off

    /// Returns nil when the handoff worked, or a message explaining what happened.
    static func performInstall(ipa: String, target: InstallTarget) -> String? {
        if let url = installURL(ipa: ipa, target: target), open(url) { return nil }

        for fallback in InstallTarget.allCases where fallback != target && fallback != .browser {
            if let url = installURL(ipa: ipa, target: fallback), open(url) { return nil }
        }

        UIPasteboard.general.string = ipa
        return "SideStore isn't installed on this iPhone, so I copied the IPA link instead. Install SideStore from sidestore.io, then come back and tap Install again."
    }

    /// Returns nil when the handoff worked, or a message explaining what happened.
    static func performAddSource(_ source: String, target: InstallTarget) -> String? {
        if let url = addSourceURL(source: source, target: target), open(url) { return nil }

        for fallback in InstallTarget.allCases where fallback != target && fallback != .browser {
            if let url = addSourceURL(source: source, target: fallback), open(url) { return nil }
        }

        UIPasteboard.general.string = source
        return "SideStore isn't installed, so I copied the source URL. In SideStore open Sources → + and paste it."
    }

    /// Whether the chosen target app can be reached right now.
    static func isAvailable(_ target: InstallTarget) -> Bool {
        guard let scheme = target.schemeProbe, let url = URL(string: scheme) else { return true }
        return canOpen(url)
    }

    // MARK: - UIKit bridging

    static func open(_ url: URL) -> Bool {
        var opened = false
        let work = {
            let app = UIApplication.shared
            guard app.canOpenURL(url) else { return }
            app.open(url, options: [:], completionHandler: nil)
            opened = true
        }
        if Thread.isMainThread {
            work()
        } else {
            DispatchQueue.main.sync(execute: work)
        }
        return opened
    }

    static func canOpen(_ url: URL) -> Bool {
        if Thread.isMainThread {
            return UIApplication.shared.canOpenURL(url)
        }
        var result = false
        DispatchQueue.main.sync { result = UIApplication.shared.canOpenURL(url) }
        return result
    }
}

private extension InstallTarget {
    var schemeProbe: String? {
        switch self {
        case .sideStore: return "sidestore://"
        case .altStore: return "altstore://"
        case .browser: return nil
        }
    }
}
