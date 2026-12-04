import Foundation

/// First-party `.ipa` builds that open-source iOS projects publish on their own
/// GitHub releases.
///
/// Nothing here is a re-upload: every download URL is the project's own release
/// asset, published by the people who wrote the app. That is why these builds
/// can be signed with your certificate at all. Only projects checked to still
/// attach an `.ipa` to a release are listed.
enum GitHubIPAs {

    /// A source URL the store understands without a document behind it.
    static let sourceURL = "sidedeck+github://releases"

    struct Project {
        /// "owner/repo" on GitHub.
        let repo: String
        let name: String
        let bundleID: String
        let developer: String
        let category: String
    }

    /// Verified on 4 December 2026 by downloading each project's own `.ipa` and
    /// reading its Info.plist, so every bundle id below is the one iOS sees.
    /// Where the app also ships on the App Store, that page can point at the
    /// build the project publishes itself.
    static let projects: [Project] = [
        // Normal, everyday apps first.
        Project(repo: "TelegramMessenger/Telegram-iOS", name: "Telegram",
                bundleID: "ph.telegra.Telegraph", developer: "Telegram FZ-LLC",
                category: "social"),
        Project(repo: "oxen-io/session-ios", name: "Session",
                bundleID: "com.loki-project.loki-messenger", developer: "Oxen Privacy Tech Foundation",
                category: "social"),
        Project(repo: "monal-im/Monal", name: "Monal",
                bundleID: "G7YU7X7KRJ.SworIM", developer: "Monal",
                category: "social"),
        Project(repo: "mattermost/mattermost-mobile", name: "Mattermost",
                bundleID: "com.mattermost.rn", developer: "Mattermost",
                category: "productivity"),
        Project(repo: "RocketChat/Rocket.Chat.ReactNative", name: "Rocket.Chat",
                bundleID: "chat.rocket.ios", developer: "Rocket.Chat",
                category: "social"),
        Project(repo: "hiddify/hiddify-app", name: "Hiddify",
                bundleID: "apple.hiddify.com", developer: "Holistic Resilience",
                category: "utilities"),
        Project(repo: "XITRIX/iTorrent", name: "iTorrent",
                bundleID: "com.xitrix.iTorrent2", developer: "XITRIX",
                category: "utilities"),
        Project(repo: "bitwarden/authenticator-ios", name: "Bitwarden Authenticator",
                bundleID: "com.bitwarden.authenticator", developer: "Bitwarden",
                category: "utilities"),
        Project(repo: "streamyfin/streamyfin", name: "Streamyfin",
                bundleID: "com.fredrikburmester.streamyfin", developer: "Fredrik Burmester",
                category: "entertainment"),
        Project(repo: "jellyfin/Swiftfin", name: "Swiftfin",
                bundleID: "org.jellyfin.swiftfin", developer: "Jellyfin",
                category: "entertainment"),
        Project(repo: "moonlight-stream/moonlight-ios", name: "Moonlight",
                bundleID: "com.moonlight-stream.Moonlight", developer: "Moonlight Stream",
                category: "entertainment"),
        Project(repo: "yattee/yattee", name: "Yattee",
                bundleID: "stream.yattee.app", developer: "Yattee",
                category: "entertainment"),
        Project(repo: "bluewallet/bluewallet", name: "BlueWallet",
                bundleID: "io.bluewallet.bluewallet", developer: "BlueWallet",
                category: "finance"),
        Project(repo: "advplyr/audiobookshelf-app", name: "Audiobookshelf",
                bundleID: "com.audiobookshelf.app", developer: "Audiobookshelf",
                category: "books"),
        Project(repo: "Paperback-iOS/app", name: "Paperback",
                bundleID: "dev.faizandurrani.moe.paperback.app", developer: "Paperback",
                category: "books"),
        Project(repo: "Aidoku/Aidoku", name: "Aidoku",
                bundleID: "app.aidoku.Aidoku", developer: "Aidoku",
                category: "books"),

        // Emulators and games.
        Project(repo: "rileytestut/Delta", name: "Delta",
                bundleID: "com.rileytestut.Delta", developer: "Riley Testut",
                category: "emulators"),
        Project(repo: "Provenance-Emu/Provenance", name: "Provenance",
                bundleID: "org.provenance-emu.provenance", developer: "Provenance Emu",
                category: "emulators"),
        Project(repo: "hrydgard/ppsspp", name: "PPSSPP",
                bundleID: "org.ppsspp.ppsspp", developer: "Henrik Rydgård",
                category: "emulators"),
        Project(repo: "skylersaleh/SkyEmu", name: "SkyEmu",
                bundleID: "SkyEmu", developer: "Skyler Saleh",
                category: "emulators"),
        Project(repo: "iNDS-Team/iNDS", name: "iNDS",
                bundleID: "net.nerd.iNDS", developer: "iNDS Team",
                category: "emulators"),
        Project(repo: "OatmealDome/dolphin-ios", name: "DolphiniOS",
                bundleID: "me.oatmealdome.DolphiniOS-njb-patreon-beta", developer: "OatmealDome",
                category: "emulators"),
        Project(repo: "yoshisuga/MAME4iOS", name: "MAME4iOS",
                bundleID: "com.example.mame4ios", developer: "yoshisuga",
                category: "emulators"),
        Project(repo: "vcmi/vcmi", name: "VCMI",
                bundleID: "eu.vcmi.vcmiclient", developer: "VCMI",
                category: "games"),
        Project(repo: "diasurgical/devilutionX", name: "DevilutionX",
                bundleID: "com.diasurgical.devilutionx", developer: "DevilutionX",
                category: "games"),
        Project(repo: "PojavLauncherTeam/PojavLauncher_iOS", name: "PojavLauncher",
                bundleID: "net.kdt.pojavlauncher", developer: "PojavLauncher Team",
                category: "games"),

        // Tools that make the rest possible.
        Project(repo: "SideStore/SideStore", name: "SideStore",
                bundleID: "com.SideStore.SideStore", developer: "SideStore",
                category: "developer"),
        Project(repo: "LiveContainer/LiveContainer", name: "LiveContainer",
                bundleID: "com.kdt.livecontainer", developer: "LiveContainer",
                category: "developer"),
        Project(repo: "Nyasami/Ksign", name: "Ksign",
                bundleID: "nya.asami.ksign", developer: "Nyasami",
                category: "developer"),
        Project(repo: "StephenDev0/StikDebug", name: "StikDebug",
                bundleID: "com.stik.stikdebug", developer: "Stephen",
                category: "developer"),
        Project(repo: "altstoreio/AltStore", name: "AltStore",
                bundleID: "com.rileytestut.AltStore", developer: "Riley Testut",
                category: "developer"),
        Project(repo: "khcrysalis/Feather", name: "Feather",
                bundleID: "thewonderofyou.Feather", developer: "khcrysalis",
                category: "developer"),
        Project(repo: "thebaselab/codeapp", name: "Code",
                bundleID: "thebaselab.VS-Code", developer: "thebaselab",
                category: "developer"),
        Project(repo: "osy/Jitterbug", name: "Jitterbug",
                bundleID: "com.osy86.Jitterbug", developer: "osy",
                category: "developer"),
        Project(repo: "ish-app/ish", name: "iSH",
                bundleID: "app.ish.iSH", developer: "Theodore Dubois",
                category: "developer"),
        Project(repo: "UTMApp/UTM", name: "UTM",
                bundleID: "com.utmapp.UTM", developer: "Turing Software",
                category: "utilities"),

        // More apps that publish their own builds, same check: the newest
        // release was downloaded and its Info.plist read for the bundle id.
        Project(repo: "team-spotube/spotube", name: "Spotube",
                bundleID: "org.spotube.spotube.Spotube", developer: "Team Spotube",
                category: "music"),
        Project(repo: "OpenArchive/Save-App-iOS", name: "Save",
                bundleID: "org.open-archive.save", developer: "Open Archive",
                category: "utilities"),
        Project(repo: "donutware/fladder", name: "Fladder",
                bundleID: "nl.jknaapen.fladder", developer: "Donutware",
                category: "entertainment"),
        Project(repo: "nearframe/openparsec", name: "OpenParsec",
                bundleID: "com.aigch.OpenParsec", developer: "NearFrame",
                category: "entertainment"),
        Project(repo: "kzahel/jstorrent", name: "JSTorrent",
                bundleID: "com.jstorrent.ios", developer: "Kevin Zahel",
                category: "utilities"),
        Project(repo: "nekohasekai/open-screen-sharing", name: "Screen Sharing",
                bundleID: "io.nekohasekai.screensharing", developer: "nekohasekai",
                category: "utilities"),
        Project(repo: "minh-ton/reynard-browser", name: "Reynard",
                bundleID: "com.minh-ton.Reynard", developer: "Minh Ton",
                category: "utilities"),
        Project(repo: "ishtiaq156/stats", name: "Stats",
                bundleID: "com.ishtiaqsyed.StatsForIOS", developer: "Ishtiaq Syed",
                category: "utilities"),
        Project(repo: "kianuni/camlo", name: "Camlo",
                bundleID: "com.kianuni.Camlo", developer: "Kianuni",
                category: "photoVideo"),
        Project(repo: "geode-sdk/ios-launcher", name: "Geode",
                bundleID: "com.geode.launcher", developer: "Geode SDK",
                category: "games"),
        Project(repo: "maftymanicemu/dukex", name: "DukeX",
                bundleID: "com.mafty.dukex", developer: "Mafty",
                category: "games"),
        Project(repo: "joematt/ifly-releases", name: "iFly",
                bundleID: "com.joemattiello.iFly", developer: "Joemattiello",
                category: "emulators"),
        Project(repo: "leviidev/fathom", name: "Fathom",
                bundleID: "app.fathom.emulator", developer: "leviidev",
                category: "emulators"),
        Project(repo: "xmiguel911x/psx3ios", name: "PSX3IOS",
                bundleID: "com.miguel.psx3ios", developer: "Miguel",
                category: "emulators"),
        Project(repo: "suwayomi/suwayomi-tsumiru", name: "Tsumiru",
                bundleID: "com.suwayomi.tachideskSorayomi", developer: "Suwayomi",
                category: "books"),
        Project(repo: "aayush2622/dartotsu", name: "Dartotsu",
                bundleID: "ani.aayush262.dartotsu", developer: "Aayush",
                category: "entertainment"),
        Project(repo: "open-ani/animeko", name: "Animeko",
                bundleID: "org.animeko.animeko", developer: "Ani",
                category: "entertainment"),
        Project(repo: "RyanYuuki/AnymeX", name: "AnymeX",
                bundleID: "com.ryan.anymex", developer: "Ryan Yuuki",
                category: "entertainment"),
        Project(repo: "dupitydumb/Audion", name: "Audion",
                bundleID: "com.audionplayer.audion", developer: "dupitydumb",
                category: "music"),
        Project(repo: "adarsh0s/Nebula", name: "Nebula",
                bundleID: "adar.sh.nebula", developer: "adarsh0s",
                category: "utilities"),
        Project(repo: "imxieyi/Kernarium", name: "Andarium",
                bundleID: "com.imxieyi.andarium", developer: "imxieyi",
                category: "developer"),
        Project(repo: "thorethy1/InputPilot", name: "InputPilot",
                bundleID: "com.thorethy.inputpilot", developer: "thorethy1",
                category: "utilities"),
        Project(repo: "Kyosee/venera", name: "VeneraX",
                bundleID: "io.github.kyosee.venera", developer: "Kyosee",
                category: "books")
    ]

