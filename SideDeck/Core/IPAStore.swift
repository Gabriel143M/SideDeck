import Foundation
import Combine

/// An app SideDeck already installed whose source now has a newer build.
struct AppUpdate: Identifiable, Hashable {
    let installed: InstalledApp
    let hit: AppHit
    let version: String

    var id: String { installed.id + "|" + version }
}

/// The catalog behind the App Store tab.
///
/// It is not Apple's storefront: every listing here is an `.ipa` that SideDeck
/// can download, sign with your certificate and install. The apps come from the
/// GitHub projects that publish their own builds plus every first-party source
/// SideDeck recommends, so the shop is as wide as the app's whole catalog.
@MainActor
final class IPAStore: ObservableObject {

    /// All listings, already de-duplicated and sorted by name.
    @Published private(set) var apps: [AppHit] = []
    @Published private(set) var isLoading = false
    @Published private(set) var loadedAt: Date?
    @Published private(set) var failure: String?

    /// The category chip that is selected: "all" or an `AppCategory` raw value.
    @Published var shelfID = "all"

    /// How many sources one refresh asks.
    let sourceCount = IPAStore.sourceURLs.count

    private var sourceIDs: [String: UUID] = [:]

    /// Everything the shop reads: the projects' own releases first, then every
    /// source recommended in Sources. Only first-party builds are listed — no
    /// re-uploads, no signing-service mirrors.
    static var sourceURLs: [String] {
        [GitHubIPAs.sourceURL] + RecommendedSource.all.map(\.url)
    }

    // MARK: Loading

    func load(force: Bool = false) async {
        guard !isLoading else { return }
        if !force, loadedAt != nil { return }

        isLoading = true
        failure = nil

        let urls = Self.sourceURLs
        let results = await withTaskGroup(of: (String, AltSource?).self) { group in
            for raw in urls {
                group.addTask {
                    guard let url = URL(string: raw) else { return (raw, nil) }
                    return (raw, await Self.document(from: url))
                }
            }
            var collected: [(String, AltSource?)] = []
            for await result in group { collected.append(result) }
            return collected
        }

        var byBundle: [String: AppHit] = [:]
        var answered = 0

        for (raw, source) in results {
            guard let source else { continue }
            answered += 1
            let id = sourceID(for: raw)
            for app in source.appList {
                // A listing without a download link is not installable, so it
                // has no place in a store made of .ipa files.
                guard app.ipaURL != nil else { continue }
                // A patched copy of somebody else's App Store app is not a
                // listing this store can hand out.
                guard !Self.isPatchedAppStoreCopy(app) else { continue }
                let key = app.bundleIdentifier.lowercased()
                let hit = AppHit(sourceID: id, sourceName: source.name, app: app)
                if let existing = byBundle[key] {
                    if Self.richness(app) > Self.richness(existing.app) {
                        byBundle[key] = hit
                    }
                } else {
                    byBundle[key] = hit
                }
            }
        }

        apps = byBundle.values.sorted {
            $0.app.name.localizedCaseInsensitiveCompare($1.app.name) == .orderedAscending
        }
        loadedAt = Date()
        isLoading = false

        if apps.isEmpty {
            failure = answered == 0
                ? "No source answered. Check your connection and pull to refresh."
                : "Every source answered, but none of them lists an installable .ipa right now."
            return
        }

        await fillMissingIcons()
    }

    // MARK: Filtering

