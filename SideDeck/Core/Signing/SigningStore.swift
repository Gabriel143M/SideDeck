import Foundation
import Security

/// The certificate pair SideDeck signs with: a `.p12` (certificate + key), its
/// password, and the `.mobileprovision` it belongs to. All three are supplied
/// by the user once; nothing is uploaded anywhere.
@MainActor
final class SigningStore: ObservableObject {

    @Published private(set) var certificateName: String?
    @Published private(set) var profile: ProvisioningProfile?
    @Published private(set) var hasCertificate = false
    @Published var errorMessage: String?

    /// A certificate or profile another app handed over — from kSign's export,
    /// the share sheet, AirDrop or Files — waiting to be imported.
    struct Incoming: Identifiable, Equatable {
        let id = UUID()
        let url: URL
        var name: String { url.lastPathComponent }
        var isProfile: Bool { url.pathExtension.lowercased() == "mobileprovision" }
    }

    @Published var incoming: Incoming?

    /// Takes a file opened from outside the app. It is copied first: a
    /// security-scoped URL stops working once the open call returns.
    func accept(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let destination = FileManager.default.temporaryDirectory
            .appendingPathComponent("incoming-\(url.lastPathComponent)")
        do {
            try? FileManager.default.removeItem(at: destination)
            try FileManager.default.copyItem(at: url, to: destination)
            incoming = Incoming(url: destination)
        } catch {
            errorMessage = "That file couldn't be read: \(error.localizedDescription)"
        }
    }

    func discardIncoming() {
        if let url = incoming?.url { try? FileManager.default.removeItem(at: url) }
        incoming = nil
    }

    private let folder: URL
    private let passwordAccount = "p12-password"
    private var cachedPassword: String?

    private var p12URL: URL { folder.appendingPathComponent("signing.p12") }
    private var profileURL: URL { folder.appendingPathComponent("signing.mobileprovision") }

    // MARK: Lifecycle

    init() {
        let base = (try? FileManager.default.url(for: .applicationSupportDirectory,
                                                in: .userDomainMask,
                                                appropriateFor: nil,
                                                create: true))
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        folder = base.appendingPathComponent("Signing", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        restore()
    }

    // MARK: State

    var isReady: Bool { hasCertificate && profile != nil && password != nil }

    var password: String? {
        if let cachedPassword { return cachedPassword }
        cachedPassword = Keychain.value(service: Self.service, account: passwordAccount)
        return cachedPassword
    }

    /// Files the signer needs, when all of them exist.
    var credentials: (p12: URL, password: String, profile: URL, profileInfo: ProvisioningProfile)? {
        guard hasCertificate, let password, let profile,
              FileManager.default.fileExists(atPath: profileURL.path) else { return nil }
        return (p12URL, password, profileURL, profile)
    }

    var teamIdentifier: String? { profile?.teamIdentifier }

    var summary: String {
        guard hasCertificate else { return "No certificate imported" }
        var parts = [certificateName ?? "Certificate"]
        if let team = profile?.teamIdentifier { parts.append("Team \(team)") }
        return parts.joined(separator: " · ")
    }

    // MARK: Importing

    func importCertificate(from url: URL, password: String) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        guard let data = try? Data(contentsOf: url) else {
            throw ImportFailure.unreadable
        }
        guard let identity = try Self.identity(in: data, password: password) else {
            throw ImportFailure.wrongPassword
        }

        let name = Self.subject(of: identity) ?? "Certificate"

        let staging = folder.appendingPathComponent("incoming.p12")
        try? FileManager.default.removeItem(at: staging)
        try data.write(to: staging, options: .atomic)
        try? FileManager.default.removeItem(at: p12URL)
        try FileManager.default.moveItem(at: staging, to: p12URL)

        Keychain.set(password, service: Self.service, account: passwordAccount)
        cachedPassword = password
        hasCertificate = true
        certificateName = name
    }

    func importProfile(from url: URL) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        guard let data = try? Data(contentsOf: url) else {
            throw ProvisioningProfile.Failure.unreadable
        }

        let staging = folder.appendingPathComponent("incoming.mobileprovision")
        try? FileManager.default.removeItem(at: staging)
        try data.write(to: staging, options: .atomic)

        let parsed = try ProvisioningProfile.load(from: staging)
        try? FileManager.default.removeItem(at: profileURL)
        try FileManager.default.moveItem(at: staging, to: profileURL)
        profile = parsed
    }

    func removeAll() {
        try? FileManager.default.removeItem(at: p12URL)
        try? FileManager.default.removeItem(at: profileURL)
        Keychain.remove(service: Self.service, account: passwordAccount)
        cachedPassword = nil
        hasCertificate = false
        certificateName = nil
        profile = nil
    }

    // MARK: Restoring

    private func restore() {
        if FileManager.default.fileExists(atPath: p12URL.path),
           let password = Keychain.value(service: Self.service, account: passwordAccount),
           let data = try? Data(contentsOf: p12URL),
           let identity = try? Self.identity(in: data, password: password) {
            cachedPassword = password
            hasCertificate = true
            certificateName = Self.subject(of: identity) ?? "Certificate"
        }
        if FileManager.default.fileExists(atPath: profileURL.path) {
            profile = try? ProvisioningProfile.load(from: profileURL)
        }
    }

    // MARK: Certificate inspection

    private static let service = "com.sidedeck.launcher.signing"

    private static func identity(in data: Data, password: String) throws -> SecIdentity? {
        var items: CFArray?
        let options = [kSecImportExportPassphrase as String: password] as CFDictionary
        let status = SecPKCS12Import(data as CFData, options, &items)
        guard status == errSecSuccess else { throw ImportFailure.wrongPassword }
        guard let entries = items as? [[String: Any]],
              let identity = entries.first?[kSecImportItemIdentity as String] else {
            return nil
        }
        return (identity as! SecIdentity)
    }

    /// "Apple Development: you@example.com (TEAMID)" — the certificate's name.
    private static func subject(of identity: SecIdentity) -> String? {
        var certificate: SecCertificate?
        guard SecIdentityCopyCertificate(identity, &certificate) == errSecSuccess,
              let certificate else { return nil }
        return SecCertificateCopySubjectSummary(certificate) as String?
    }

    enum ImportFailure: LocalizedError {
        case unreadable
        case wrongPassword

        var errorDescription: String? {
            switch self {
            case .unreadable:
                return "That file couldn't be read. Pick your signing certificate (.p12)."
            case .wrongPassword:
                return "The password doesn't open that .p12. Check it with whoever issued the certificate."
            }
        }
    }
}

// MARK: - Keychain

private enum Keychain {
    static func set(_ value: String, service: String, account: String) {
        let data = Data(value.utf8)
        remove(service: service, account: account)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    static func value(service: String, account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func remove(service: String, account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
    }
}
