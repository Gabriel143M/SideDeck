import Foundation
import SwiftUI
import UIKit

/// Runs SideDeck's own installer: a loopback HTTPS server plus the
/// `itms-services` hand-off that makes iOS put the signed app on the Home
/// Screen. No other app is involved.
@MainActor
final class LocalInstallService: ObservableObject {

    enum Phase: Equatable {
        case idle
        case preparing(String)
        case waiting
        case failed(String)
    }

    enum Trust: Equatable {
        case unknown
        case checking
        case trusted
        case untrusted(String)
    }

    enum Failure: LocalizedError {
        case serverUnavailable
        case missingTrustProfile
        case notTrusted
        case systemRefused

        var errorDescription: String? {
            switch self {
            case .serverUnavailable:
                return "The local install server didn't come up."
            case .missingTrustProfile:
                return "The trust profile is missing from the app bundle."
            case .notTrusted:
                return "iOS doesn't trust SideDeck's local certificate yet. Tap “Install trust profile” in Settings ▸ Signing, then enable it under Settings ▸ General ▸ About ▸ Certificate Trust Settings."
            case .systemRefused:
                return "iOS refused to open the installer. Try “Open in Safari” from the install screen."
            }
        }
    }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var appName: String?
    @Published private(set) var trust: Trust = .unknown

    private var server: LocalHTTPServer?
    private var profileServer: LocalHTTPServer?
    private var package: SignedPackage?
    private var safariFallback: URL?

    var isActive: Bool {
        if case .idle = phase { return false }
        return true
    }

    var safariURL: URL? { safariFallback }

    /// True while the package being installed is a newer copy of SideDeck
    /// itself, which iOS swaps in place of the running app.
    var isSelfUpdate: Bool {
        guard let package else { return false }
        return package.bundleIdentifier == Bundle.main.bundleIdentifier
    }

    // MARK: Installing

    func install(_ package: SignedPackage) async throws {
        finish()

        self.package = package
        appName = package.appName
        phase = .preparing("Starting the install server…")

        let server = LocalHTTPServer(tls: true)
        self.server = server
        _ = try await server.start()

        guard let base = server.baseURL else { throw Failure.serverUnavailable }
        let manifestURL = base.appendingPathComponent("manifest.plist")
        let ipaURL = base.appendingPathComponent("app.ipa")
        let iconSmall = base.appendingPathComponent("icon57.png")
        let iconLarge = base.appendingPathComponent("icon512.png")
        let installPage = base.appendingPathComponent("install")

        let manifest = Self.manifest(bundleIdentifier: package.bundleIdentifier,
                                     version: package.version,
                                     title: package.appName,
                                     ipa: ipaURL,
                                     smallIcon: iconSmall,
                                     largeIcon: iconLarge)
        let small = Self.icon(size: 57, title: package.appName)
        let large = Self.icon(size: 512, title: package.appName)
        safariFallback = installPage

        server.route("/manifest.plist", .init(contentType: "text/xml", body: .data(manifest)))
        server.route("/app.ipa", .init(contentType: "application/octet-stream",
                                       body: .file(package.ipaURL),
                                       allowsRange: true))
        server.route("/icon57.png", .init(contentType: "image/png", body: .data(small)))
        server.route("/icon512.png", .init(contentType: "image/png", body: .data(large)))
        server.route("/ping", .init(contentType: "text/plain", body: .data(Data("SideDeck".utf8))))
        server.route("/install", .init(contentType: "text/html",
                                       body: .data(Data(Self.redirectPage(manifest: manifestURL).utf8))))

        phase = .preparing("Checking this iPhone trusts SideDeck…")
        try await probe(base)

        phase = .preparing("Opening the installer…")
        guard let itms = Self.itmsURL(manifest: manifestURL) else { throw Failure.systemRefused }
        let opened = await open(itms)
        guard opened else { throw Failure.systemRefused }

        phase = .waiting
    }

