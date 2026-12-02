import Foundation

/// The heading an app is filed under in Browse.
///
/// Sources are inconsistent: some carry a `category`, others carry nothing at
/// all, and the ones that do use different vocabularies. This maps all of that
/// onto one fixed set so Browse reads the same whichever repository an app came
/// from — and never groups apps by repository.
enum AppCategory: String, CaseIterable, Identifiable, Hashable {
    case emulators
    case games
    case utilities
    case developer
    case social
    case entertainment
    case photoVideo
    case music
    case productivity
    case education
    case lifestyle
    case books
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .emulators: return "Emulators"
        case .games: return "Games"
        case .utilities: return "Utilities"
        case .developer: return "Developer Tools"
        case .social: return "Social"
        case .entertainment: return "Entertainment"
        case .photoVideo: return "Photo & Video"
        case .music: return "Music"
        case .productivity: return "Productivity"
        case .education: return "Education"
        case .lifestyle: return "Lifestyle"
        case .books: return "Books & Reading"
        case .other: return "More Apps"
        }
    }

    var symbol: String {
        switch self {
        case .emulators: return "gamecontroller.fill"
        case .games: return "dice.fill"
        case .utilities: return "wrench.and.screwdriver.fill"
        case .developer: return "hammer.fill"
        case .social: return "bubble.left.and.bubble.right.fill"
        case .entertainment: return "play.tv.fill"
        case .photoVideo: return "camera.fill"
        case .music: return "music.note"
        case .productivity: return "checklist"
        case .education: return "graduationcap.fill"
        case .lifestyle: return "heart.fill"
        case .books: return "book.fill"
        case .other: return "square.grid.2x2.fill"
        }
    }
}

extension StoreApp {
    /// The heading this app belongs under, whatever the source said.
    var resolvedCategory: AppCategory { AppCategory(app: self) }
}

extension AppCategory {

    /// Slug used by AltStore, SideStore and the GitHub catalogs.
    init?(slug raw: String) {
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "emulators", "emulator": self = .emulators
        case "games", "game", "action-games", "adventure-games", "arcade-games",
             "board-games", "card-games", "casual-games", "puzzle-games",
             "racing-games", "role-playing-games", "simulation-games", "sports-games",
             "strategy-games", "trivia-games", "word-games":
            self = .games
        case "utilities", "utility", "tools":
            self = .utilities
        case "developer", "developer-tools", "development":
            self = .developer
        case "social", "social-networking":
            self = .social
        case "entertainment", "news", "video", "tv":
            self = .entertainment
        case "photo-video", "photo & video", "photo", "graphics-design", "graphics-and-design":
            self = .photoVideo
        case "music", "audio", "music-and-audio":
            self = .music
        case "productivity", "business", "finance":
            self = .productivity
        case "education", "reference", "medical":
            self = .education
        case "lifestyle", "health-fitness", "healthcare-fitness", "health", "fitness",
             "food-drink", "travel", "navigation", "weather", "shopping", "sports":
            self = .lifestyle
        case "books", "magazines-newspapers", "comics":
            self = .books
        default: return nil
        }
    }

    /// Names that identify an app better than its source's category does.
    private static let nameRules: [(String, AppCategory)] = [
        ("delta", .emulators), ("provenance", .emulators), ("flycast", .emulators),
        ("dolphin", .emulators), ("ppsspp", .emulators), ("retroarch", .emulators),
        ("manic", .emulators), ("folium", .emulators), ("melon", .emulators),
        ("mgba", .emulators), ("inds", .emulators), ("gba4ios", .emulators),
        ("gamma", .emulators), ("provenance emulator", .emulators),
        ("pojav", .games), ("geode", .games), ("pokemmo", .games),
        ("feather", .developer), ("ksign", .developer), ("esign", .developer),
        ("stikdebug", .developer), ("ish", .developer), ("terminal", .developer),
        ("sidestore", .developer), ("altserver", .developer), ("uterm", .developer),
        ("iphanpy", .social), ("pixelfed", .social), ("loops", .social),
        ("mastodon", .social), ("artemis", .social), ("bluesky", .social),
        ("esound", .music), ("cse", .utilities), ("deflector", .utilities),
        ("ipeertube", .photoVideo), ("peertube", .photoVideo),
        ("utm", .utilities), ("taurine", .utilities), ("clip", .utilities),
        ("sidestore team", .utilities)
    ]

    private static let textRules: [(String, AppCategory)] = [
        ("emulator", .emulators), ("console", .emulators), ("retro game", .emulators),
        ("game", .games), ("puzzle", .games), ("chess", .games), ("solitaire", .games),
        ("utility", .utilities), ("virtual machine", .utilities), ("cleaner", .utilities), ("scanner", .utilities),
        ("widget", .utilities), ("battery", .utilities), ("vpn", .utilities),
        ("sign", .developer), ("compiler", .developer), ("shell", .developer),
        ("ssh", .developer), ("git ", .developer), ("debug", .developer),
        ("chat", .social), ("social", .social), ("federated", .social),
        ("fediverse", .social), ("client for", .social),
        ("video", .entertainment), ("streaming", .entertainment), ("movie", .entertainment),
        ("camera", .photoVideo), ("photo", .photoVideo), ("image", .photoVideo),
        ("music", .music), ("audio", .music), ("radio", .music), ("playlist", .music),
        ("note", .productivity), ("calendar", .productivity), ("task", .productivity),
        ("todo", .productivity), ("document", .productivity),
        ("learn", .education), ("study", .education), ("flashcard", .education),
        ("dictionary", .education), ("course", .education),
        ("health", .lifestyle), ("fitness", .lifestyle), ("habit", .lifestyle),
        ("weather", .lifestyle), ("recipe", .lifestyle), ("workout", .lifestyle),
        ("book", .books), ("reader", .books), ("comic", .books), ("manga", .books)
    ]

    init(app: StoreApp) {
        let name = app.name.lowercased()
        if let rule = Self.nameRules.first(where: { name.contains($0.0) }) {
            self = rule.1
            return
        }
        if let raw = app.category, let mapped = AppCategory(slug: raw) {
            self = mapped
            return
        }
        let haystack = [app.name,
                        app.subtitle ?? "",
                        app.localizedDescription ?? "",
                        app.developerName ?? ""]
            .joined(separator: " ")
            .lowercased()
        if let rule = Self.textRules.first(where: { haystack.contains($0.0) }) {
            self = rule.1
            return
        }
        self = .other
    }
}

