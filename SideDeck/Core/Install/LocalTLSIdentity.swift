import Foundation
import Network
import Security

/// The TLS identity the local install server presents.
///
/// iOS's installer refuses an install manifest that is not served over HTTPS
/// with a certificate the device trusts, and it ignores plain HTTP entirely.
/// The certificate here is issued by SideDeck's own CA, name-constrained to
/// `sidedeck.backloop.dev` (which resolves to 127.0.0.1), so it can only ever
/// vouch for this one loopback host. The phone trusts that CA after the user
/// installs the profile in Settings ▸ Signing.
enum LocalTLSIdentity {

    /// Resolves to 127.0.0.1; Apple requires a name, not a bare IP.
    static let host = "sidedeck.backloop.dev"
    static let p12Resource = "SideDeckLocalTLS"
    static let p12Password = "sidedeck"
    static let trustProfileResource = "SideDeckLocalCA"
    static let trustProfileExtension = "mobileconfig"

    enum Failure: LocalizedError {
        case missingCertificate
        case unusableCertificate

        var errorDescription: String? {
            switch self {
            case .missingCertificate:
                return "The local install certificate is missing from the app bundle."
            case .unusableCertificate:
                return "The local install certificate couldn't be loaded."
            }
        }
    }

    static func makeServerIdentity() throws -> sec_identity_t {
        guard let url = Bundle.main.url(forResource: p12Resource, withExtension: "p12") else {
            throw Failure.missingCertificate
        }
        guard let data = try? Data(contentsOf: url) else { throw Failure.missingCertificate }

        var items: CFArray?
        let options = [kSecImportExportPassphrase as String: p12Password] as CFDictionary
        guard SecPKCS12Import(data as CFData, options, &items) == errSecSuccess,
              let entries = items as? [[String: Any]],
              let raw = entries.first?[kSecImportItemIdentity as String] else {
            throw Failure.unusableCertificate
        }

        let identity = raw as! SecIdentity
        guard let server = sec_identity_create(identity) else { throw Failure.unusableCertificate }
        return server
    }

    /// The CA profile the user installs once, so the phone trusts the server.
    static var trustProfileURL: URL? {
        Bundle.main.url(forResource: trustProfileResource, withExtension: trustProfileExtension)
    }

    static var trustProfileData: Data? {
        guard let url = trustProfileURL else { return nil }
        return try? Data(contentsOf: url)
    }
}
