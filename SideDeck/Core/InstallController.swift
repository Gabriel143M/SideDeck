import Foundation
import UIKit
import Combine

// MARK: - Downloading an IPA

enum IPADownload {

    enum Failure: LocalizedError {
        case badStatus(Int)
        case emptyFile

        var errorDescription: String? {
            switch self {
            case .badStatus(let code): return "The server replied with HTTP \(code)."
            case .emptyFile: return "The download came back empty."
            }
        }
    }

    /// Fetches an `.ipa` into the temporary directory and returns the local file.
    /// Used by engines that take a file instead of a sideload deep link, and by
    /// the built-in signer.
    static func fetch(_ url: URL, fileName: String) async throws -> URL {
        var request = URLRequest(url: url)
        request.timeoutInterval = 60
        request.setValue("SideDeck/1.0 (iOS)", forHTTPHeaderField: "User-Agent")

        let (temporary, response) = try await URLSession.shared.download(for: request)

        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw Failure.badStatus(http.statusCode)
        }

        let attributes = try? FileManager.default.attributesOfItem(atPath: temporary.path)
        let size = (attributes?[.size] as? NSNumber)?.intValue ?? 0
        guard size > 0 else { throw Failure.emptyFile }

        let destination = FileManager.default.temporaryDirectory
            .appendingPathComponent(safeName(fileName))
        try? FileManager.default.removeItem(at: destination)
        try FileManager.default.moveItem(at: temporary, to: destination)
        return destination
    }

    /// "My App.ipa" — never something with a slash or a missing extension.
    static func safeName(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let base = trimmed.isEmpty ? "App" : trimmed
        let cleaned = String(base.map { character -> Character in
            let allowed = character.isLetter || character.isNumber || character == " "
                || character == "." || character == "-" || character == "_"
            return allowed ? character : "-"
        })
        let text = cleaned.trimmingCharacters(in: .whitespaces)
        if text.lowercased().hasSuffix(".ipa") { return text.isEmpty ? "App.ipa" : text }
        return (text.isEmpty ? "App" : text) + ".ipa"
    }

    /// Falls back to the file's own name when a listing name isn't available.
    static func suggestedName(for url: URL) -> String {
        let last = url.deletingPathExtension().lastPathComponent
        return last.isEmpty ? "App" : last
    }
}

// MARK: - Install routing

/// A downloaded file waiting to be handed to another app.
struct SharedFile: Identifiable {
    let id = UUID()
    let url: URL
    let guidance: String
}

/// Sends an IPA to whichever engine is selected in Settings, and owns the
/// download / signing / share-sheet / message state that goes with it.
@MainActor
final class InstallController: ObservableObject {

    @Published var share: SharedFile?
    @Published var message: String?
    @Published private(set) var busyLabel: String?

    private let signing: SigningStore
    private let local: LocalInstallService

    init(signing: SigningStore, local: LocalInstallService) {
        self.signing = signing
        self.local = local
    }

    var isBusy: Bool { busyLabel != nil }

    func install(ipa raw: String, name: String, target: InstallTarget) {
        guard let url = webURL(raw) else {
            message = "That listing doesn't have a usable download link."
            return
        }

        if target.isNative {
            directInstall(url: url, name: name)
            return
        }

        if target.takesDownloadedFile {
            download(link: url.absoluteString, name: name, target: target)
        } else {
            message = Installer.performInstall(ipa: url.absoluteString, target: target)
        }
    }

    /// SideDeck's own path: download, sign with the imported certificate, serve
    /// the result over loopback HTTPS and hand the manifest to iOS.
    private func directInstall(url: URL, name: String) {
        guard busyLabel == nil else { return }
        guard let credentials = signing.credentials else {
            message = "Import your certificate first: Settings ▸ Signing. SideDeck then signs and installs apps itself — no other app involved."
            return
        }
        guard local.phase == .idle || isFailed else {
            message = "An install is already running. Finish it first."
            return
        }

        busyLabel = "Downloading \(IPADownload.safeName(name))…"
        Task {
            do {
                let file = try await IPADownload.fetch(url, fileName: name)
                let package = try await signOffMainThread(ipa: file, credentials: credentials)
                busyLabel = nil
                try await local.install(package)
            } catch {
                busyLabel = nil
                // Once the install screen is up its own card carries the error,
                // so the two never stack.
                if local.isActive {
                    local.fail(error.localizedDescription)
                } else {
                    message = error.localizedDescription
                }
            }
        }
    }

    private var isFailed: Bool {
        if case .failed = local.phase { return true }
        return false
    }