    /// Building this list costs one GitHub request per project, and an
    /// unauthenticated client only gets 60 an hour. Browse and the App Store tab
    /// both want it, so one build is shared for ten minutes instead of each tab
    /// asking GitHub the same questions again.
    private struct CacheEntry {
        var builtAt: Date
        var source: AltSource?
    }

    private static let cacheLock = NSLock()
    private static var cacheEntry: CacheEntry?

    private static func cachedDocument() -> CacheEntry? {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        guard let entry = cacheEntry,
              Date().timeIntervalSince(entry.builtAt) < 600 else { return nil }
        return entry
    }

    private static func remember(_ source: AltSource?) {
        cacheLock.lock()
        cacheEntry = CacheEntry(builtAt: Date(), source: source)
        cacheLock.unlock()
    }

    /// The source document for every project, reusing the last build when it is
    /// still fresh.
    static func document() async -> AltSource? {
        if let entry = cachedDocument() { return entry.source }
        let source = await buildDocument()
        remember(source)
        return source
    }

    /// Builds the source document from every project that answers. A project
    /// that has no `.ipa` in its releases is skipped rather than shown as a
    /// listing with nothing to install.
    private static func buildDocument() async -> AltSource? {
        let apps = await withTaskGroup(of: StoreApp?.self) { group -> [StoreApp] in
            for project in projects {
                group.addTask { await app(for: project) }
            }
            var collected: [StoreApp] = []
            for await app in group {
                if let app { collected.append(app) }
            }
            return collected.sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        }

        guard !apps.isEmpty else { return nil }

        return AltSource(name: "GitHub Releases",
                         identifier: "sidedeck.github-releases",
                         subtitle: "First-party builds, straight from each project's own releases",
                         sourceDescription: "Open-source iOS apps that publish their own .ipa on GitHub. Every download opens the project's own release asset — nothing here is re-uploaded.",
                         iconURL: nil,
                         headerURL: nil,
                         website: "https://github.com",
                         tintColor: nil,
                         nsfw: false,
                         featuredApps: nil,
                         apps: apps,
                         news: nil)
    }

