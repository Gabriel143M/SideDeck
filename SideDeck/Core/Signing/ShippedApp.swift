import Foundation
import ZIPFoundation

/// What a downloaded build already carries.
///
/// Most store listings ship an app Apple has already signed — an enterprise
/// build, or a development build whose profile was made for the device. iOS
/// installs those exactly as they are, so SideDeck needs no certificate of its
/// own to put them on the Home Screen. A certificate only matters for builds
/// that arrive unsigned or with a dead profile: those have to be re-signed
/// before iOS will accept them.
struct ShippedApp {
    let appName: String
    let bundleIdentifier: String
    let version: String
    /// A code signature plus a live profile: iOS may accept the build untouched.
    let isSigned: Bool
    let profileExpiration: Date?
    let provisionsAllDevices: Bool

    enum Failure: LocalizedError {
        case unreadable
        case notSigned

        var errorDescription: String? {
            switch self {
            case .unreadable:
                return "That download isn't a readable .ipa."
            case .notSigned:
                return "This build isn't signed for iOS, or its signing profile has expired, so it only installs once something signs it. SideDeck hands it to kSign automatically; import a .p12 and its .mobileprovision in Settings ▸ Signing to sign it here instead."
            }
        }
    }
}

extension ShippedApp {

    /// Reads the app's identity and signature state straight out of the archive,
    /// without unpacking the whole IPA.
    static func read(ipa: URL) -> ShippedApp? {
        guard let archive = Archive(url: ipa, accessMode: .read) else { return nil }

        func data(at path: String) -> Data? {
            guard let entry = archive[path] else { return nil }
            var collected = Data()
            do {
                _ = try archive.extract(entry) { collected.append($0) }
            } catch {
                return nil
            }
            return collected.isEmpty ? nil : collected
        }

        // The top-level bundle: Payload/<Name>.app/Info.plist
        let appBundle = archive.compactMap { entry -> String? in
            let parts = entry.path.split(separator: "/")
            guard parts.count == 3, parts[0] == "Payload",
                  parts[1].hasSuffix(".app"), parts[2] == "Info.plist" else { return nil }
            return String(parts[1])
        }.first

        guard let appBundle,
              let infoData = data(at: "Payload/\(appBundle)/Info.plist"),
              let info = (try? PropertyListSerialization.propertyList(from: infoData,
                                                                     options: [],
                                                                     format: nil)) as? [String: Any] else {
            return nil
        }

        let bundleIdentifier = info["CFBundleIdentifier"] as? String ?? ""
        let appName = info["CFBundleDisplayName"] as? String
            ?? info["CFBundleName"] as? String
            ?? String(appBundle.dropLast(4))
        let version = info["CFBundleShortVersionString"] as? String ?? "1.0"

        let profileData = data(at: "Payload/\(appBundle)/embedded.mobileprovision")
        let profile = profileData.flatMap(ProvisioningProfile.dictionary(in:))
        let expiration = profile?["ExpirationDate"] as? Date
        let provisionsAllDevices = profile?["ProvisionsAllDevices"] as? Bool ?? false

        // Presence checks only: pulling a 100 MB executable into memory to look
        // at it would be pointless.
        let hasSignature = archive["Payload/\(appBundle)/_CodeSignature/CodeResources"] != nil
        var hasExecutable = true
        if let executable = info["CFBundleExecutable"] as? String {
            hasExecutable = archive["Payload/\(appBundle)/\(executable)"] != nil
        }
        let isLive = expiration.map { $0 > Date() } ?? false

        return ShippedApp(appName: appName,
                          bundleIdentifier: bundleIdentifier,
                          version: version,
                          isSigned: hasSignature && hasExecutable && isLive,
                          profileExpiration: expiration,
                          provisionsAllDevices: provisionsAllDevices)
    }

    /// Packages the download exactly as it arrived, for the local install server.
    static func package(ipa: URL) throws -> SignedPackage {
        guard let app = read(ipa: ipa) else { throw Failure.unreadable }
        guard app.isSigned else { throw Failure.notSigned }

        let work = FileManager.default.temporaryDirectory
            .appendingPathComponent("sidedeck-shipped-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)

        let destination = work.appendingPathComponent("Install.ipa")
        do {
            try FileManager.default.moveItem(at: ipa, to: destination)
        } catch {
            try? FileManager.default.removeItem(at: work)
            throw Failure.unreadable
        }

        return SignedPackage(ipaURL: destination,
                             workDirectory: work,
                             appName: app.appName,
                             bundleIdentifier: app.bundleIdentifier,
                             version: app.version,
                             rewroteIdentifier: false)
    }
}