    /// zsign is synchronous and CPU-bound, so it never runs on the main thread.
    private func signOffMainThread(ipa: URL,
                                   credentials: (p12: URL, password: String, profile: URL, profileInfo: ProvisioningProfile))
        async throws -> SignedPackage {
        let progress: (String) -> Void = { [weak self] text in
            DispatchQueue.main.async {
                self?.busyLabel = text
            }
        }

        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<SignedPackage, Error>) in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let package = try IPASigner.sign(ipa: ipa,
                                                    certificate: credentials.p12,
                                                    password: credentials.password,
                                                    profile: credentials.profileInfo,
                                                    profileURL: credentials.profile,
                                                    progress: progress)
                    continuation.resume(returning: package)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func download(link: String, name: String, target: InstallTarget) {
        guard let url = webURL(link) else {
            message = "That listing doesn't have a usable download link."
            return
        }
        guard busyLabel == nil else { return }

        busyLabel = "Downloading \(IPADownload.safeName(name))…"
        Task {
            do {
                let file = try await IPADownload.fetch(url, fileName: name)
                busyLabel = nil
                share = SharedFile(url: file, guidance: guidance(for: target))
            } catch {
                busyLabel = nil
                message = "Couldn't download the IPA — \(error.localizedDescription)"
            }
        }
    }

    /// One tap on an update: fetch the published build and hand it to the
    /// selected engine, which installs over the copy you are using. The release
    /// asset is unsigned, so a sideload deep link can't take it — the file goes
    /// through the signer or the share sheet.
    func update(to info: UpdateInfo, target: InstallTarget) {
        guard let url = webURL(info.ipaURL) else {
            message = "That release doesn't have a usable IPA link."
            return
        }
        guard busyLabel == nil, share == nil else { return }

        // SideDeck's own release always installs itself when a certificate is
        // imported, whatever engine is set for other apps.
        if target.isNative || signing.credentials != nil {
            directInstall(url: url, name: "SideDeck-\(info.version)")
            return
        }

        // kSign takes the URL itself: it downloads the build, imports it and
        // opens the sign screen. No download here, no share sheet, no import.
        if !target.takesDownloadedFile {
            handOff(ipa: url.absoluteString, target: target)
            return
        }

        busyLabel = "Downloading SideDeck \(info.version)…"
        Task {
            do {
                let file = try await IPADownload.fetch(url, fileName: "SideDeck-\(info.version)")
                busyLabel = nil
                share = SharedFile(url: file, guidance: updateGuidance(version: info.version, target: target))
            } catch {
                busyLabel = nil
                message = "Couldn't download SideDeck \(info.version) — \(error.localizedDescription)"
            }
        }
    }

    /// Opens an engine that fetches the IPA itself, with no share sheet.
    private func handOff(ipa: String, target: InstallTarget) {
        guard let link = Installer.installURL(ipa: ipa, target: target) else {
            message = "Couldn't build the \(target.title) link for that IPA."
            return
        }
        guard Installer.open(link) else {
            message = "\(target.title) didn't open. Install it, then try again."
            return
        }
    }

    /// Launch-time update. With SideDeck's own signer the new build is signed
    /// and installed over this copy with nothing else involved; with kSign the
    /// build is handed over and kSign opens its sign screen.
    @discardableResult
    func autoUpdate(_ info: UpdateInfo, target: InstallTarget) -> Bool {
        guard busyLabel == nil, share == nil else { return false }

        // A newer SideDeck installs itself, so an update never leaves the app.
        if target.isNative || signing.credentials != nil {
            guard signing.credentials != nil, let url = webURL(info.ipaURL) else { return false }
            directInstall(url: url, name: "SideDeck-\(info.version)")
            return true
        }

        guard target == .kSign,
              let link = Installer.installURL(ipa: info.ipaURL, target: .kSign) else { return false }
        return Installer.open(link)
    }

    private func updateGuidance(version: String, target: InstallTarget) -> String {
        let signer: String
        switch target {
        case .sideDeck: signer = "SideDeck"
        case .kSign: signer = "kSign"
        case .esign: signer = "ESign"
        case .liveContainer: signer = "LiveContainer"
        case .sideStore, .altStore, .browser: signer = "kSign or ESign"
        }
        return "In the share sheet pick \(signer), then sign and install SideDeck \(version). It installs over the copy you have open — no need to delete it first."
    }

    private func guidance(for target: InstallTarget) -> String {
        switch target {
        case .sideDeck:
            return "SideDeck signs the build and opens the iOS installer."
        case .kSign:
            return "kSign opens with the link and downloads the build — sign it there with your certificate."
        case .esign:
            return "In the share sheet pick ESign. In ESign tap the IPA, choose Signature and install it — that is what puts it on your Home Screen."
        case .liveContainer:
            return "In the share sheet pick LiveContainer, or Save to Files and import it there. LiveContainer runs the app inside itself, so there is nothing to sign."
        case .sideStore, .altStore, .browser:
            return "In the share sheet pick \(target.title)."
        }
    }

    /// Called when the share sheet closes, whichever way it ended.
    func finishShare() {
        if let file = share {
            try? FileManager.default.removeItem(at: file.url)
            message = file.guidance
        }
        share = nil
    }
}
