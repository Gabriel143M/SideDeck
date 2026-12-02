import Foundation

/// A `.mobileprovision` file.
///
/// Apple wraps the profile plist in a CMS (PKCS#7) envelope, so the XML is not
/// the whole file: it sits inside the binary container. Extracting the plist
/// text and parsing that is how every signer reads a profile.
struct ProvisioningProfile: Equatable {

    let name: String
    let uuid: String
    let teamIdentifier: String?
    /// `TEAMID.com.example.app` or `TEAMID.*`
    let appIdentifier: String?
    let expiration: Date?
    let platforms: [String]
    let deviceCount: Int

    enum Failure: LocalizedError {
        case unreadable
        case notAProfile
        case expired(Date)

        var errorDescription: String? {
            switch self {
            case .unreadable:
                return "That file couldn't be read. Pick the .mobileprovision that came with your certificate."
            case .notAProfile:
                return "That isn't a provisioning profile. It should end in .mobileprovision and start with an Apple certificate."
            case .expired(let date):
                return "That provisioning profile expired on \(date.formatted(date: .abbreviated, time: .omitted)). Get a fresh one from your signing service."
            }
        }
    }

    // MARK: Derived

    var isExpired: Bool {
        guard let expiration else { return false }
        return expiration < Date()
    }

    var isWildcard: Bool {
        guard let appIdentifier else { return false }
        return appIdentifier.hasSuffix("*")
    }

    /// Days left before iOS refuses the profile (nil when it has no date).
    var daysRemaining: Int? {
        guard let expiration else { return nil }
        return Calendar.current.dateComponents([.day], from: Date(), to: expiration).day
    }

    /// Whether this profile may sign an app with `bundleIdentifier`.
    func allows(bundleIdentifier: String) -> Bool {
        guard let appIdentifier else { return true }
        if isWildcard { return true }
        return appIdentifier == bundleIdentifier
    }

    /// Bundle identifier a non-wildcard profile forces on the app: the App ID
    /// without the team prefix. Signers rewrite the app to it, because iOS
    /// refuses an install whose App ID does not match the profile.
    func forcedIdentifier() -> String? {
        guard let appIdentifier, !isWildcard, let dot = appIdentifier.firstIndex(of: ".") else {
            return nil
        }
        return String(appIdentifier[appIdentifier.index(after: dot)...])
    }

    // MARK: Loading

    static func load(from url: URL) throws -> ProvisioningProfile {
        guard let data = try? Data(contentsOf: url) else { throw Failure.unreadable }
        guard let dictionary = dictionary(in: data) else { throw Failure.notAProfile }

        let name = dictionary["Name"] as? String ?? "Certificate profile"
        let uuid = dictionary["UUID"] as? String ?? ""
        let team = (dictionary["TeamIdentifier"] as? [String])?.first
        let entitlements = dictionary["Entitlements"] as? [String: Any]
        let appIdentifier = entitlements?["application-identifier"] as? String
        let expiration = dictionary["ExpirationDate"] as? Date
        let platforms = dictionary["Platform"] as? [String] ?? []
        let devices = dictionary["ProvisionedDevices"] as? [Any] ?? []

        let profile = ProvisioningProfile(name: name,
                                          uuid: uuid,
                                          teamIdentifier: team,
                                          appIdentifier: appIdentifier,
                                          expiration: expiration,
                                          platforms: platforms,
                                          deviceCount: devices.count)

        if let expiration, expiration < Date() {
            throw Failure.expired(expiration)
        }
        return profile
    }

    /// The profile's plist as it sits inside the CMS envelope, without the
    /// expiry check `load` applies. Reading the profile that ships inside a
    /// downloaded app needs this: an expired one still tells us what it was.
    static func dictionary(in data: Data) -> [String: Any]? {
        guard let plist = embeddedPlist(in: data),
              let object = try? PropertyListSerialization.propertyList(from: plist,
                                                                      options: [],
                                                                      format: nil) else {
            return nil
        }
        return object as? [String: Any]
    }

    /// Pulls the XML plist out of the CMS envelope.
    private static func embeddedPlist(in data: Data) -> Data? {
        if let direct = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
           direct is [String: Any] {
            return data
        }

        let text = String(decoding: data, as: UTF8.self)
        guard let start = text.range(of: "<?xml"),
              let end = text.range(of: "</plist>", options: .backwards),
              start.lowerBound < end.upperBound else {
            return nil
        }
        return String(text[start.lowerBound..<end.upperBound]).data(using: .utf8)
    }
}