    /// The listings a query and the selected category leave.
    func hits(matching query: String) -> [AppHit] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return apps.filter { hit in
            if shelfID != "all", hit.app.resolvedCategory.rawValue != shelfID { return false }
            return hit.app.matches(needle)
        }
    }

    /// Apps grouped by category, or one section when a chip is selected.
    func sections(matching query: String) -> [SourceSection] {
        let filtered = hits(matching: query)

        if shelfID != "all" {
            guard !filtered.isEmpty,
                  let category = AppCategory(rawValue: shelfID) else { return [] }
            return [SourceSection(id: category.rawValue,
                                  title: category.title,
                                  subtitle: Self.countText(filtered.count),
                                  apps: filtered)]
        }

        let grouped = Dictionary(grouping: filtered) { $0.app.resolvedCategory }
        return AppCategory.allCases.compactMap { category in
            guard let apps = grouped[category], !apps.isEmpty else { return nil }
            return SourceSection(id: category.rawValue,
                                 title: category.title,
                                 subtitle: Self.countText(apps.count),
                                 apps: apps)
        }
    }

    /// How many listings each chip would show.
    func count(for category: AppCategory?) -> Int {
        guard let category else { return apps.count }
        return apps.reduce(0) { total, hit in
            total + (hit.app.resolvedCategory == category ? 1 : 0)
        }
    }

    // MARK: Updates

    /// Apps SideDeck installed whose source now lists a newer build. The compare
    /// uses the plain version number, not the build suffix, so a rebuilt copy of
    /// the same version is not offered as an update.
    func updates(installed: [InstalledApp]) -> [AppUpdate] {
        installed.compactMap { record in
            guard let hit = apps.first(where: {
                $0.app.bundleIdentifier.caseInsensitiveCompare(record.bundleID) == .orderedSame
            }) else { return nil }

            guard let version = hit.app.latestVersion?.version ?? hit.app.displayVersion,
                  let current = record.version,
                  UpdateChecker.isNewer(version, than: current) else { return nil }

            return AppUpdate(installed: record, hit: hit, version: version)
        }
    }

    // MARK: Icons

    /// GitHub releases rarely ship an icon and some sources leave it out. Apple
    /// still knows the app, so each missing bundle id is asked about once — a
    /// bounded number per refresh, so opening the tab stays quick.
    private func fillMissingIcons(limit: Int = 60) async {
        var pending = apps.filter { hit in
            guard let icon = hit.app.iconURL, !icon.isEmpty else { return true }
            return AppIconPolicy.isPersonalPhoto(icon)
        }
        .prefix(limit)
        .map { $0.app.bundleIdentifier.lowercased() }

        guard !pending.isEmpty else { return }

        let found = await withTaskGroup(of: (String, String?).self) { group -> [(String, String?)] in
            var collected: [(String, String?)] = []
            // Four at a time: Apple answers fast, but not to a burst of hundreds.
            for _ in 0..<min(4, pending.count) {
                let key = pending.removeFirst()
                group.addTask { (key, await StoreArtwork.lookup(forBundleID: key)) }
            }
            for await result in group {
                collected.append(result)
                if !pending.isEmpty {
                    let key = pending.removeFirst()
                    group.addTask { (key, await StoreArtwork.lookup(forBundleID: key)) }
                }
            }
            return collected
        }

        var artwork: [String: String] = [:]
        for (key, url) in found {
            if let url { artwork[key] = url }
        }

        guard !artwork.isEmpty else { return }
        for index in apps.indices {
            let key = apps[index].app.bundleIdentifier.lowercased()
            guard let url = artwork[key] else { continue }
            guard apps[index].app.iconURL?.isEmpty != false
                || AppIconPolicy.isPersonalPhoto(apps[index].app.iconURL ?? "") else { continue }
            apps[index].app.iconURL = url
        }
    }

    // MARK: Popular

    /// The apps people actually come looking for, in the order they lead the
    /// shop. Only the ones the catalog has are shown.
    static let popularBundleIDs: [String] = [
        "ph.telegra.Telegraph",
        "org.spotube.spotube.Spotube",
        "stream.yattee.app",
        "com.moonlight-stream.Moonlight",
        "com.rileytestut.Delta",
        "org.ppsspp.ppsspp",
        "com.utmapp.UTM",
        "app.ish.iSH",
        "app.aidoku.Aidoku",
        "org.jellyfin.swiftfin",
        "com.audiobookshelf.app",
        "org.open-archive.save",
        "net.kdt.pojavlauncher",
        "com.rileytestut.AltStore",
        "com.sidestore.sidestore",
        "thewonderofyou.Feather",
        "thebaselab.VS-Code",
        "com.libretro.RetroArchiOS11",
        "me.oatmealdome.dolphinios-njb",
        "org.provenance-emu.provenance",
        "io.bluewallet.bluewallet",
        "com.bitwarden.authenticator",
        "com.mattermost.rn",
        "chat.rocket.ios",
        "com.xitrix.iTorrent2"
    ]

    /// The well-known apps the catalog has, for the rail at the top of the shop.
    func popular(limit: Int = 16) -> [AppHit] {
        var byBundle: [String: AppHit] = [:]
        for hit in apps {
            let key = hit.app.bundleIdentifier.lowercased()
            if byBundle[key] == nil { byBundle[key] = hit }
        }
        let ordered = Self.popularBundleIDs.compactMap { byBundle[$0.lowercased()] }
        return Array(ordered.prefix(limit))
    }

    // MARK: Patched App Store copies

    /// Bundle ids that belong to an App Store app. A listing filed under one of
    /// these is a patched copy of that app — a tweaked Instagram, Discord mods, a
    /// YouTube with the ads removed — not something its developer published.
    /// SideDeck signs whatever it installs, so listing one would mean handing out
    /// a modified App Store binary. They never reach the shop.
    static let appStoreBundleIDs: Set<String> = [
        "com.burbn.instagram",
        "com.hammerandchisel.discord",
        "com.atebits.tweetie2",
        "com.google.ios.youtube",
        "tv.twitch",
        "com.christianselig.apollo",
        "com.verback.ytlite",
        "it.ned.appdb-ios"
    ]

    static func isPatchedAppStoreCopy(_ app: StoreApp) -> Bool {
        appStoreBundleIDs.contains(app.bundleIdentifier.lowercased())
    }

    // MARK: Bits

    private func sourceID(for raw: String) -> UUID {
        if let existing = sourceIDs[raw] { return existing }
        let id = UUID()
        sourceIDs[raw] = id
        return id
    }

    private static func countText(_ count: Int) -> String {
        count == 1 ? "1 app" : "\(count) apps"
    }

    /// How complete a listing is; the richer of two listings of the same bundle
    /// id is the one shown.
    private static func richness(_ app: StoreApp) -> Int {
        var score = 0
        if let icon = app.iconURL, !icon.isEmpty, !AppIconPolicy.isPersonalPhoto(icon) { score += 8 }
        if app.ipaURL != nil { score += 4 }
        if let date = app.latestVersion?.date, !date.isEmpty { score += 2 }
        if let description = app.localizedDescription, !description.isEmpty { score += 1 }
        if let shots = app.screenshots, !shots.isEmpty { score += 1 }
        if app.developerName?.isEmpty == false { score += 1 }
        return score
    }

    // MARK: Networking

    /// One source document. The GitHub list is assembled from each project's own
    /// releases instead of being downloaded.
    private nonisolated static func document(from url: URL) async -> AltSource? {
        if url.absoluteString.lowercased().hasPrefix("sidedeck+github://") {
            return await GitHubIPAs.document()
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("SideDeck/1.0 (iOS)", forHTTPHeaderField: "User-Agent")

        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode) else {
            return nil
        }
        return try? JSONDecoder().decode(AltSource.self, from: data)
    }
}
