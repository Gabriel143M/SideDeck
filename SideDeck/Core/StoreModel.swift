import Foundation
import Combine

// MARK: - Records

struct SourceRecord: Codable, Identifiable, Hashable {
    var id: UUID
    var url: String
    var cached: AltSource?
    var updatedAt: Date?
    var lastError: String?
}

/// An app listing together with the source it came from.
struct AppHit: Identifiable, Hashable {
    var sourceID: UUID
    var sourceName: String
    var app: StoreApp

    var id: String { sourceID.uuidString + "|" + app.bundleIdentifier }
}

struct SourceSection: Identifiable {
    var id: String
    var title: String
    var subtitle: String?
    var apps: [AppHit]
}

enum StoreError: LocalizedError {
    case badStatus(Int)
    case notASource

    var errorDescription: String? {
        switch self {
        case .badStatus(let code):
            return "The server replied with HTTP \(code)."
        case .notASource:
            return "That link isn't an AltStore/SideStore source file."
        }
    }
}

// MARK: - Store

/// Owns the added sources, the cached listings and the user's launcher tiles.
final class StoreModel: ObservableObject {

    /// SideStore's own curated source — verified live, ~40 emulators, games and utilities.
    static let defaultSourceURL = "https://community-apps.sidestore.io/sidecommunity.json"

    /// Seeded on first launch so Browse is already full with no setup. Every
    /// recommendation is seeded, not just the four biggest: they all answered
    /// with a valid document on 2 December 2026, and every app in them is built
    /// and published by its own developer.
    /// The GitHub list leads, because it asks each project directly instead of
    /// trusting a third-party document.
    static var defaultSourceURLs: [String] { [GitHubIPAs.sourceURL] + RecommendedSource.all.map(\.url) }

    /// Bumped whenever new sources should be added to an existing install.
    static let sourceSeedVersion = 4

    @Published private(set) var sources: [SourceRecord] = []
    /// Apple's artwork for apps whose source shipped none, keyed by bundle id.
    @Published var iconOverrides: [String: String] = [:]
    /// Bundle ids Apple had nothing for, so a refresh doesn't keep asking.
    private var iconMisses: Set<String> = []
    /// The engine for other apps. SideDeck's own signer is the default, so an
    /// install never leaves the app unless another engine is picked by hand.
    @Published var installTarget: InstallTarget = .sideDeck
    /// Hand new releases straight to kSign instead of waiting for a tap.
    @Published var autoUpdateWithKSign = true
    /// The release already opened in kSign, so a launch doesn't reopen it.
    @Published var autoUpdateOfferedVersion: String?
    /// The first-launch engine recommendation has been shown.
    @Published private(set) var hasSeenEngineRecommendation = false
    /// The signing walkthrough has been shown once, on first launch.
    @Published private(set) var hasSeenSetupGuide = false
    /// Which set of default sources this install has been seeded with.
    @Published private(set) var sourceSeedVersion = 0
    @Published private(set) var isRefreshing = false
    @Published var lastError: String?

    private let stateURL: URL
    private var didBootstrap = false

    private struct PersistedState: Codable {
        var sources: [SourceRecord]
        var installTarget: InstallTarget
        var iconOverrides: [String: String]?
        var iconMisses: [String]?
        var defaultedToKSign: Bool?
        var autoUpdateWithKSign: Bool?
        var autoUpdateOfferedVersion: String?
        var recommendedKSign: Bool?
        var sourceSeedVersion: Int?
        var seenSetupGuide: Bool?
    }

    // MARK: Lifecycle

    init() {
        let base = (try? FileManager.default.url(for: .applicationSupportDirectory,
                                                in: .userDomainMask,
                                                appropriateFor: nil,
                                                create: true))
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        stateURL = base.appendingPathComponent("sidedeck-state.json")
        load()
    }

    /// First launch: seed defaults, then pull listings if they're missing or stale.
    @MainActor
    func bootstrap() async {
        guard !didBootstrap else { return }
        didBootstrap = true

        if sources.isEmpty {
            sources = Self.defaultSourceURLs.map {
                SourceRecord(id: UUID(), url: $0, cached: nil, updatedAt: nil, lastError: nil)
            }
            sourceSeedVersion = Self.sourceSeedVersion
        } else if sourceSeedVersion < Self.sourceSeedVersion {
            // Existing installs get the new recommendations once, so an update
            // doesn't leave anyone with the four sources 1.7 shipped.
            let known = Set(sources.map { Self.normalised($0.url) })
            for url in Self.defaultSourceURLs where !known.contains(Self.normalised(url)) {
                sources.append(SourceRecord(id: UUID(), url: url, cached: nil, updatedAt: nil, lastError: nil))
            }
            sourceSeedVersion = Self.sourceSeedVersion
        }
        save()

        let needsRefresh = sources.contains { record in
            guard record.cached != nil, let updated = record.updatedAt else { return true }
            return Date().timeIntervalSince(updated) > 60 * 60 * 12
        }
        if needsRefresh {
            await refreshAll()
        } else {
            // Listings cached before icons were filled in still get theirs.
            await backfillIcons()
        }
    }

