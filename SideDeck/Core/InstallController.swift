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

    /// SideDeck installs by itself unless another engine was picked on purpose:
    /// then the download goes to that engine instead of the built-in installer.
    func install(ipa raw: String, name: String, target: InstallTarget) {
        guard let url = webURL(raw) else {
            message = "That listing doesn't have a usable download link."
            return
        }
        switch target {
        case .sideDeck:
            directInstall(url: url, name: name)
        case .sideStore, .altStore, .browser:
            if let problem = Installer.performInstall(ipa: url.absoluteString, target: target) {
                message = problem
            }
        case .kSign, .esign, .liveContainer:
            handOff(url: url, name: name, target: target)
        }
    }

    /// Downloads the build and opens the share sheet, so an engine that takes
    /// files — kSign, ESign, LiveContainer — can pick it up and install it.
    private func handOff(url: URL, name: String, target: InstallTarget) {
        guard busyLabel == nil else { return }
        busyLabel = "Downloading \(IPADownload.safeName(name))…"
        Task {
            do {
                let file = try await IPADownload.fetch(url, fileName: name)
                busyLabel = nil
                share = SharedFile(url: file,
                                   guidance: "Pick \(target.title) in the share sheet to sign and install this IPA.")
            } catch {
                busyLabel = nil
                message = error.localizedDescription
            }
        }
    }

    /// SideDeck's own path: download the build, hand it to iOS untouched when it
    /// is already signed for the device, and re-sign it with the imported
    /// certificate when it isn't. Served over loopback HTTPS either way.
    private func directInstall(url: URL, name: String) {
        guard busyLabel == nil else { return }
        guard local.phase == .idle || isFailed else {
            message = "An install is already running. Finish it first."
            return
        }

        let credentials = signing.credentials
        busyLabel = "Downloading \(IPADownload.safeName(name))…"
        Task {
            do {
                let file = try await IPADownload.fetch(url, fileName: name)
                do {
                    let package: SignedPackage
                    if let credentials {
                        package = try await signOffMainThread(ipa: file, credentials: credentials)
                    } else {
                        busyLabel = "Checking the build's own signature…"
                        package = try await packageAsShipped(file)
                    }
                    busyLabel = nil
                    try await local.install(package)
                } catch {
                    busyLabel = nil
                    if credentials == nil, Self.needsSignature(error) {
                        // No dead end: kSign already holds a certificate, so the
                        // build goes there instead of asking for a .p12.
                        share = SharedFile(url: file,
                                           guidance: "This build has to be signed before iOS takes it, and no certificate is imported in SideDeck. Pick kSign in the share sheet: it signs and installs with the certificate it already holds, and nothing has to be imported here.")
                    } else if local.isActive {
                        // Once the install screen is up its own card carries the
                        // error, so the two never stack.
                        local.fail(error.localizedDescription)
                    } else {
                        message = error.localizedDescription
                    }
                }
            } catch {
                busyLabel = nil
                message = error.localizedDescription
            }
        }
    }

    /// A build that arrived unsigned or with a dead profile — the one case where
    /// SideDeck itself cannot install without a certificate.
    private static func needsSignature(_ error: Error) -> Bool {
        guard let failure = error as? ShippedApp.Failure else { return false }
        if case .notSigned = failure { return true }
        return false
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

    /// A build that arrives without a usable signature still installs when a
    /// certificate is imported; without one, the message says what to import.
    private func packageAsShipped(_ ipa: URL) async throws -> SignedPackage {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<SignedPackage, Error>) in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let package = try ShippedApp.package(ipa: ipa)
                    continuation.resume(returning: package)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    /// One tap on an update. The engine picked in Settings does the work: with
    /// kSign selected the new build goes to kSign, so an update needs no
    /// certificate in SideDeck at all.
    func update(to info: UpdateInfo, target: InstallTarget) {
        guard let url = webURL(info.ipaURL) else {
            message = "That release doesn't have a usable IPA link."
            return
        }
        guard busyLabel == nil, share == nil else { return }

        let name = "SideDeck-\(info.version)"
        switch target {
        case .sideDeck:
            directInstall(url: url, name: name)
        case .sideStore, .altStore, .browser:
            if let problem = Installer.performInstall(ipa: url.absoluteString, target: target) {
                message = problem
            }
        case .kSign, .esign, .liveContainer:
            handOff(url: url, name: name, target: target)
        }
    }

    /// Launch-time update. Only SideDeck's own installer can do this with
    /// nothing on screen, and only with a certificate imported; every other
    /// engine waits for a tap.
    @discardableResult
    func autoUpdate(_ info: UpdateInfo, target: InstallTarget) -> Bool {
        guard target == .sideDeck else { return false }
        guard busyLabel == nil, share == nil else { return false }
        guard signing.credentials != nil, let url = webURL(info.ipaURL) else { return false }
        directInstall(url: url, name: "SideDeck-\(info.version)")
        return true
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
