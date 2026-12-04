import SwiftUI
import UIKit

/// The storefront: Apple's live charts and search, drawn with the real icons,
/// prices and screenshots Apple publishes for them.
struct AppStoreView: View {
    @EnvironmentObject private var store: StoreModel
    @StateObject private var catalog = AppStoreCatalog()
    @State private var query = ""

    private var isSearching: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22) {
                    if isSearching {
                        searchResults
                    } else {
                        storefront
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("App Store")
            .searchable(text: $query, prompt: "Search the App Store")
            .refreshable { await catalog.loadChart(force: true) }
            .navigationDestination(for: StoreCatalogApp.self) { app in
                AppStoreDetailView(app: app)
            }
            .navigationDestination(for: AppHit.self) { hit in
                AppDetailView(hit: hit)
            }
            .task(id: catalog.selectionKey) { await catalog.loadChart() }
            .task(id: query) { await catalog.search(query) }
        }
    }

    // MARK: Storefront

    private var storefront: some View {
        VStack(alignment: .leading, spacing: 18) {
            intro

            Picker("Chart", selection: Binding(
                get: { catalog.chart },
                set: { catalog.select(chart: $0) }
            )) {
                ForEach(AppStoreCatalog.Chart.allCases) { chart in
                    Text(chart.title).tag(chart)
                }
            }
            .pickerStyle(.segmented)

            shelfChips

            if catalog.isLoading && catalog.apps.isEmpty {
                loading
            } else if catalog.apps.isEmpty {
                message(catalog.failure ?? "Nothing to show right now.",
                        symbol: "wifi.exclamationmark")
            } else {
                ForEach(catalog.apps.indices, id: \.self) { index in
                    let app = catalog.apps[index]
                    NavigationLink(value: app) {
                        StoreRow(rank: index + 1, app: app, hasIPA: ipaKeys.contains(app.matchKey))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("The App Store, live")
                .font(.headline)
            Text("Apple's own top charts and search, with the real icons, prices and screenshots. Tapping an app opens its App Store page, and the App Store installs it — Apple never hands these over as .ipa files. Apps that their developers do publish as an .ipa appear in Browse as well, and are marked here.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.accent.opacity(0.12),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var shelfChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(AppStoreCatalog.shelves) { shelf in
                    let selected = catalog.shelfID == shelf.id
                    Button {
                        Haptics.tap()
                        catalog.select(shelf: shelf.id)
                    } label: {
                        Text(shelf.title)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .background(
                                Capsule().fill(selected
                                               ? Theme.accent
                                               : Color(.secondarySystemGroupedBackground))
                            )
                            .foregroundStyle(selected ? Color.white : Color.primary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: Search

    private var searchResults: some View {
        VStack(alignment: .leading, spacing: 14) {
            if catalog.isSearching && catalog.results.isEmpty {
                loading
            } else if catalog.results.isEmpty {
                message(catalog.failure ?? "No apps found.", symbol: "magnifyingglass")
            } else {
                Text("\(catalog.results.count) apps")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                ForEach(catalog.results) { app in
                    NavigationLink(value: app) {
                        StoreRow(rank: nil, app: app, hasIPA: ipaKeys.contains(app.matchKey))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: Bits

    /// Bundle ids that a source in this app also publishes as an .ipa.
    private var ipaKeys: Set<String> {
        Set(store.allApps.map { $0.app.bundleIdentifier.lowercased() })
    }

    private var loading: some View {
        HStack(spacing: 10) {
            ProgressView()
            Text("Asking Apple…")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 50)
    }

    private func message(_ text: String, symbol: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Theme.accent)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 50)
        .padding(.horizontal, 24)
    }
}

// MARK: - Row

struct StoreRow: View {
    let rank: Int?
    let app: StoreCatalogApp
    let hasIPA: Bool

    var body: some View {
        HStack(spacing: 12) {
            if let rank {
                Text("\(rank)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 20, alignment: .trailing)
            }

            IconView(url: app.largeArtworkURL?.absoluteString, name: app.name, size: 56)

            VStack(alignment: .leading, spacing: 2) {
                Text(app.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(app.genre ?? app.developer)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                if hasIPA {
                    Label("IPA in Browse", systemImage: "arrow.down.circle.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                }
            }

            Spacer(minLength: 8)

            Text(app.priceText ?? "View")
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 11)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color(.tertiarySystemFill)))
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }
}

// MARK: - Detail

struct AppStoreDetailView: View {
    let app: StoreCatalogApp

    @EnvironmentObject private var store: StoreModel
    @EnvironmentObject private var installer: InstallController

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                actions
                if !app.screenshots.isEmpty {
                    screenshotsRow
                }
                aboutCard
                detailsCard
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(app.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if let raw = app.storeURL, let url = webURL(raw) {
                    ShareLink(item: url.absoluteString) {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            IconView(url: app.largeArtworkURL?.absoluteString, name: app.name, size: 92)

            VStack(alignment: .leading, spacing: 5) {
                Text(app.name)
                    .font(.title2.bold())
                    .lineLimit(2)
                Text(app.developer)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    if let price = app.priceText {
                        Text(price)
                            .font(.caption.weight(.semibold))
                    }
                    if let rating = app.rating, rating > 0 {
                        Label(String(format: "%.1f", rating), systemImage: "star.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer(minLength: 0)
        }
    }

    private var actions: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let raw = app.storeURL, let url = webURL(raw) {
                Button {
                    Haptics.tap()
                    _ = Installer.open(url)
                } label: {
                    Label("View on the App Store", systemImage: "arrow.up.forward.app.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(Theme.accent)
            }

            if let hit = store.ipaHit(matching: app.matchKey) {
                NavigationLink(value: hit) {
                    Label("Install the IPA with \(store.installTarget.title)",
                          systemImage: "arrow.down.circle.fill")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 3)
                }
                .buttonStyle(.bordered)
            } else {
                Text("Apple doesn't publish this app as an .ipa, so it installs from the App Store rather than from SideDeck. If its developer also ships an .ipa, it is in Browse.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var screenshotsRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Screenshots")
                .font(.headline)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(app.screenshots, id: \.self) { raw in
                        if let url = webURL(raw) {
                            AsyncImage(url: url) { phase in
                                if let image = phase.image {
                                    image.resizable().scaledToFill()
                                } else {
                                    Color(.tertiarySystemFill)
                                }
                            }
                            .frame(width: 200, height: 400)
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                    }
                }
            }
        }
    }

    private var aboutCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("About")
                .font(.headline)
            Text(app.blurb?.isEmpty == false
                 ? app.blurb!
                 : "Apple didn't send a description for this app in the chart feed. Open its App Store page for the full listing.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private var detailsCard: some View {
        VStack(spacing: 0) {
            InfoRow(label: "Price", value: app.priceText ?? "—")
            Divider()
            InfoRow(label: "Category", value: app.genre ?? "—")
            Divider()
            InfoRow(label: "Version", value: app.version ?? "—")
            Divider()
            InfoRow(label: "Size", value: formattedBytes(app.sizeBytes))
            Divider()
            InfoRow(label: "Minimum iOS", value: app.minOS ?? "—")
            if let bundleID = app.bundleID {
                Divider()
                InfoRow(label: "Bundle ID", value: bundleID)
            }
            if let count = app.ratingCount, count > 0 {
                Divider()
                InfoRow(label: "Ratings", value: "\(count.formatted())")
            }
        }
        .card()
    }
}
