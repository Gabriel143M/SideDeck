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
    var id: UUID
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

    /// Seeded on first launch so Browse is already full with no setup. All four
    /// answered with a valid AltSource document on 1 December 2026, and every app
    /// in them is built and published by its own developer.
    static let defaultSourceURLs: [String] = [
        "https://raw.githubusercontent.com/bebound/AltGallery/refs/heads/master/all-apps.json",
        "https://kb01111.github.io/Sideload-Sources/source.json",
        defaultSourceURL,
        "https://apps.altstore.io"
    ]

    @Published private(set) var sources: [SourceRecord] = []
    @Published private(set) var entries: [LauncherEntry] = []
    @Published var installTarget: InstallTarget = .sideDeck
    /// Hand new releases straight to kSign instead of waiting for a tap.
    @Published var autoUpdateWithKSign = true
    /// The release already opened in kSign, so a launch doesn't reopen it.
    @Published var autoUpdateOfferedVersion: String?
    /// The first-launch engine recommendation has been shown.
    @Published private(set) var hasSeenEngineRecommendation = false
    /// An earlier install was moved onto SideDeck's own signer once a
    /// certificate was imported, so a later choice of kSign sticks.
    @Published private(set) var hasAdoptedNativeInstall = false
    @Published private(set) var isRefreshing = false
    @Published var lastError: String?

    private let stateURL: URL
    private var didBootstrap = false
    private var didSeedEntries = false

    private struct PersistedState: Codable {
        var sources: [SourceRecord]
        var entries: [LauncherEntry]
        var installTarget: InstallTarget
        var seeded: Bool?
        var defaultedToKSign: Bool?
        var autoUpdateWithKSign: Bool?
        var autoUpdateOfferedVersion: String?
        var recommendedKSign: Bool?
        var adoptedNative: Bool?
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

        if !didSeedEntries {
            entries = LauncherEntry.defaults
            didSeedEntries = true
        }
        if sources.isEmpty {
            sources = Self.defaultSourceURLs.map {
                SourceRecord(id: UUID(), url: $0, cached: nil, updatedAt: nil, lastError: nil)
            }
        }
        save()

        let needsRefresh = sources.contains { record in
            guard record.cached != nil, let updated = record.updatedAt else { return true }
            return Date().timeIntervalSince(updated) > 60 * 60 * 12
        }
        if needsRefresh {
            await refreshAll()
        }
    }

    // MARK: Sources

    @MainActor
    func refreshAll() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        for record in sources {
            await fetch(recordID: record.id)
        }
    }

    @MainActor
    func fetch(recordID: UUID) async {
        guard let current = sources.first(where: { $0.id == recordID }),
              let url = URL(string: current.url) else { return }

        let result = await download(from: url)

        // The list may have changed while the request was in flight.
        guard let index = sources.firstIndex(where: { $0.id == recordID }) else { return }

        switch result {
        case .success(let source):
            sources[index].cached = source
            sources[index].updatedAt = Date()
            sources[index].lastError = nil
        case .failure(let error):
            sources[index].lastError = error.localizedDescription
            lastError = "Couldn't load \(sources[index].url) — \(error.localizedDescription)"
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

    // MARK: Launcher entries

    func addEntry(_ entry: LauncherEntry) {
        var copy = entry
        copy.isBuiltIn = false
        entries.insert(copy, at: 0)
        save()
    }

    func updateEntry(_ entry: LauncherEntry) {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries[index] = entry
        save()
    }

    func deleteEntry(_ id: UUID) {
        entries.removeAll { $0.id == id }
        save()
    }

    func restoreDefaultEntries() {
        let existing = Set(entries.map { $0.schemeURL.lowercased() })
        let missing = LauncherEntry.defaults.filter { !existing.contains($0.schemeURL.lowercased()) }
        entries.append(contentsOf: missing)
        save()
    }

    func setInstallTarget(_ target: InstallTarget) {
        installTarget = target
        // Picking an engine by hand settles it: the one-time move to SideDeck's
        // own signer never overrides that later.
        hasAdoptedNativeInstall = true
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

    /// Moves a copy that was set up for kSign onto SideDeck's own installer. It
    /// runs once, only when a certificate has been imported, so installing and
    /// updating never needs kSign again.
    func adoptNativeInstall() {
        hasAdoptedNativeInstall = true
        installTarget = .sideDeck
        save()
    }

    /// The first-launch recommendation is shown once, then never again.
    func markEngineRecommendationSeen() {
        hasSeenEngineRecommendation = true
        save()
    }

    // MARK: Derived data

    /// Every app from every source, de-duplicated by bundle identifier.
    var allApps: [AppHit] {
        var seen = Set<String>()
        var hits: [AppHit] = []

        for record in sources {
            guard let source = record.cached else { continue }
            for app in source.appList {
                let key = app.bundleIdentifier.lowercased()
                guard !seen.contains(key) else { continue }
                seen.insert(key)
                hits.append(AppHit(sourceID: record.id, sourceName: source.name, app: app))
            }
        }

        return hits.sorted { $0.app.name.localizedCaseInsensitiveCompare($1.app.name) == .orderedAscending }
    }

    var featuredApps: [AppHit] {
        var hits: [AppHit] = []
        for record in sources {
            guard let source = record.cached, let featured = source.featuredApps else { continue }
            for identifier in featured {
                guard let app = source.appList.first(where: { $0.bundleIdentifier == identifier }) else { continue }
                hits.append(AppHit(sourceID: record.id, sourceName: source.name, app: app))
            }
        }
        return hits
    }

    func sections(matching query: String) -> [SourceSection] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)

        return sources.compactMap { record -> SourceSection? in
            guard let source = record.cached else { return nil }
            let apps = source.appList
                .filter { $0.matches(trimmed) }
                .map { AppHit(sourceID: record.id, sourceName: source.name, app: $0) }
                .sorted { $0.app.name.localizedCaseInsensitiveCompare($1.app.name) == .orderedAscending }

            guard !apps.isEmpty else { return nil }
            return SourceSection(id: record.id, title: source.name, subtitle: source.subtitle, apps: apps)
        }
    }

    var cachedAppCount: Int { allApps.count }

    var lastRefresh: Date? {
        sources.compactMap { $0.updatedAt }.max()
    }

    // MARK: Networking

    private func download(from url: URL) async -> Result<AltSource, Error> {
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 30
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.setValue("SideDeck/1.0 (iOS)", forHTTPHeaderField: "User-Agent")

            let (data, response) = try await URLSession.shared.data(for: request)

            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                return .failure(StoreError.badStatus(http.statusCode))
            }
            guard let source = try? JSONDecoder().decode(AltSource.self, from: data) else {
                return .failure(StoreError.notASource)
            }
            return .success(source)
        } catch {
            return .failure(error)
        }
    }

    // MARK: Persistence

    private func load() {
        guard let data = try? Data(contentsOf: stateURL),
              let state = try? JSONDecoder().decode(PersistedState.self, from: data) else { return }
        sources = state.sources
        entries = state.entries
        // kSign became the default in 1.4.1: signing with your own certificate
        // has no three-app cap, so one migration moves earlier installs over.
        if state.defaultedToKSign == true {
            installTarget = state.installTarget
        } else {
            installTarget = .kSign
        }
        didSeedEntries = state.seeded ?? !state.entries.isEmpty
        autoUpdateWithKSign = state.autoUpdateWithKSign ?? true
        autoUpdateOfferedVersion = state.autoUpdateOfferedVersion
        hasSeenEngineRecommendation = state.recommendedKSign ?? false
        hasAdoptedNativeInstall = state.adoptedNative ?? false
    }

    private func save() {
        let state = PersistedState(sources: sources,
                                   entries: entries,
                                   installTarget: installTarget,
                                   seeded: didSeedEntries,
                                   defaultedToKSign: true,
                                   autoUpdateWithKSign: autoUpdateWithKSign,
                                   autoUpdateOfferedVersion: autoUpdateOfferedVersion,
                                   recommendedKSign: hasSeenEngineRecommendation,
                                   adoptedNative: hasAdoptedNativeInstall)
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: stateURL, options: .atomic)
    }
}
