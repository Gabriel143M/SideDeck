import SwiftUI
import UIKit

struct BrowseView: View {
    @EnvironmentObject private var store: StoreModel
    @EnvironmentObject private var installer: InstallController
    @EnvironmentObject private var updates: UpdateChecker
    @EnvironmentObject private var signing: SigningStore
    @State private var query = ""

    private let columns = [GridItem(.adaptive(minimum: 100), spacing: 18)]

    var body: some View {
        NavigationStack {
            Group {
                if store.cachedAppCount == 0 {
                    emptyState
                } else {
                    content
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Browse")
            .searchable(text: $query, prompt: "Search apps")
            .refreshable { await store.refreshAll() }
            .navigationDestination(for: AppHit.self) { hit in
                AppDetailView(hit: hit)
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        Task { await store.refreshAll() }
                    } label: {
                        if store.isRefreshing {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                    }
                    .disabled(store.isRefreshing)
                }
            }
        }
    }

    private var content: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 28) {
                if query.isEmpty, let update = updates.availableUpdate {
                    updateBanner(update)
                }

                if query.isEmpty, !store.featuredApps.isEmpty {
                    featuredRow
                }

                if !query.isEmpty, sections.isEmpty {
                    Text("No apps match “\(query)”.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                }

                ForEach(sections) { section in
                    VStack(alignment: .leading, spacing: 14) {
                        SectionHeader(title: section.title,
                                      subtitle: section.subtitle,
                                      symbol: AppCategory(rawValue: section.id)?.symbol)
                        LazyVGrid(columns: columns, alignment: .leading, spacing: 22) {
                            ForEach(section.apps) { hit in
                                NavigationLink(value: hit) {
                                    AppTile(hit: hit, iconURL: store.iconURL(for: hit))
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
    }

    private func updateBanner(_ info: UpdateInfo) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Theme.accent)

            VStack(alignment: .leading, spacing: 3) {
                Text("SideDeck \(info.version) is ready")
                    .font(.subheadline.weight(.semibold))
                Text(signing.isReady
                     ? "In place — SideDeck signs and installs it itself."
                     : "In place — kSign signs it from the share sheet. No certificate needed here.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            Button("Update") {
                Haptics.tap()
                installer.update(to: info, target: store.installTarget)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)
            .controlSize(.small)
        }
        .padding(14)
        .background(Theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var featuredRow: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Featured", subtitle: "Hand-picked by your sources")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(store.featuredApps) { hit in
                        NavigationLink(value: hit) {
                            FeatureCard(hit: hit, iconURL: store.iconURL(for: hit))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: store.isRefreshing ? "arrow.triangle.2.circlepath" : "square.grid.2x2")
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(Theme.accent)

            Text(store.isRefreshing ? "Loading sources…" : "No apps yet")
                .font(.headline)

            Text(store.isRefreshing
                 ? "Pulling the latest listings."
                 : "Pull down to refresh, or add a source in the Sources tab.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
    }

    private var sections: [SourceSection] {
        store.sections(matching: query)
    }
}