    // MARK: Sources

    @MainActor
    func refreshAll() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        // Twenty-odd sources in sequence would take half a minute; every request
        // is independent, so they all go out at once and land back here.
        let pending = sources.compactMap { record -> (UUID, URL)? in
            guard let url = URL(string: record.url) else { return nil }
            return (record.id, url)
        }

        let results = await withTaskGroup(of: (UUID, AltSource?, String?).self) { group in
            for (id, url) in pending {
                group.addTask {
                    let loaded = await StoreModel.load(from: url)
                    return (id, loaded.source, loaded.failure)
                }
            }
            var collected: [(UUID, AltSource?, String?)] = []
            for await result in group { collected.append(result) }
            return collected
        }

        // A refresh never raises the alert: with a couple of dozen sources one
        // sleeping server would nag on every pull. The failing source keeps its
        // own message in the Sources list, where it belongs.
        for (id, source, failure) in results {
            guard let index = sources.firstIndex(where: { $0.id == id }) else { continue }
            if let source {
                sources[index].cached = source
                sources[index].updatedAt = Date()
                sources[index].lastError = nil
            } else {
                sources[index].lastError = failure ?? StoreError.notASource.localizedDescription
            }
        }
        save()
        await backfillIcons()
    }

    @MainActor
    func fetch(recordID: UUID) async {
        guard let current = sources.first(where: { $0.id == recordID }),
              let url = URL(string: current.url) else { return }

        let loaded = await Self.load(from: url)

        // The list may have changed while the request was in flight.
        guard let index = sources.firstIndex(where: { $0.id == recordID }) else { return }

        if let source = loaded.source {
            sources[index].cached = source
            sources[index].updatedAt = Date()
            sources[index].lastError = nil
        } else {
            let reason = loaded.failure ?? StoreError.notASource.localizedDescription
            sources[index].lastError = reason
            lastError = "Couldn't load \(Self.displayURL(sources[index].url)) — \(reason)"
        }
        save()
    }

    @MainActor
    @discardableResult
    func addSource(_ raw: String) async -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = webURL(trimmed) else {
            lastError = "Paste a full link to a source JSON file, for example https://example.com/source.json"
            return false
        }
        guard !sources.contains(where: { $0.url.caseInsensitiveCompare(url.absoluteString) == .orderedSame }) else {
            lastError = "That source is already in your list."
            return false
        }

        let record = SourceRecord(id: UUID(), url: url.absoluteString, cached: nil, updatedAt: nil, lastError: nil)
        sources.append(record)
        await fetch(recordID: record.id)
        return sources.first(where: { $0.id == record.id })?.cached != nil
    }

    func removeSource(_ id: UUID) {
        sources.removeAll { $0.id == id }
        save()
    }

    func clearCaches() {
        for index in sources.indices {
            sources[index].cached = nil
            sources[index].updatedAt = nil
            sources[index].lastError = nil
        }
        save()
    }

    func setInstallTarget(_ target: InstallTarget) {
        installTarget = target
        save()
    }

    func setAutoUpdate(_ enabled: Bool) {
        autoUpdateWithKSign = enabled
        save()
    }

    /// Remembers that this release was already opened in kSign.
    func markAutoUpdateOffered(_ version: String) {
        autoUpdateOfferedVersion = version
        save()
    }

    /// The first-launch recommendation is shown once, then never again.
    func markEngineRecommendationSeen() {
        hasSeenEngineRecommendation = true
        save()
    }

    /// The setup walkthrough is shown automatically once.
    func markSetupGuideSeen() {
        hasSeenSetupGuide = true
        save()
    }

    // MARK: Derived data

    /// Every app from every source, de-duplicated.
    ///
    /// Two sources listing the same app are one row. Bundle identifier is the
    /// key, but a fork or a hand-written source can invent a different one, so
    /// name plus developer is checked as well. When both copies are real, the
    /// complete listing wins — the one with an icon and a download link — so a
    /// stripped re-listing can't hide a good one.
    var allApps: [AppHit] {
        var byBundle: [String: AppHit] = [:]
        var aliasToBundle: [String: String] = [:]

        for record in sources {
            guard let source = record.cached else { continue }
            for app in source.appList where !app.isHiddenFromBrowse {
                let key = app.bundleIdentifier.lowercased()
                let hit = AppHit(sourceID: record.id, sourceName: source.name, app: app)

                if let existing = byBundle[key] {
                    if Self.richer(hit.app, than: existing.app) { byBundle[key] = hit }
                    continue
                }

                let alias = Self.alias(app)
                if let twinKey = aliasToBundle[alias], let twin = byBundle[twinKey] {
                    if Self.richer(hit.app, than: twin.app) { byBundle[twinKey] = hit }
                    continue
                }

                byBundle[key] = hit
                aliasToBundle[alias] = key
            }
        }

        return byBundle.values.sorted {
            $0.app.name.localizedCaseInsensitiveCompare($1.app.name) == .orderedAscending
        }
    }

    /// Featured cards, with the same app never drawn twice.
    var featuredApps: [AppHit] {
        let winners = Dictionary(uniqueKeysWithValues: allApps.map {
            ($0.app.bundleIdentifier.lowercased(), $0)
        })

        var seen = Set<String>()
        var hits: [AppHit] = []
        for record in sources {
            guard let source = record.cached, let featured = source.featuredApps else { continue }
            for identifier in featured where !seen.contains(identifier.lowercased()) {
                guard let hit = winners[identifier.lowercased()] else { continue }
                seen.insert(identifier.lowercased())
                hits.append(hit)
            }
        }
        return hits
    }

    // MARK: Icons

    /// The icon to draw for a listing: its own when the source shipped a real
    /// one, otherwise Apple's artwork for the same bundle id.
    func iconURL(for hit: AppHit) -> String? {
        if let own = hit.app.iconURL, !own.isEmpty, !AppIconPolicy.isPersonalPhoto(own) {
            return own
        }
        return iconOverrides[hit.app.bundleIdentifier.lowercased()]
    }

    /// The IPA listing for an app, when a source publishes the same bundle id.
    func ipaHit(matching key: String) -> AppHit? {
        allApps.first { $0.app.bundleIdentifier.lowercased() == key }
    }

    /// Plenty of sources ship a listing with no `iconURL` at all, which used to
    /// leave a blank tile. Apple has artwork for anything that is also on the
    /// App Store, so each missing bundle id is asked about once and remembered
    /// on disk — a refresh never asks for the same icon twice.
    @MainActor
    func backfillIcons(limit: Int = 24) async {
        let missing = allApps.filter { hit in
            let key = hit.app.bundleIdentifier.lowercased()
            return iconURL(for: hit) == nil && !iconMisses.contains(key)
        }
        guard !missing.isEmpty else { return }

        var pending = missing.prefix(limit).map { $0.app.bundleIdentifier.lowercased() }
        let found = await withTaskGroup(of: (String, String?).self) { group -> [(String, String?)] in
            var collected: [(String, String?)] = []
            // Four at a time: Apple answers fast, but not to a burst of hundreds.
            for _ in 0..<min(4, pending.count) {
                let key = pending.removeFirst()
                group.addTask { (key, await AppStoreCatalog.artwork(forBundleID: key)) }
            }
            for await result in group {
                collected.append(result)
                if !pending.isEmpty {
                    let key = pending.removeFirst()
                    group.addTask { (key, await AppStoreCatalog.artwork(forBundleID: key)) }
                }
            }
            return collected
        }

        for (key, artwork) in found {
            if let artwork {
                iconOverrides[key] = artwork
                iconMisses.remove(key)
            } else {
                iconMisses.insert(key)
            }
        }
        if iconMisses.count > 500 { iconMisses.removeAll() }
        save()
    }

    // MARK: De-duplication rules

    /// How complete a listing is. Higher wins; equal scores keep the first seen.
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

    private static func richer(_ candidate: StoreApp, than current: StoreApp) -> Bool {
        richness(candidate) > richness(current)
    }

    /// The name a person would call this app, plus who makes it. With no
    /// developer to compare, the bundle id stands in, so unrelated apps that
    /// merely share a name are never merged.
    private static func alias(_ app: StoreApp) -> String {
        let name = app.name.lowercased().filter { $0.isLetter || $0.isNumber }
        let maker = (app.developerName ?? "").lowercased().filter { $0.isLetter || $0.isNumber }
        guard !maker.isEmpty else { return "bundle:" + app.bundleIdentifier.lowercased() }
        return name + "|" + maker
    }

    /// Every app grouped by what it is, not by which repository it came from.
    /// Categories keep a fixed order, and the apps inside each one are sorted
    /// by name, so a listing never jumps around between refreshes.
    func sections(matching query: String) -> [SourceSection] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = allApps.filter { $0.app.matches(trimmed) }
        let grouped = Dictionary(grouping: filtered) { $0.app.resolvedCategory }

        return AppCategory.allCases.compactMap { category in
            guard let apps = grouped[category], !apps.isEmpty else { return nil }
            return SourceSection(id: category.rawValue,
                                 title: category.title,
                                 subtitle: apps.count == 1 ? "1 app" : "\(apps.count) apps",
                                 apps: apps.sorted {
                                     $0.app.name.localizedCaseInsensitiveCompare($1.app.name) == .orderedAscending
                                 })
        }
    }

    /// What a source's address should say on screen. The GitHub list has no
    /// document behind it, so its internal URL would mean nothing to a reader.
    static func displayURL(_ raw: String) -> String {
        raw.lowercased().hasPrefix("sidedeck+github://")
            ? "github.com · straight from each project's releases"
            : raw
    }

    /// "https://example.com/source.json" — comparable regardless of a trailing
    /// slash or the scheme being written out.
    static func normalised(_ raw: String) -> String {
        var text = raw.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.contains("://") { text = "https://" + text }
        while text.hasSuffix("/") { text.removeLast() }
        return text
    }

    var cachedAppCount: Int { allApps.count }

    var lastRefresh: Date? {
        sources.compactMap { $0.updatedAt }.max()
    }

    // MARK: Networking

    /// Downloads and decodes one source document. Static so refresh requests
    /// can run in parallel without touching the store from another task.
    nonisolated private static func load(from url: URL) async -> (source: AltSource?, failure: String?) {
        // The GitHub list is assembled rather than downloaded: it is built from
        // each project's own releases, one request per project.
        if url.absoluteString.lowercased().hasPrefix("sidedeck+github://") {
            guard let source = await GitHubIPAs.document() else {
                return (nil, "GitHub didn't answer with any releases. Pull to refresh.")
            }
            return (source, nil)
        }

        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 30
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.setValue("SideDeck/1.0 (iOS)", forHTTPHeaderField: "User-Agent")

            let (data, response) = try await URLSession.shared.data(for: request)

            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                return (nil, StoreError.badStatus(http.statusCode).localizedDescription)
            }
            guard let source = try? JSONDecoder().decode(AltSource.self, from: data) else {
                return (nil, StoreError.notASource.localizedDescription)
            }
            return (source, nil)
        } catch {
            return (nil, error.localizedDescription)
        }
    }

    // MARK: Persistence

    private func load() {
        guard let data = try? Data(contentsOf: stateURL),
              let state = try? JSONDecoder().decode(PersistedState.self, from: data) else { return }
        sources = state.sources
        iconOverrides = state.iconOverrides ?? [:]
        iconMisses = Set(state.iconMisses ?? [])
        // Every engine is a deliberate choice again, kSign included. The old
        // flag marked saves where kSign was the default rather than a choice,
        // so only those move onto SideDeck's own installer; anything saved from
        // now on leaves the flag false and keeps whatever was picked.
        if state.defaultedToKSign == true, state.installTarget == .kSign {
            installTarget = .sideDeck
        } else {
            installTarget = state.installTarget
        }
        autoUpdateWithKSign = state.autoUpdateWithKSign ?? true
        autoUpdateOfferedVersion = state.autoUpdateOfferedVersion
        hasSeenEngineRecommendation = state.recommendedKSign ?? false
        sourceSeedVersion = state.sourceSeedVersion ?? 0
        hasSeenSetupGuide = state.seenSetupGuide ?? false
    }

    private func save() {
        let state = PersistedState(sources: sources,
                                   installTarget: installTarget,
                                   iconOverrides: iconOverrides.isEmpty ? nil : iconOverrides,
                                   iconMisses: iconMisses.isEmpty ? nil : Array(iconMisses),
                                   defaultedToKSign: false,
                                   autoUpdateWithKSign: autoUpdateWithKSign,
                                   autoUpdateOfferedVersion: autoUpdateOfferedVersion,
                                   recommendedKSign: hasSeenEngineRecommendation,
                                   sourceSeedVersion: sourceSeedVersion,
                                   seenSetupGuide: hasSeenSetupGuide)
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: stateURL, options: .atomic)
    }
}
