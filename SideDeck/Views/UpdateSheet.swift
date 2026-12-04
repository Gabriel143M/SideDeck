import SwiftUI

/// The update screen a normal app puts up when a new version is out.
///
/// Updating stays inside SideDeck: it downloads the release, signs it with the
/// imported certificate and hands it to iOS, which replaces this copy on the
/// Home Screen. Nothing is opened in Safari and no other app is required.
struct UpdateSheet: View {
    let info: UpdateInfo

    @EnvironmentObject private var installer: InstallController
    @EnvironmentObject private var signing: SigningStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header

                    if let notes {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("What's new")
                                .font(.subheadline.weight(.semibold))
                            Text(notes)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    Text(route)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Button {
                        Haptics.tap()
                        installer.update(to: info)
                        dismiss()
                    } label: {
                        Label("Update now", systemImage: "arrow.down.circle.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                    .controlSize(.large)
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Software Update")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Later") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var header: some View {
        HStack(spacing: 14) {
            Image(systemName: "arrow.down.app.fill")
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(Theme.accent)

            VStack(alignment: .leading, spacing: 3) {
                Text("SideDeck \(info.version)")
                    .font(.title3.weight(.bold))
                Text("You're on \(UpdateChecker.installedVersion)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    /// Release notes are markdown, so the bullets read as bullets.
    private var notes: AttributedString? {
        guard let raw = info.notes?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else { return nil }
        return (try? AttributedString(markdown: raw)) ?? AttributedString(raw)
    }

    private var route: String {
        if signing.isReady {
            return "SideDeck downloads this release, signs it with your certificate and installs it over this copy — no other app involved. Keep SideDeck open: iOS closes and reopens it when the install finishes."
        }
        return "This release is unsigned, so it has to be signed before iOS will install it. Import your certificate in Settings ▸ Signing and SideDeck installs updates by itself. Until then, Update now downloads it and opens kSign in the share sheet."
    }
}
