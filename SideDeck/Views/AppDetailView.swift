import SwiftUI
import UIKit

struct AppDetailView: View {
    let hit: AppHit

    @EnvironmentObject private var store: StoreModel
    @State private var alertMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                actions
                if let shots = hit.app.screenshots, !shots.isEmpty {
                    screenshotsRow(shots)
                }
                detailsCard
                descriptionCard
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(hit.app.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                if let shareValue = shareText {
                    ShareLink(item: shareValue) {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
        }
        .alert("SideDeck", isPresented: Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )) {
            Button("OK", role: .cancel) { alertMessage = nil }
        } message: {
            Text(alertMessage ?? "")
        }
    }

    // MARK: Sections

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            IconView(url: hit.app.iconURL, name: hit.app.name, size: 88)

            VStack(alignment: .leading, spacing: 5) {
                Text(hit.app.name)
                    .font(.title2.bold())
                    .lineLimit(2)
                Text(hit.app.developerName ?? hit.sourceName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(hit.sourceName)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Theme.accent.opacity(0.15)))
                    .foregroundStyle(Theme.accent)
            }

            Spacer(minLength: 0)
        }
    }

    private var actions: some View {
        VStack(spacing: 10) {
            Button {
                install()
            } label: {
                Label("Install with \(store.installTarget.title)", systemImage: "arrow.down.circle.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(Theme.accent)
            .disabled(hit.app.ipaURL == nil)

            HStack(spacing: 10) {
                Button {
                    copyLink()
                } label: {
                    Label("Copy IPA link", systemImage: "doc.on.doc")
                }
                .disabled(hit.app.ipaURL == nil)

                Spacer()

                if let version = hit.app.displayVersion {
                    Text("v\(version)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .font(.footnote)
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
    }

    private var detailsCard: some View {
        VStack(spacing: 0) {
            InfoRow(label: "Version", value: hit.app.displayVersion ?? "—")
            Divider()
            InfoRow(label: "Size", value: formattedBytes(hit.app.resolvedSize))
            Divider()
            InfoRow(label: "Minimum iOS", value: hit.app.minOSVersion ?? "—")
            Divider()
            InfoRow(label: "Category", value: hit.app.category?.capitalized ?? "—")
            Divider()
            InfoRow(label: "Bundle ID", value: hit.app.bundleIdentifier)
        }
        .card()
    }

    private var descriptionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("About")
                .font(.headline)
            Text(hit.app.localizedDescription ?? hit.app.subtitle ?? "No description provided by the source.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func screenshotsRow(_ urls: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Screenshots")
                .font(.headline)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(urls, id: \.self) { raw in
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

    // MARK: Actions

    private func install() {
        guard let raw = hit.app.ipaURL, let url = webURL(raw) else {
            alertMessage = "This listing doesn't include a download link yet."
            return
        }
        Haptics.tap()
        alertMessage = Installer.performInstall(ipa: url.absoluteString, target: store.installTarget)
    }

    private func copyLink() {
        guard let raw = hit.app.ipaURL, let url = webURL(raw) else { return }
        UIPasteboard.general.string = url.absoluteString
        Haptics.success()
        alertMessage = "IPA link copied. In SideStore tap + in My Apps and pick it from the clipboard, or paste it into Settings → Install any IPA."
    }

    private var shareText: String? {
        guard let raw = hit.app.ipaURL, let url = webURL(raw) else { return nil }
        return url.absoluteString
    }
}
