import Foundation
import Combine

// MARK: - Model

/// One app exactly as Apple's own storefront describes it.
///
/// Everything here comes from Apple's public endpoints: the charts feed and the
/// search API. No bundled catalog, no third-party index.
struct StoreCatalogApp: Identifiable, Hashable {
    var id: String
    var name: String
    var developer: String
    var bundleID: String? = nil
    var artworkURL: String? = nil
    var genre: String? = nil
    var priceText: String? = nil
    var storeURL: String? = nil
    var blurb: String? = nil
    var screenshots: [String] = []
    var rating: Double? = nil
    var ratingCount: Int? = nil
    var version: String? = nil
    var minOS: String? = nil
    var sizeBytes: Double? = nil

    /// Apple serves one URL for every icon size, named by the size it asks for.
    var largeArtworkURL: URL? {
        guard let artworkURL else { return nil }
        return URL(string: artworkURL.replacingOccurrences(of: "100x100bb", with: "512x512bb"))
    }

    /// The key an IPA source would use for the same app.
    var matchKey: String { (bundleID ?? id).lowercased() }
}

// MARK: - Wire formats

/// Apple's chart feed.
///
/// It is the one chart endpoint that still honours a genre, and it carries the
/// bundle id with every ranking — which is how an App Store row knows whether
/// the same app is also published as an `.ipa`.
private struct ChartFeed: Decodable {
    struct Feed: Decodable { var entry: Entry? }

    /// A one-app feed collapses its list into a single object, so both shapes
    /// are accepted.
    struct Entry: Decodable {
        var rows: [Row]

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let list = try? container.decode([Row].self) {
                rows = list
            } else if let single = try? container.decode(Row.self) {
                rows = [single]
            } else {
                rows = []
            }
        }
    }

    struct Row: Decodable {
        struct Text: Decodable { var label: String? }

        struct ID: Decodable {
            struct Attributes: Decodable {
                var bundleID: String?

                enum CodingKeys: String, CodingKey { case bundleID = "im:bundleId" }
            }

            var label: String?
            var attributes: Attributes?
        }

        struct Link: Decodable {
            struct Attributes: Decodable { var href: String? }
            var attributes: Attributes?
        }

        struct Category: Decodable {
            struct Attributes: Decodable { var term: String? }
            var attributes: Attributes?
        }

        var name: Text?
        var images: [Text]?
        var summary: Text?
        var price: Text?
        var artist: Text?
        var id: ID?
        var link: Link?
        var category: Category?

        enum CodingKeys: String, CodingKey {
            case name = "im:name"
            case images = "im:image"
            case summary
            case price = "im:price"
            case artist = "im:artist"
            case id, link, category
        }
    }

    var feed: Feed
}

private struct SearchResponse: Decodable {
    struct Row: Decodable {
        var trackId: Double?
        var trackName: String?
        var bundleId: String?
        var artistName: String?
        var artworkUrl100: String?
        var screenshotUrls: [String]?
        var description: String?
        var formattedPrice: String?
        var averageUserRating: Double?
        var userRatingCount: Int?
        var primaryGenreName: String?
        var trackViewUrl: String?
        var version: String?
        var minimumOsVersion: String?
        var fileSizeBytes: String?
    }

    var results: [Row]
}

private extension StoreCatalogApp {
    init?(chart row: ChartFeed.Row) {
        guard let name = row.name?.label, let developer = row.artist?.label else { return nil }
        let price = row.price?.label
        self.init(id: row.id?.attributes?.bundleID ?? row.id?.label ?? name,
                  name: name,
                  developer: developer,
                  bundleID: row.id?.attributes?.bundleID,
                  artworkURL: row.images?.last?.label,
                  genre: row.category?.attributes?.term,
                  priceText: price == "Get" ? "Free" : price,
                  storeURL: row.link?.attributes?.href ?? row.id?.label,
                  blurb: row.summary?.label)
    }

    init?(result row: SearchResponse.Row) {
        guard let name = row.trackName, let developer = row.artistName else { return nil }
        let price = row.formattedPrice
        self.init(id: row.bundleId ?? row.trackId.map { String(Int($0)) } ?? name,
                  name: name,
                  developer: developer,
                  bundleID: row.bundleId,
                  artworkURL: row.artworkUrl100,
                  genre: row.primaryGenreName,
                  priceText: price?.lowercased() == "get" ? "Free" : price,
                  storeURL: row.trackViewUrl,
                  blurb: row.description,
                  screenshots: row.screenshotUrls ?? [],
                  rating: row.averageUserRating,
                  ratingCount: row.userRatingCount,
                  version: row.version,
                  minOS: row.minimumOsVersion,
                  sizeBytes: Double(row.fileSizeBytes ?? ""))
    }
}

// MARK: - Catalog

/// The storefront's country. One place, so the charts and the search endpoint
/// can never disagree.
enum Storefront {
    static let country = "us"
}

/// Apple's storefront: the live charts, the categories, and search.
@MainActor
final class AppStoreCatalog: ObservableObject {

    enum Chart: String, CaseIterable, Identifiable {
        case free
        case paid

        var id: String { rawValue }
        var title: String { self == .free ? "Top Free" : "Top Paid" }
        var feedSlug: String { self == .free ? "topfreeapplications" : "toppaidapplications" }
    }

    struct Shelf: Identifiable, Hashable {
        let id: String
        let title: String
        let genreID: String?
    }

