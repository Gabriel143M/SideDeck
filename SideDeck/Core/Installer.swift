import UIKit

/// Which app performs the actual install. iOS does not let one app install
/// another without a manifest server, so SideDeck either installs with its own
/// signer and loopback server, builds a sideload deep link (SideStore, AltStore)
/// or downloads the IPA and hands the file to an engine that imports files
/// (ESign, LiveContainer).
///
/// kSign is one of the choices again, but it is never the default: SideDeck
/// installs by itself unless you deliberately pick another engine, and then it
/// hands the download over instead.
enum InstallTarget: String, Codable, CaseIterable, Identifiable {
    case sideDeck
    case kSign
    case sideStore
    case altStore
    case esign
    case liveContainer
    case browser

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sideDeck: return "SideDeck"
        case .sideStore: return "SideStore"
        case .altStore: return "AltStore"
        case .kSign: return "kSign"
        case .esign: return "ESign"
        case .liveContainer: return "LiveContainer"
        case .browser: return "Safari"
        }
    }

    /// Engines that import a file instead of accepting a URL.
    var takesDownloadedFile: Bool {
        switch self {
        case .kSign, .esign, .liveContainer: return true
        case .sideDeck, .sideStore, .altStore, .browser: return false
        }
    }

    /// Installs from inside SideDeck itself.
    var isNative: Bool { self == .sideDeck }

    var detail: String {
        switch self {
        case .sideDeck:
            return "SideDeck installs the build straight to the Home Screen — untouched when it is already signed, re-signed with your certificate when it isn't. Needs the one-time trust profile in Settings ▸ Signing."
        case .sideStore:
            return "Refreshes apps in the background over Wi-Fi. A free developer certificate caps it at three apps at a time."
        case .altStore:
            return "AltStore Classic. Needs AltServer running on a computer."
        case .kSign:
            return "SideDeck downloads the IPA and opens the share sheet — pick kSign there and it signs and installs with the certificate kSign already holds."
        case .esign:
            return "SideDeck downloads the IPA and opens the share sheet — pick ESign, then sign and install it with your certificate."
        case .liveContainer:
            return "SideDeck downloads the IPA and opens the share sheet — pick LiveContainer to run it without signing."
        case .browser:
            return "Only opens the link — you install it by hand."
        }
    }
}

enum Installer {

    // MARK: - URL building

    /// `sidestore://install?url=...` / `altstore://install?url=...`
    /// File-based engines have no link of their own: they take the download.
    static func installURL(ipa: String, target: InstallTarget) -> URL? {
        switch target {
        case .sideDeck:
            return nil
        case .kSign:
            return nil
        case .sideStore:
            return deepLink(scheme: "sidestore", host: "install", value: ipa)
        case .altStore:
            return deepLink(scheme: "altstore", host: "install", value: ipa)
        case .browser:
            return webURL(ipa)
        case .esign, .liveContainer:
            return nil
        }
    }

    /// `sidestore://source?url=...`
    static func addSourceURL(source: String, target: InstallTarget) -> URL? {
        switch target {
        case .sideDeck:
            return nil
        case .kSign:
            return nil
        case .sideStore:
            return deepLink(scheme: "sidestore", host: "source", value: source)
        case .altStore:
            return deepLink(scheme: "altstore", host: "source", value: source)
        case .browser:
            return webURL(source)
        case .esign, .liveContainer:
            return nil
        }
    }

    private static func deepLink(scheme: String, host: String, value: String) -> URL? {
        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        components.queryItems = [URLQueryItem(name: "url", value: value)]
        return components.url
    }

    /// The target is appended literally, not percent-encoded.
    private static func schemePathURL(scheme: String, action: String, value: String) -> URL? {
        URL(string: "\(scheme)://\(action)/\(value)")
    }

    // MARK: - Handing off

    /// Returns nil when the handoff worked, or a message explaining what happened.
    static func performInstall(ipa: String, target: InstallTarget) -> String? {
        if let url = installURL(ipa: ipa, target: target), open(url) { return nil }

        for fallback in InstallTarget.allCases
        where fallback != target && fallback != .browser && !fallback.takesDownloadedFile && !fallback.isNative {
            if let url = installURL(ipa: ipa, target: fallback), open(url) { return nil }
        }

        UIPasteboard.general.string = ipa
        return "I couldn't open \(target.title), so the IPA link is on your clipboard — paste it into \(target.title) to install."
    }

    /// Returns nil when the handoff worked, or a message explaining what happened.
    static func performAddSource(_ source: String, target: InstallTarget) -> String? {
        if let url = addSourceURL(source: source, target: target), open(url) { return nil }

        for fallback in [InstallTarget.sideStore, .altStore] where fallback != target {
            if let url = addSourceURL(source: source, target: fallback), open(url) { return nil }
        }

        UIPasteboard.general.string = source
        return "I couldn't open SideStore, so the source URL is on your clipboard. Add it in SideStore under Sources → +."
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

extension InstallTarget {
    /// SideDeck first: it is the default, and the only engine that installs
    /// without another app.
    static var allCases: [InstallTarget] {
        [.sideDeck, .kSign, .sideStore, .altStore, .esign, .liveContainer, .browser]
    }
}

private extension InstallTarget {
    var schemeProbe: String? {
        switch self {
        case .sideStore: return "sidestore://"
        case .altStore: return "altstore://"
        case .kSign: return nil
        case .sideDeck: return nil
        case .esign, .liveContainer, .browser: return nil
        }
    }
}
