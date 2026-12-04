import SwiftUI
import UIKit

/// The App Store tab: one shop for every app SideDeck can install from an
/// `.ipa` — each developer's own release, signed with your own certificate.
/// No App Store links: nothing appears here that cannot be downloaded as a file.
struct AppStoreView: View {
    @EnvironmentObject private var store: StoreModel
    @EnvironmentObject private var installer: InstallController
    @EnvironmentObject private var installed: InstalledApps
    @StateObject private var catalog = IPAStore()
    @State private var query = ""

    private var isSearching: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var sections: [SourceSection] {
        catalog.sections(matching: query)
    }

    /// Apps SideDeck installed that a source now lists with a newer build.
    private var updates: [AppUpdate] {
        catalog.updates(installed: installed.apps)
    }

    /// The well-known apps the shop has, shown as a rail so the tab opens on
    /// apps people recognise instead of a wall of niche tools.
    private var popular: [AppHit] {
        catalog.popular()
    }

    private var showsPopular: Bool {
        catalog.shelfID == "all" && !isSearching && !popular.isEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22) {
                    intro

                    if !updates.isEmpty {
                        updatesSection
                    }

                    if showsPopular {
                        popularRail
                    }

                    if !catalog.apps.isEmpty {
                        shelfChips
                    }

                    if catalog.isLoading && catalog.apps.isEmpty {
                        loading
                    } else if catalog.apps.isEmpty {
                        message(catalog.failure ?? "Nothing to install right now.",
                                symbol: "wifi.exclamationmark")
                    } else if sections.isEmpty {
                        message("No .ipa matches “\(query)”.", symbol: "magnifyingglass")
                    } else {
                        ForEach(sections) { section in
                            VStack(alignment: .leading, spacing: 12) {
                                SectionHeader(title: section.title,
                                              subtitle: section.subtitle,
                                              symbol: AppCategory(rawValue: section.id)?.symbol)
                                ForEach(section.apps) { hit in
                                    NavigationLink(value: hit) {
                                        IPARow(hit: hit)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("App Store")
            .searchable(text: $query, prompt: "Search .ipa apps")
            .refreshable { await catalog.load(force: true) }
            .navigationDestination(for: AppHit.self) { hit in
                AppDetailView(hit: hit)
            }
            .task { await catalog.load() }
        }
    }

    // MARK: Updates

    private var updatesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Updates",
                          subtitle: updates.count == 1
                          ? "1 installed app has a newer build"
                          : "\(updates.count) installed apps have a newer build",
                          symbol: "arrow.down.circle.fill")

            ForEach(updates) { update in
                UpdateRow(update: update) { install(update) }
            }
        }
    }

    /// Updates install exactly like a first install: the same engine, the same
    /// in-app signer, and iOS replaces the old build on the Home Screen.
    private func install(_ update: AppUpdate) {
        guard let raw = update.hit.app.ipaURL else { return }
        Haptics.tap()
        installer.install(ipa: raw, name: update.hit.app.name, target: store.installTarget)
    }

    // MARK: Popular

    private var popularRail: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Popular apps",
                          subtitle: "The names everyone knows, each one a real .ipa",
                          symbol: "flame.fill")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 14) {
                    ForEach(popular) { hit in
                        NavigationLink(value: hit) {
                            VStack(spacing: 6) {
                                IconView(url: hit.app.iconURL, name: hit.app.name, size: 62)
                                Text(hit.app.name)
                                    .font(.caption2)
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                    .frame(width: 76)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    // MARK: Header

    private var intro: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text("Every .ipa in one shop")
                    .font(.headline)
                Spacer(minLength: 8)
                if !catalog.apps.isEmpty {
                    Text("\(catalog.apps.count)")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Theme.accent.opacity(0.18)))
                        .foregroundStyle(Theme.accent)
                }
            }

            Text(catalog.apps.isEmpty
                 ? "Asking \(catalog.sourceCount) sources for their .ipa files…"
                 : "Each listing is a real .ipa from the app's own developer. Tap one to install it with your certificate — nothing here sends you to the App Store.")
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
                shelfChip(title: "All", id: "all", count: catalog.count(for: nil))
                ForEach(AppCategory.allCases) { category in
                    shelfChip(title: category.title,
                              id: category.rawValue,
                              count: catalog.count(for: category))
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func shelfChip(title: String, id: String, count: Int) -> some View {
        let selected = catalog.shelfID == id
        return Button {
            Haptics.tap()
            catalog.shelfID = id
        } label: {
            HStack(spacing: 5) {
                Text(title)
                Text("\(count)")
                    .font(.caption2.weight(.semibold))
                    .opacity(0.7)
            }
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

    // MARK: Bits

    private var loading: some View {
        HStack(spacing: 10) {
            ProgressView()
            Text("Pulling every source…")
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

// MARK: - Update row

/// An installed app with a newer build: what you have, what is waiting, and one
/// button that installs it.
struct UpdateRow: View {
    let update: AppUpdate
    let action: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            IconView(url: update.hit.app.iconURL, name: update.hit.app.name, size: 52)

            VStack(alignment: .leading, spacing: 3) {
                Text(update.hit.app.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)

                Text("v\(update.installed.version ?? "—") → v\(update.version)")
                    .font(.caption)
                    .foregroundStyle(Theme.accent)

                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Button("Update", action: action)
                .font(.caption.weight(.bold))
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
                .controlSize(.small)
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private var detail: String {
        var parts: [String] = []
        if let size = update.hit.app.resolvedSize, size > 0 { parts.append(formattedBytes(size)) }
        parts.append(update.hit.sourceName)
        return parts.joined(separator: " · ")
    }
}

// MARK: - Row

/// A shop row: icon, name, who makes it, the version and the size of the file
/// that will actually be downloaded.
struct IPARow: View {
    let hit: AppHit

    var body: some View {
        HStack(spacing: 12) {
            IconView(url: hit.app.iconURL, name: hit.app.name, size: 56)

            VStack(alignment: .leading, spacing: 3) {
                Text(hit.app.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)

                Text(hit.app.developerName ?? hit.sourceName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text("Get")
                .font(.caption.weight(.bold))
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(Capsule().fill(Theme.accent.opacity(0.15)))
                .foregroundStyle(Theme.accent)
        }
        .padding(11)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
    }

    private var detail: String {
        var parts: [String] = []
        if let version = hit.app.displayVersion { parts.append("v\(version)") }
        if let size = hit.app.resolvedSize, size > 0 { parts.append(formattedBytes(size)) }
        parts.append(hit.app.resolvedCategory.title)
        return parts.joined(separator: " · ")
    }
}