// MARK: - Filtering

extension StoreApp {
    /// Catalogs are full of anime-themed apps that have nothing to do with
    /// anything else in the store. They are hidden from Browse entirely.
    var isHiddenFromBrowse: Bool {
        let text = [name, subtitle ?? "", category ?? "", localizedDescription ?? ""]
            .joined(separator: " ")
            .lowercased()
        return AppCategory.hiddenKeywords.contains { text.contains($0) }
    }
}

extension AppCategory {
    /// Matched against an app's name, subtitle, category and description.
    static let hiddenKeywords: [String] = [
        "anime", "hentai", "waifu", "vtuber", "isekai", "ecchi",
        "doujin", "oppai", "ahegao", "senpai"
    ]
}

// MARK: - Icons

/// Some catalogs fall back to the repository owner's GitHub avatar when an app
/// has no icon. That is a photograph of a person, not an app icon, so SideDeck
/// ignores those URLs and draws its own tile instead.
enum AppIconPolicy {

    private static let avatarHosts: Set<String> = [
        "avatars.githubusercontent.com",
        "secure.gravatar.com",
        "gravatar.com",
        "ui-avatars.com",
        "api.dicebear.com",
        "dicebear.com"
    ]

    static func isPersonalPhoto(_ raw: String?) -> Bool {
        guard let raw, let url = webURL(raw), let host = url.host?.lowercased() else { return false }
        if avatarHosts.contains(host) { return true }

        // github.com/<user>.png and gitlab.com/<user>.png are account avatars.
        if host == "github.com" || host == "www.github.com" || host == "gitlab.com" {
            let parts = url.path.split(separator: "/").filter { !$0.isEmpty }
            guard parts.count == 1, let last = parts.first else { return false }
            let file = last.lowercased()
            let looksLikeAccount = !file.contains(".")
                || file.hasSuffix(".png") || file.hasSuffix(".jpg") || file.hasSuffix(".jpeg")
            if looksLikeAccount, !file.hasPrefix("identicons") { return true }
        }

        if url.path.lowercased().contains("/avatar") { return true }
        return false
    }
}
