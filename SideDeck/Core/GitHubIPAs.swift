import Foundation

/// First-party `.ipa` builds that open-source iOS projects publish on their own
/// GitHub releases.
///
/// Nothing here is a re-upload: every download URL is the project's own release
/// asset, published by the people who wrote the app. That is why these builds
/// can be signed with your certificate at all. The list is short on purpose —
/// it only holds projects checked to still attach an `.ipa` to a release.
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

    /// Verified on 4 December 2026 against the GitHub releases API: each of
    /// these attaches an `.ipa` to a release. The bundle id is the App Store's
    /// where the project ships there too, so its store page can point at the
    /// build the project publishes itself.
    static let projects: [Project] = [
        Project(repo: "TelegramMessenger/Telegram-iOS", name: "Telegram",
                bundleID: "ph.telegra.Telegraph", developer: "Telegram FZ-LLC",
                category: "social"),
        Project(repo: "mattermost/mattermost-mobile", name: "Mattermost",
                bundleID: "com.mattermost.rn", developer: "Mattermost",
                category: "productivity"),
        Project(repo: "hiddify/hiddify-app", name: "Hiddify",
                bundleID: "apple.hiddify.com", developer: "Holistic Resilience",
                category: "utilities"),
        Project(repo: "moonlight-stream/moonlight-ios", name: "Moonlight",
                bundleID: "com.moonlight-stream.Moonlight", developer: "Moonlight Stream",
                category: "entertainment"),
        Project(repo: "rileytestut/Delta", name: "Delta",
                bundleID: "com.rileytestut.Delta", developer: "Riley Testut",
                category: "emulators"),
        Project(repo: "UTMApp/UTM", name: "UTM",
                bundleID: "com.utmapp.UTM", developer: "Turing Software",
                category: "utilities"),
        Project(repo: "hrydgard/ppsspp", name: "PPSSPP",
                bundleID: "org.ppsspp.ppsspp", developer: "Henrik Rydgård",
                category: "emulators"),
        Project(repo: "ish-app/ish", name: "iSH",
                bundleID: "app.ish.iSH", developer: "Theodore Dubois",
                category: "developer"),
        Project(repo: "yattee/yattee", name: "Yattee",
                bundleID: "stream.yattee.app", developer: "Yattee",
                category: "entertainment"),
        Project(repo: "Aidoku/Aidoku", name: "Aidoku",
                bundleID: "app.aidoku.Aidoku", developer: "Aidoku",
                category: "books"),
        Project(repo: "LiveContainer/LiveContainer", name: "LiveContainer",
                bundleID: "com.kdt.livecontainer", developer: "LiveContainer",
                category: "developer"),
        Project(repo: "SideStore/SideStore", name: "SideStore",
                bundleID: "com.SideStore.SideStore", developer: "SideStore",
                category: "developer")
    ]

    /// Builds the source document from every project that answers. A project
    /// that has no `.ipa` in its releases is skipped rather than shown as a
    /// listing with nothing to install.
    static func document() async -> AltSource? {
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
        guard let url = URL(string: "https://api.github.com/repos/\(project.repo)/releases?per_page=5"),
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