    /// Confirms the phone validates our certificate with normal system trust.
    /// Nothing is bypassed: a self-signed or untrusted server fails here.
    private func probe(_ base: URL) async throws {
        var request = URLRequest(url: base.appendingPathComponent("ping"))
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalCacheData
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                throw Failure.notTrusted
            }
        } catch let error as Failure {
            throw error
        } catch {
            throw Failure.notTrusted
        }
    }

    // MARK: Trust

    /// Starts a temporary HTTPS server and asks it for a page. A PASS here means
    /// the CA profile is installed *and* trusted.
    func testTrust() async {
        trust = .checking
        let server = LocalHTTPServer(tls: true)
        do {
            _ = try await server.start()
            server.route("/ping", .init(contentType: "text/plain", body: .data(Data("SideDeck".utf8))))
            guard let base = server.baseURL else { throw Failure.serverUnavailable }
            try await probe(base)
            server.stop()
            trust = .trusted
        } catch {
            server.stop()
            trust = .untrusted(error.localizedDescription)
        }
    }

    /// Serves the CA profile over plain HTTP (it has to load before the phone
    /// trusts us) and opens it in Safari, which offers to install it.
    func openTrustProfile() async throws {
        if let profileServer, let base = profileServer.baseURL {
            await openInSafari(base.appendingPathComponent("trust.mobileconfig"))
            return
        }
        guard let data = LocalTLSIdentity.trustProfileData else { throw Failure.missingTrustProfile }

        let server = LocalHTTPServer(tls: false)
        _ = try await server.start()
        server.route("/trust.mobileconfig", .init(contentType: "application/x-apple-aspen-config",
                                                  body: .data(data)))
        profileServer = server

        guard let base = server.baseURL else { throw Failure.serverUnavailable }
        await openInSafari(base.appendingPathComponent("trust.mobileconfig"))

        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 180 * 1_000_000_000)
            self?.profileServer?.stop()
            self?.profileServer = nil
        }
    }

    // MARK: Hand-off

    /// iOS' installer is Safari-scheme based; the entitlement-free way in is the
    /// same URL Safari itself would open.
    func openInSafariFallback() async {
        guard let safariFallback else { return }
        await openInSafari(safariFallback)
    }

    func finish() {
        server?.stop()
        server = nil
        package?.cleanUp()
        package = nil
        safariFallback = nil
        appName = nil
        phase = .idle
    }

    func fail(_ message: String) {
        phase = .failed(message)
    }

    // MARK: Helpers

    private func open(_ url: URL) async -> Bool {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async {
                UIApplication.shared.open(url, options: [:]) { success in
                    continuation.resume(returning: success)
                }
            }
        }
    }

    private func openInSafari(_ url: URL) async {
        _ = await open(url)
    }

    private static func itmsURL(manifest: URL) -> URL? {
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        guard let encoded = manifest.absoluteString.addingPercentEncoding(withAllowedCharacters: allowed) else {
            return nil
        }
        return URL(string: "itms-services://?action=download-manifest&url=\(encoded)")
    }

    /// Safari opens this page if the direct hand-off is ignored; it forwards to
    /// the same manifest.
    private static func redirectPage(manifest: URL) -> String {
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        let encoded = manifest.absoluteString.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
        return """
        <!doctype html>
        <html>
        <head><meta name="viewport" content="width=device-width, initial-scale=1"></head>
        <body style="background:#000;color:#fff;font:16px -apple-system;text-align:center;padding:40px">
        <p>Opening the SideDeck installer…</p>
        <script>window.location.href = "itms-services://?action=download-manifest&url=\(encoded)";</script>
        </body>
        </html>
        """
    }

    private static func manifest(bundleIdentifier: String,
                                 version: String,
                                 title: String,
                                 ipa: URL,
                                 smallIcon: URL,
                                 largeIcon: URL) -> Data {
        let plist: [String: Any] = [
            "items": [[
                "assets": [
                    ["kind": "software-package", "url": ipa.absoluteString],
                    ["kind": "display-image", "url": smallIcon.absoluteString],
                    ["kind": "full-size-image", "url": largeIcon.absoluteString]
                ],
                "metadata": [
                    "bundle-identifier": bundleIdentifier,
                    "bundle-version": version,
                    "kind": "software",
                    "title": title
                ]
            ]]
        ]
        return (try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)) ?? Data()
    }

    private static func icon(size: CGFloat, title: String) -> Data {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        let image = renderer.image { context in
            UIColor(Theme.accent).setFill()
            context.fill(CGRect(x: 0, y: 0, width: size, height: size))

            let initials = title
                .split(separator: " ")
                .prefix(2)
                .compactMap { $0.first }
                .map(String.init)
                .joined()
                .uppercased()
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: size * 0.4, weight: .bold),
                .foregroundColor: UIColor.white
            ]
            let text = (initials.isEmpty ? "?" : initials) as NSString
            let textSize = text.size(withAttributes: attributes)
            text.draw(at: CGPoint(x: (size - textSize.width) / 2, y: (size - textSize.height) / 2),
                      withAttributes: attributes)
        }
        return image.pngData() ?? Data()
    }
}