    /// Every App Store category, in the order a storefront would list them.
    static let shelves: [Shelf] = [
        Shelf(id: "all", title: "All", genreID: nil),
        Shelf(id: "games", title: "Games", genreID: "6014"),
        Shelf(id: "social", title: "Social", genreID: "6005"),
        Shelf(id: "photo", title: "Photo & Video", genreID: "6008"),
        Shelf(id: "music", title: "Music", genreID: "6011"),
        Shelf(id: "productivity", title: "Productivity", genreID: "6007"),
        Shelf(id: "utilities", title: "Utilities", genreID: "6002"),
        Shelf(id: "entertainment", title: "Entertainment", genreID: "6016"),
        Shelf(id: "education", title: "Education", genreID: "6017"),
        Shelf(id: "finance", title: "Finance", genreID: "6015"),
        Shelf(id: "health", title: "Health & Fitness", genreID: "6013"),
        Shelf(id: "shopping", title: "Shopping", genreID: "6024"),
        Shelf(id: "food", title: "Food & Drink", genreID: "6023"),
        Shelf(id: "travel", title: "Travel", genreID: "6003"),
        Shelf(id: "navigation", title: "Navigation", genreID: "6010"),
        Shelf(id: "books", title: "Books", genreID: "6018"),
        Shelf(id: "business", title: "Business", genreID: "6000"),
        Shelf(id: "news", title: "News", genreID: "6009"),
        Shelf(id: "sports", title: "Sports", genreID: "6004"),
        Shelf(id: "weather", title: "Weather", genreID: "6001"),
        Shelf(id: "lifestyle", title: "Lifestyle", genreID: "6012"),
        Shelf(id: "reference", title: "Reference", genreID: "6006")
    ]

    /// How many rankings one shelf loads at a time.
    static let chartLimit = 100

    @Published var chart: Chart = .free
    @Published private(set) var shelfID = "all"
    @Published private(set) var apps: [StoreCatalogApp] = []
    @Published private(set) var results: [StoreCatalogApp] = []
    @Published private(set) var isLoading = false
    @Published private(set) var isSearching = false
    @Published private(set) var failure: String?

    /// Charts are small and change slowly, so each shelf is kept for the session.
    private var cache: [String: [StoreCatalogApp]] = [:]

    var selectionKey: String { "\(chart.rawValue)|\(shelfID)" }

    func select(chart: Chart) {
        self.chart = chart
    }

    func select(shelf id: String) {
        shelfID = id
    }

    func loadChart(force: Bool = false) async {
        let key = selectionKey
        if !force, let cached = cache[key] {
            apps = cached
            failure = nil
            return
        }

        isLoading = true
        failure = nil
        defer { isLoading = false }

        // The genre is part of the path, not a query: it is the only spelling
        // Apple's charts still honour.
        let genre = Self.shelves.first { $0.id == shelfID }?.genreID
        var path = "https://itunes.apple.com/\(Storefront.country)/rss/\(chart.feedSlug)/limit=\(Self.chartLimit)"
        if let genre { path += "/genre=\(genre)" }
        path += "/json"

        do {
            guard let url = URL(string: path) else { return }
            let data = try await Self.get(url)
            let feed = try JSONDecoder().decode(ChartFeed.self, from: data)
            let list = Self.dedupe((feed.feed.entry?.rows ?? []).compactMap(StoreCatalogApp.init(chart:)))
            cache[key] = list
            apps = list
        } catch {
            failure = "Apple's storefront didn't answer. Pull to refresh."
            apps = cache[key] ?? []
        }
    }

    /// Apple's search endpoint reaches the whole store, not just what is charting.
    func search(_ raw: String) async {
        let term = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else {
            results = []
            failure = nil
            isSearching = false
            return
        }

        isSearching = true
        defer { isSearching = false }

        // Typing shouldn't fire a request per keystroke.
        try? await Task.sleep(nanoseconds: 350_000_000)
        guard !Task.isCancelled else { return }

        guard var components = URLComponents(string: "https://itunes.apple.com/search") else { return }
        components.queryItems = [
            URLQueryItem(name: "term", value: term),
            URLQueryItem(name: "entity", value: "software"),
            URLQueryItem(name: "country", value: Storefront.country),
            URLQueryItem(name: "limit", value: "200")
        ]

        do {
            guard let url = components.url else { return }
            let data = try await Self.get(url)
            let response = try JSONDecoder().decode(SearchResponse.self, from: data)
            let list = Self.dedupe(response.results.compactMap(StoreCatalogApp.init(result:)))
            results = list
            failure = list.isEmpty ? "Nothing on the App Store matches “\(term)”." : nil
        } catch {
            failure = "Search didn't reach the App Store. Try again in a moment."
        }
    }

    // MARK: Networking

    nonisolated private static func get(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue("SideDeck/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return data
    }

    /// Apple's artwork for one bundle id — what fills in icons that a third-party
    /// source left blank.
    nonisolated static func artwork(forBundleID bundleID: String) async -> String? {
        guard var components = URLComponents(string: "https://itunes.apple.com/lookup") else { return nil }
        components.queryItems = [
            URLQueryItem(name: "bundleId", value: bundleID),
            URLQueryItem(name: "country", value: Storefront.country),
        ]
        guard let url = components.url,
              let data = try? await get(url),
              let response = try? JSONDecoder().decode(SearchResponse.self, from: data),
              let artwork = response.results.first?.artworkUrl100 else { return nil }
        return artwork
    }

    // MARK: De-duplication

    /// Apple's own feeds occasionally repeat an app across a genre boundary.
    nonisolated static func dedupe(_ apps: [StoreCatalogApp]) -> [StoreCatalogApp] {
        var seen = Set<String>()
        var kept: [StoreCatalogApp] = []
        for app in apps where !seen.contains(app.matchKey) {
            seen.insert(app.matchKey)
            kept.append(app)
        }
        return kept
    }
}
