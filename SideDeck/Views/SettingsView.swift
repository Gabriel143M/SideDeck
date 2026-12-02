import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: StoreModel
    @EnvironmentObject private var installer: InstallController
    @EnvironmentObject private var updates: UpdateChecker
    @EnvironmentObject private var signing: SigningStore

    @State private var ipaLink = ""
    @State private var note: String?
    @State private var showTutorial = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Installs", value: "SideDeck")
                } header: {
                    Text("Install engine")
                } footer: {
                    Text("Every app and every SideDeck update is downloaded, signed with your certificate and installed by SideDeck itself. kSign is never opened, and no other app is involved.")
                }

                Section {
                    Button {
                        showTutorial = true
                    } label: {
                        Label("Setup guide: signing & kSign", systemImage: "list.number")
                    }

                    NavigationLink {
                        SigningView()
                    } label: {
                        LabeledContent("Signing", value: signing.isReady ? signing.summary : "Set up")
                    }
                } header: {
                    Text("Direct installs")
                } footer: {
                    Text("Import your .p12 and .mobileprovision to let SideDeck sign and install apps itself, with no other app involved.")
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
                    Text("Paste a direct .ipa link and SideDeck signs it with your certificate and installs it.")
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

                Section {
                    Toggle("Install updates automatically", isOn: Binding(
                        get: { store.autoUpdateWithKSign },
                        set: { store.setAutoUpdate($0) }
                    ))

                    switch updates.state {
                    case .idle:
                        Text("Not checked yet.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    case .checking:
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("Checking GitHub…")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    case .upToDate(let latest):
                        LabeledContent("Latest", value: latest)
                        Label("You're up to date.", systemImage: "checkmark.circle")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    case .available(let info):
                        LabeledContent("Latest", value: info.version)

                        Button {
                            Haptics.tap()
                            installer.update(to: info, target: store.installTarget)
                        } label: {
                            Label("Update to \(info.version)", systemImage: "arrow.down.circle")
                        }

                        if let notes = info.notes, !notes.isEmpty {
                            Text(notes)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(8)
                        }
                    case .failed(let message):
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }

                    Button {
                        Task { await updates.check() }
                    } label: {
                        Label("Check for updates", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .disabled(updates.isChecking)
                } header: {
                    Text("Updates")
                } footer: {
                    if signing.isReady {
                        Text("Automatic updates install themselves as soon as a newer release exists: SideDeck downloads it, signs it with your certificate and hands it to iOS, which replaces this copy. Keep SideDeck open while it installs.")
                    } else {
                        Text("Automatic updates need your certificate: import it in Settings ▸ Signing and SideDeck will sign each new release and install it over this copy by itself.")
                    }
                }

                Section("About") {
                    LabeledContent("Version", value: appVersion)
                    LabeledContent("Install target", value: store.installTarget.title)

                    Text("SideDeck signs IPAs with your own certificate and installs them straight to the Home Screen through iOS's installer. For the other engines it builds the sideload link (SideStore, AltStore) or downloads the IPA and hands the file over in the share sheet (ESign, LiveContainer).")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .sheet(isPresented: $showTutorial) {
                SigningTutorialView()
            }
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

    private func label(for target: InstallTarget) -> String {
        switch target {
        case .sideDeck: return "SideDeck (built in)"
        case .kSign: return "kSign"
        default: return target.title
        }
    }

    private func installFromLink() {
        guard let url = webURL(ipaLink) else {
            installer.message = "That doesn't look like a link."
            return
        }
        Haptics.tap()
        installer.install(ipa: url.absoluteString,
                          name: IPADownload.suggestedName(for: url),
                          target: store.installTarget)
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(short) (\(build))"
    }
}
