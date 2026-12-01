import Foundation
import Combine

/// What the latest published build is, if it is newer than this one.
struct UpdateInfo: Equatable {
    let version: String
    let notes: String?
    let ipaURL: String
    let pageURL: String?
}

/// Checks GitHub Releases for a newer SideDeck.
///
/// iOS gives a sideloaded app no way to update itself, so this only *detects*
/// the update and hands the new IPA to whichever engine is selected — the
/// signing still happens in kSign/ESign/SideStore.
@MainActor
final class UpdateChecker: ObservableObject {

    enum State: Equatable {
        case idle
        case checking
        case upToDate(String)
        case available(UpdateInfo)
        case failed(String)
    }

    /// Where releases are published. Keep in step with the repository.
    static let owner = "Gabriel143M"
    static let repo = "SideDeck"

    @Published private(set) var state: State = .idle

    var availableUpdate: UpdateInfo? {
        if case .available(let info) = state { return info }
        return nil
    }

    var isChecking: Bool {
        if case .checking = state { return true }
        return false
    }

    static var installedVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
    }

    /// Called on launch: silent, and a no-op once an update is already known.
    func checkIfNeeded() async {
        if isChecking || availableUpdate != nil { return }
        await check()
    }

    func check() async {
        guard !isChecking else { return }
        let current = Self.installedVersion
        state = .checking

        guard let endpoint = URL(string: "https://api.github.com/repos/\(Self.owner)/\(Self.repo)/releases/latest") else {
            state = .failed("The update URL is malformed.")
            return
        }

        var request = URLRequest(url: endpoint)
        request.timeoutInterval = 20
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("SideDeck/\(current) (iOS)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0

            // No releases published yet is not an error.
            if status == 404 {
                state = .upToDate(current)
                return
            }
            guard (200...299).contains(status) else {
                state = .failed("GitHub replied with HTTP \(status).")
                return
            }

            let release = try JSONDecoder().decode(Release.self, from: data)
            let latest = release.tagName.hasPrefix("v")
                ? String(release.tagName.dropFirst())
                : release.tagName

            guard Self.isNewer(latest, than: current) else {
                state = .upToDate(latest)
                return
            }
            guard let asset = release.assets.first(where: { $0.name.lowercased().hasSuffix(".ipa") }) else {
                state = .failed("\(release.tagName) is published without an IPA attached.")
                return
            }

            state = .available(UpdateInfo(version: latest,
                                          notes: release.body,
                                          ipaURL: asset.url.absoluteString,
                                          pageURL: release.pageURL))
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    // MARK: - Version comparison

    /// "1.10.0" is newer than "1.9.2"; equal or older returns false.
    static func isNewer(_ candidate: String, than current: String) -> Bool {
        let left = components(candidate)
        let right = components(current)
        for index in 0..<max(left.count, right.count) {
            let a = index < left.count ? left[index] : 0
            let b = index < right.count ? right[index] : 0
            if a != b { return a > b }
        }
        return false
    }

    private static func components(_ raw: String) -> [Int] {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("v") || text.hasPrefix("V") { text.removeFirst() }
        return text.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
    }

    // MARK: - Wire format

    private struct Release: Decodable {
        struct Asset: Decodable {
            let name: String
            let url: URL

            enum CodingKeys: String, CodingKey {
                case name
                case url = "browser_download_url"
            }
        }

        let tagName: String
        let body: String?
        let pageURL: String?
        let assets: [Asset]

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case body
            case pageURL = "html_url"
            case assets
        }
    }
}
