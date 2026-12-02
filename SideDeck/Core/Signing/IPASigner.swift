import Foundation
import ZIPFoundation
import Zsign

/// A signed IPA ready to be served to iOS.
struct SignedPackage {
    let ipaURL: URL
    let workDirectory: URL
    let appName: String
    let bundleIdentifier: String
    let version: String
    /// True when the profile forced a different bundle identifier on the app.
    let rewroteIdentifier: Bool

    func cleanUp() {
        try? FileManager.default.removeItem(at: workDirectory)
    }
}

enum SignerError: LocalizedError {
    case notAnIPA
    case noAppBundle
    case missingInfoPlist
    case wrongPlatform
    case incompatibleProfile(String)
    case signingFailed
    case archiveFailed

    var errorDescription: String? {
        switch self {
        case .notAnIPA:
            return "That download isn't a readable .ipa."
        case .noAppBundle:
            return "The .ipa has no Payload folder with an app inside it."
        case .missingInfoPlist:
            return "The app inside the .ipa has no Info.plist."
        case .wrongPlatform:
            return "That build is not an iOS app."
        case .incompatibleProfile(let appID):
            return "Your provisioning profile is locked to \(appID) and can't be rewritten for this app. Use a profile with a wildcard App ID (TEAMID.*)."
        case .signingFailed:
            return "Signing failed. The usual cause is a .p12 that doesn't match the .mobileprovision, or a profile that has been revoked."
        case .archiveFailed:
            return "The .ipa couldn't be unpacked or repacked."
        }
    }
}

/// Unpacks an IPA, signs the app inside it with the user's certificate, and
/// repacks it. Runs off the main thread — zsign is synchronous and CPU-bound.
enum IPASigner {

    static func sign(ipa: URL,
                     certificate: URL,
                     password: String,
                     profile: ProvisioningProfile,
                     profileURL: URL,
                     progress: @escaping (String) -> Void) throws -> SignedPackage {

        if let expiration = profile.expiration,
           Calendar.current.date(byAdding: .day, value: 1, to: Date())! > expiration {
            throw ProvisioningProfile.Failure.expired(expiration)
        }

        let work = FileManager.default.temporaryDirectory
            .appendingPathComponent("sidedeck-sign-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)

        let extracted = work.appendingPathComponent("extracted", isDirectory: true)
        progress("Unpacking the app…")
        do {
            try FileManager.default.unzipItem(at: ipa, to: extracted)
        } catch {
            try? FileManager.default.removeItem(at: work)
            throw SignerError.notAnIPA
        }

        let payload = extracted.appendingPathComponent("Payload", isDirectory: true)
        let contents = (try? FileManager.default.contentsOfDirectory(at: payload,
                                                                    includingPropertiesForKeys: nil)) ?? []
        guard let appURL = contents.first(where: { $0.pathExtension.lowercased() == "app" }) else {
            try? FileManager.default.removeItem(at: work)
            throw SignerError.noAppBundle
        }

        let infoURL = appURL.appendingPathComponent("Info.plist")
        guard let infoData = try? Data(contentsOf: infoURL),
              let infoObject = try? PropertyListSerialization.propertyList(from: infoData,
                                                                          options: [],
                                                                          format: nil),
              let info = infoObject as? [String: Any] else {
            try? FileManager.default.removeItem(at: work)
            throw SignerError.missingInfoPlist
        }

        if let platform = info["CFBundleSupportedPlatforms"] as? [String],
           !platform.contains("iPhoneOS") {
            try? FileManager.default.removeItem(at: work)
            throw SignerError.wrongPlatform
        }

        let bundleIdentifier = info["CFBundleIdentifier"] as? String ?? ""
        var displayName = info["CFBundleDisplayName"] as? String
            ?? info["CFBundleName"] as? String
            ?? appURL.deletingPathExtension().lastPathComponent

        // iOS refuses an install when the app's bundle identifier does not match
        // the profile's App ID, so a locked profile rewrites the app.
        var customIdentifier = ""
        var rewrote = false
        if !profile.allows(bundleIdentifier: bundleIdentifier) {
            guard let forced = profile.forcedIdentifier() else {
                try? FileManager.default.removeItem(at: work)
                throw SignerError.incompatibleProfile(profile.appIdentifier ?? "another app")
            }
            customIdentifier = forced
            rewrote = true
        }

        progress("Signing with your certificate…")
        let signed = Zsign.sign(appPath: appURL.path,
                                provisionPath: profileURL.path,
                                p12Path: certificate.path,
                                p12Password: password,
                                entitlementsPath: "",
                                customIdentifier: customIdentifier,
                                customName: "",
                                customVersion: "",
                                adhoc: false,
                                removeProvision: false)
        guard signed else {
            try? FileManager.default.removeItem(at: work)
            throw SignerError.signingFailed
        }

        // Read the values back: a rewritten bundle identifier only exists now.
        var finalBundle = bundleIdentifier
        var finalVersion = info["CFBundleShortVersionString"] as? String ?? "1.0"
        if let signedInfo = try? Data(contentsOf: infoURL),
           let signedObject = try? PropertyListSerialization.propertyList(from: signedInfo,
                                                                         options: [],
                                                                         format: nil),
           let dictionary = signedObject as? [String: Any] {
            finalBundle = dictionary["CFBundleIdentifier"] as? String ?? finalBundle
            finalVersion = dictionary["CFBundleShortVersionString"] as? String ?? finalVersion
            displayName = dictionary["CFBundleDisplayName"] as? String
                ?? dictionary["CFBundleName"] as? String
                ?? displayName
        }

        progress("Repacking the signed app…")
        let output = work.appendingPathComponent("Install.ipa")
        do {
            try FileManager.default.zipItem(at: extracted,
                                            to: output,
                                            shouldKeepParent: false,
                                            compressionMethod: .deflate)
        } catch {
            try? FileManager.default.removeItem(at: work)
            throw SignerError.archiveFailed
        }

        try? FileManager.default.removeItem(at: extracted)

        return SignedPackage(ipaURL: output,
                             workDirectory: work,
                             appName: displayName,
                             bundleIdentifier: finalBundle,
                             version: finalVersion,
                             rewroteIdentifier: rewrote)
    }
}
