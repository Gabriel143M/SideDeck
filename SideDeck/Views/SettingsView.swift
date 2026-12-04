import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: StoreModel
    @EnvironmentObject private var installer: InstallController
    @EnvironmentObject private var updates: UpdateChecker
    @EnvironmentObject private var signing: SigningStore

    @State private var ipaLink = ""
    @State private var note: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Engine", selection: Binding(
                        get: { store.installTarget },
                        set: { store.setInstallTarget($0) }
                    )) {
                        ForEach(InstallTarget.allCases) { target in
                            Text(label(for: target)).tag(target)
                        }
                    }

                    Text(store.installTarget.detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Install engine")
                } footer: {
                    Text("SideDeck is the default and the only engine that installs without another app: it re-signs a build only when the build needs it. Pick kSign or another engine and SideDeck downloads the IPA and hands it over instead.")
                }

                Section {
                    NavigationLink {
                        SigningView()
                    } label: {
                        LabeledContent("Signing", value: signing.isReady ? signing.summary : "Optional")
                    }
                } header: {
                    Text("Direct installs")
                } footer: {
                    Text("A certificate is optional: apps that arrive already signed are installed untouched. Import a .p12 and its .mobileprovision only to re-sign builds that arrive unsigned.")
                }

                Section {
                    Text("kSign keeps the certificate inside its own storage, so no other app can read it. Open kSign, find the screen that lists your certificate and look for Share next to it: share it to SideDeck and the import screen opens with the .p12 already there.")
                    Text("If your kSign build has no Share button, it can't hand the file out — then the certificate has to come from whoever issued it: a signing service's dashboard, or developer.apple.com ▸ Certificates. A .p12 plus its matching .mobileprovision from Files ▸ Downloads, iCloud Drive or a Mail attachment import exactly the same way.")
                    Text("The password is the one chosen when the .p12 was exported, or the one written next to the download on the issuer's page.")
                } header: {
                    Text("Getting the certificate out of kSign")
                } footer: {
                    Text("Import both files on the Signing screen above. Nothing leaves this iPhone, and apps that arrive already signed need none of it.")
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
                    Text("Paste a direct .ipa link: SideDeck installs a signed build as it is and signs the rest with your certificate.")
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
                        Text("Automatic updates need your certificate: SideDeck's own releases ship unsigned, so import a certificate in Settings ▸ Signing and each new release signs and installs itself over this copy. Apps that arrive already signed still install without one. With kSign or another engine picked above, an update is handed to that engine instead.")
                    }
                }

                Section("About") {
                    LabeledContent("Version", value: appVersion)
                    LabeledContent("Install target", value: store.installTarget.title)

                    Text("SideDeck installs IPAs straight to the Home Screen through iOS's installer: a build that already carries a signature is served untouched, one that doesn't is signed with your own certificate first. For the other engines it builds the sideload link (SideStore, AltStore) or downloads the IPA and hands the file over in the share sheet (ESign, LiveContainer).")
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
