import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: StoreModel

    @State private var ipaLink = ""
    @State private var note: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Install with", selection: Binding(
                        get: { store.installTarget },
                        set: { store.setInstallTarget($0) }
                    )) {
                        ForEach(InstallTarget.allCases) { target in
                            Text(target.title).tag(target)
                        }
                    }
                } header: {
                    Text("Install engine")
                } footer: {
                    Text(store.installTarget.detail)
                }

                Section {
                    TextField("https://…/App.ipa", text: $ipaLink)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)

                    Button {
                        installFromLink()
                    } label: {
                        Label("Install this IPA", systemImage: "arrow.down.circle")
                    }
                    .disabled(ipaLink.trimmingCharacters(in: .whitespaces).isEmpty)
                } header: {
                    Text("Install any IPA")
                } footer: {
                    Text("Paste a direct .ipa link and SideDeck hands it to \(store.installTarget.title).")
                }

                Section("Launcher") {
                    LabeledContent("Shortcuts", value: "\(store.entries.count)")
                    Button("Restore built-in shortcuts") {
                        store.restoreDefaultEntries()
                        note = "Built-in shortcuts were added back."
                    }
                }

                Section("Sources") {
                    LabeledContent("Cached apps", value: "\(store.cachedAppCount)")
                    LabeledContent("Sources", value: "\(store.sources.count)")

                    Button("Refresh all sources") {
                        Task { await store.refreshAll() }
                    }
                    .disabled(store.isRefreshing)

                    Button("Clear cached listings", role: .destructive) {
                        store.clearCaches()
                        note = "Cached listings cleared. Pull to refresh in Browse to reload them."
                    }
                }

                Section("About") {
                    LabeledContent("Version", value: appVersion)
                    LabeledContent("Install target", value: store.installTarget.title)

                    Text("SideDeck is a front end for SideStore. iOS does not let one app install another, so SideDeck builds the sideload link and SideStore signs the app with your own Apple ID.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .alert("SideDeck", isPresented: Binding(
                get: { note != nil },
                set: { if !$0 { note = nil } }
            )) {
                Button("OK", role: .cancel) { note = nil }
            } message: {
                Text(note ?? "")
            }
        }
    }

    private func installFromLink() {
        guard let url = webURL(ipaLink) else {
            note = "That doesn't look like a link."
            return
        }
        Haptics.tap()
        note = Installer.performInstall(ipa: url.absoluteString, target: store.installTarget)
            ?? "Handed to \(store.installTarget.title)."
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }
}