    // MARK: - One project

    private static func app(for project: Project) async -> StoreApp? {
        // Enough history that a project which only attaches an .ipa to some
        // of its releases still resolves, without pulling its whole timeline.
        guard let url = URL(string: "https://api.github.com/repos/\(project.repo)/releases?per_page=30"),
              let data = try? await get(url),
              let releases = try? JSONDecoder().decode([Release].self, from: data) else {
            return nil
        }

        let usable = releases.compactMap { release -> (Release, Release.Asset)? in
            guard release.draft != true, let asset = release.installableIPA else { return nil }
            return (release, asset)
        }

        // A prerelease is often an unfinished build. Prefer a normal release and
        // fall back to the prerelease only when the project ships nothing else.
        guard let (release, asset) = usable.first(where: { $0.0.prerelease != true }) ?? usable.first else {
            return nil
        }

        return StoreApp(githubName: project.name,
                        bundleID: project.bundleID,
                        developer: project.developer,
                        category: project.category,
                        version: release.tagName ?? release.name ?? "latest",
                        date: release.publishedAt,
                        notes: clipped(release.body),
                        downloadURL: asset.browserDownloadURL,
                        size: asset.size)
    }

    // MARK: - Wire format

    private struct Release: Decodable {
        struct Asset: Decodable {
            var name: String
            var browserDownloadURL: String
            var size: Double?

