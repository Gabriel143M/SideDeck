import Foundation

// MARK: - URL helpers

/// Turns a loose URL string (with or without a scheme) into a URL.
/// "example.com/x.json" becomes https://example.com/x.json, while "mailto:"
/// and "instagram://app" are left as custom schemes.
func webURL(_ raw: String?) -> URL? {
    guard var text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
        return nil
    }

    if !text.contains("://") {
        if let colon = text.firstIndex(of: ":"), colon != text.startIndex {
            let scheme = text[text.startIndex..<colon]
            let looksLikeScheme = scheme.first?.isLetter == true
                && scheme.allSatisfy { $0.isLetter || $0.isNumber || $0 == "+" || $0 == "-" || $0 == "." }
            if !looksLikeScheme {
                text = "https://" + text
            }
        } else {
            text = "https://" + text
        }
    }

    return URL(string: text)
}

/// Bytes -> "12.4 MB" (or "—" when the source did not provide a size).
func formattedBytes(_ value: Double?) -> String {
    guard let value, value > 0 else { return "—" }
    let formatter = ByteCountFormatter()
    formatter.allowedUnits = [.useMB, .useKB, .useGB]
    formatter.countStyle = .file
    return formatter.string(fromByteCount: Int64(value))
}

/// "2024-08-12" or an ISO timestamp -> "Aug 12, 2024" (or nil when unparseable).
func formattedDate(_ raw: String?) -> String? {
    guard let raw, !raw.isEmpty else { return nil }

    let iso = ISO8601DateFormatter()
    iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let date = iso.date(from: raw) ?? ISO8601DateFormatter().date(from: raw) {
        return date.formatted(date: .abbreviated, time: .omitted)
    }

    let dayOnly = DateFormatter()
    dayOnly.locale = Locale(identifier: "en_US_POSIX")
    dayOnly.dateFormat = "yyyy-MM-dd"
    if let date = dayOnly.date(from: raw) {
        return date.formatted(date: .abbreviated, time: .omitted)
    }
    return nil
}

// MARK: - Source

/// An AltStore / SideStore "AltSource" repository document.
/// Reference: faq.altstore.io/developers/make-a-source
struct AltSource: Codable, Hashable {
    var name: String
    var identifier: String?
    var subtitle: String?
    var sourceDescription: String?
    var iconURL: String?
    var headerURL: String?
    var website: String?
    var tintColor: String?
    var nsfw: Bool?
    var featuredApps: [String]?
    var apps: [StoreApp]?
    var news: [SourceNews]?

    /// Apps in this source, tolerating sources that omit the key entirely.
    var appList: [StoreApp] { apps ?? [] }

    enum CodingKeys: String, CodingKey {
        case name
        case identifier
        case subtitle
        case sourceDescription = "description"
        case iconURL
        case headerURL
        case website
        case tintColor
        case nsfw
        case featuredApps
        case apps
        case news
    }
}

// MARK: - App

struct StoreApp: Codable, Hashable {
    var name: String
    var bundleIdentifier: String
    var developerName: String?
    var subtitle: String?
    var localizedDescription: String?
    var iconURL: String?
    var tintColor: String?
    var category: String?
    var screenshots: [String]?
    var versions: [StoreVersion]?
    /// Deprecated in the format but still used by older sources.
    var downloadURL: String?
    var size: Double?
    var beta: Bool?

    /// Decoding accepts an extra key (`screenshotURLs`) that has no stored
    /// property, so it lives in its own enum: that keeps `encode(to:)`
    /// synthesised from the properties alone.
    private enum DecodingKeys: String, CodingKey {
        case name
        case bundleIdentifier
        case developerName
        case subtitle
        case localizedDescription
        case iconURL
        case tintColor
        case category
        case screenshots
        case screenshotURLs
        case versions
        case downloadURL
        case size
        case beta
    }

    /// Decoded field by field, because real sources break the format in ways a
    /// strict `Codable` decode rejects wholesale. AltStore's own source sends a
    /// dictionary where `screenshots` should be an array, and one such field
    /// used to make the whole source unreadable.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DecodingKeys.self)

        name = try container.decode(String.self, forKey: .name)
        bundleIdentifier = try container.decode(String.self, forKey: .bundleIdentifier)
        developerName = try? container.decodeIfPresent(String.self, forKey: .developerName)
        subtitle = try? container.decodeIfPresent(String.self, forKey: .subtitle)
        localizedDescription = try? container.decodeIfPresent(String.self, forKey: .localizedDescription)
        iconURL = try? container.decodeIfPresent(String.self, forKey: .iconURL)
        tintColor = try? container.decodeIfPresent(String.self, forKey: .tintColor)
        category = try? container.decodeIfPresent(String.self, forKey: .category)

        // Newer documents use `screenshotURLs`; anything that isn't a plain
        // array of strings is dropped rather than failing the app.
        screenshots = (try? container.decodeIfPresent([String].self, forKey: .screenshotURLs))
            ?? (try? container.decodeIfPresent([String].self, forKey: .screenshots))

        versions = try? container.decodeIfPresent([StoreVersion].self, forKey: .versions)
        downloadURL = try? container.decodeIfPresent(String.self, forKey: .downloadURL)
        beta = try? container.decodeIfPresent(Bool.self, forKey: .beta)

        if let number = try? container.decodeIfPresent(Double.self, forKey: .size) {
            size = number
        } else if let text = try? container.decodeIfPresent(String.self, forKey: .size) {
            size = Double(text)
        } else {
            size = nil
        }
    }

    var latestVersion: StoreVersion? { versions?.first }

    /// The IPA this listing should install.
    var ipaURL: String? { latestVersion?.downloadURL ?? downloadURL }

    var displayVersion: String? {
        guard let latest = latestVersion else { return nil }
        if let build = latest.buildVersion, !build.isEmpty {
            return "\(latest.version) (\(build))"
        }
        return latest.version
    }

    var resolvedSize: Double? { latestVersion?.size ?? size }

    var minOSVersion: String? { latestVersion?.minOSVersion }

    func matches(_ query: String) -> Bool {
        let needle = query.lowercased()
        if needle.isEmpty { return true }
        return name.lowercased().contains(needle)
            || bundleIdentifier.lowercased().contains(needle)
            || (developerName?.lowercased().contains(needle) ?? false)
            || (subtitle?.lowercased().contains(needle) ?? false)
            || (category?.lowercased().contains(needle) ?? false)
    }
}

// MARK: - Version

struct StoreVersion: Codable, Hashable {
    var version: String
    var buildVersion: String?
    var date: String?
    var localizedDescription: String?
    var downloadURL: String?
    var size: Double?
    var minOSVersion: String?
    var maxOSVersion: String?
}

// MARK: - News

struct SourceNews: Codable, Hashable {
    var title: String?
    var identifier: String?
    var caption: String?
    var date: String?
    var imageURL: String?
    var appID: String?
    var url: String?
}
