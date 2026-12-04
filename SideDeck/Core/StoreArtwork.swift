import Foundation

/// Apple's public lookup endpoint, asked for one thing only: the artwork of an
/// app whose own source (or GitHub release) shipped no icon.
enum StoreArtwork {
    /// One storefront, so every lookup agrees with every other one.
    static let country = "us"

    static func lookup(forBundleID bundleID: String) async -> String? {
        let key = bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty,
              var components = URLComponents(string: "https://itunes.apple.com/lookup") else {
            return nil
        }
        components.queryItems = [
            URLQueryItem(name: "bundleId", value: key),
            URLQueryItem(name: "country", value: country)
        ]
        guard let url = components.url else { return nil }

        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        request.setValue("SideDeck/1.0 (iOS)", forHTTPHeaderField: "User-Agent")

        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let decoded = try? JSONDecoder().decode(Response.self, from: data) else {
            return nil
        }
        return decoded.results.first?.artworkUrl100
    }

    private struct Response: Decodable {
        struct Row: Decodable { var artworkUrl100: String? }
        var results: [Row]
    }
}