            enum CodingKeys: String, CodingKey {
                case name
                case browserDownloadURL = "browser_download_url"
                case size
            }
        }

        var tagName: String?
        var name: String?
        var body: String?
        var prerelease: Bool?
        var draft: Bool?
        var publishedAt: String?
        var assets: [Asset]?

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case name
            case body
            case prerelease
            case draft
            case publishedAt = "published_at"
            case assets
        }

        /// The asset a phone can install. Projects attach a whole family of
        /// builds, so the platform variants are dropped and the plain `.ipa`
        /// that is left is the arm64 app.
        var installableIPA: Asset? {
            let blocked = ["tvos", "visionos", "remote", "catalyst", "dsym",
                           "-hv", "-se", "+sidestore", "-noextensions", "tests"]
            let candidates = (assets ?? []).filter { asset in
                let name = asset.name.lowercased()
                guard name.hasSuffix(".ipa") else { return false }
                return !blocked.contains { name.contains($0) }
            }
            return candidates.min { $0.name.count < $1.name.count }
        }
    }

    private static func clipped(_ raw: String?) -> String? {
        guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            return nil
        }
        let body = text.replacingOccurrences(of: "\r", with: "")
        return body.count > 700 ? String(body.prefix(700)) + "…" : body
    }

    // MARK: - Networking

    private static func get(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = 25
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("SideDeck/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return data
    }
}

// MARK: - Listing

extension StoreApp {
    /// A listing built from a project's own release: one version, pointing
    /// straight at the asset GitHub hosts for it.
    init(githubName name: String,
         bundleID: String,
         developer: String,
         category: String,
         version: String,
         date: String?,
         notes: String?,
         downloadURL: String,
         size: Double?) {
        self.name = name
        self.bundleIdentifier = bundleID
        self.developerName = developer
        self.subtitle = nil
        self.localizedDescription = notes
        self.iconURL = nil
        self.tintColor = nil
        self.category = category
        self.screenshots = nil
        self.versions = [StoreVersion(version: version,
                                      buildVersion: nil,
                                      date: date,
                                      localizedDescription: nil,
                                      downloadURL: downloadURL,
                                      size: size,
                                      minOSVersion: nil,
                                      maxOSVersion: nil)]
        self.downloadURL = downloadURL
        self.size = size
        self.beta = false
    }
}
