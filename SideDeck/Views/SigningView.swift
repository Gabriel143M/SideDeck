import SwiftUI
import UniformTypeIdentifiers

/// Certificate import and the one-time local-install trust setup.
struct SigningView: View {
    @EnvironmentObject private var signing: SigningStore
    @EnvironmentObject private var store: StoreModel
    @EnvironmentObject private var local: LocalInstallService

    @State private var password = ""
    @State private var picking: PickedFile?
    @State private var status: String?
    @State private var statusIsError = false
    @State private var showGuide = false

    private enum PickedFile: String, Identifiable {
        case certificate
        case profile

        var id: String { rawValue }
    }

    var body: some View {
        Form {
            if let incoming = signing.incoming {
                Section {
                    LabeledContent(incoming.isProfile ? "Profile received" : "Certificate received",
                                   value: incoming.name)

                    if incoming.isProfile {
                        Button {
                            importProfile(incoming.url)
                            signing.discardIncoming()
                        } label: {
                            Label("Import this profile", systemImage: "doc.badge.gearshape")
                        }
                    } else {
                        SecureField("Certificate password", text: $password)
                            .textContentType(.password)

                        Button {
                            importCertificate(incoming.url)
                        } label: {
                            Label("Import this certificate", systemImage: "key.horizontal")
                        }
                    }
                } header: {
                    Text("Sent to SideDeck")
                } footer: {
                    Text("Type the password kSign (or whoever issued the .p12) uses, then import it once. SideDeck keeps it on this iPhone and signs every app and every update with it from then on — no other app is opened.")
                }
            }

            Section {
                LabeledContent("Certificate", value: signing.certificateName ?? "Not needed")

                if let profile = signing.profile {
                    LabeledContent("Profile", value: profile.name)
                    LabeledContent("App ID", value: profile.appIdentifier ?? "Wildcard")
                    LabeledContent("Profile expires", value: expiryText(for: profile))
                    LabeledContent("Devices",
                                   value: profile.deviceCount > 0 ? "\(profile.deviceCount) registered" : "Not device-limited")
                }

            } header: {
                Text("Signing certificate (optional)")
            } footer: {
                Text("Only needed for builds that don't arrive already signed. Your .p12 and .mobileprovision stay on this iPhone — nothing is uploaded, and no other signing app is needed. How long it lasts is Apple's decision, not SideDeck's: about 7 days on a free Apple ID, a year on a paid developer or enterprise account.")
            }

            Section {
                Button {
                    picking = .certificate
                } label: {
                    Label("Import .p12 certificate", systemImage: "key.horizontal")
                }

                SecureField("Certificate password", text: $password)
                    .textContentType(.password)

                Button {
                    picking = .profile
                } label: {
                    Label("Import .mobileprovision", systemImage: "doc.badge.gearshape")
                }

                Button {
                    Haptics.tap()
                    showGuide = true
                } label: {
                    Label("How do I get these files?", systemImage: "questionmark.circle")
                }

                if signing.hasCertificate || signing.profile != nil {
                    Button(role: .destructive) {
                        signing.removeAll()
                        password = ""
                        report("Certificate removed.", error: false)
                    } label: {
                        Label("Remove certificate", systemImage: "trash")
                    }
                }

                if let status {
                    Text(status)
                        .font(.footnote)
                        .foregroundStyle(statusIsError ? .red : .secondary)
                }
            } header: {
                Text("Certificate files")
            } footer: {
                Text("Type the .p12 password first (leave it empty if the file has none), then import the certificate. A wildcard App ID (TEAMID.*) signs any app; a locked App ID can only sign its own bundle, and SideDeck renames the app to match when it has to. Not sure where the files come from? Tap “How do I get these files?”.")
            }

            Section {
                HStack {
                    Text("Trust")
                    Spacer()
                    trustBadge
                }

                Button {
                    Task {
                        do {
                            try await local.openTrustProfile()
                            report("Safari is downloading the profile. Install it, then enable it under Settings ▸ General ▸ About ▸ Certificate Trust Settings.", error: false)
                        } catch {
                            report(error.localizedDescription, error: true)
                        }
                    }
                } label: {
                    Label("Install trust profile", systemImage: "checkmark.shield")
                }

                Button {
                    Task {
                        await local.testTrust()
                        switch local.trust {
                        case .trusted:
                            report("Local install is ready: this iPhone trusts SideDeck's installer.", error: false)
                        case .untrusted(let reason):
                            report(reason, error: true)
                        default:
                            break
                        }
                    }
                } label: {
                    Label("Test local install", systemImage: "bolt.horizontal.circle")
                }
            } header: {
                Text("Local install")
            } footer: {
                Text("iOS only installs from an HTTPS address it trusts, so SideDeck runs a tiny HTTPS server on this iPhone. Install the trust profile once, turn it on under Settings ▸ General ▸ About ▸ Certificate Trust Settings, then tap Test local install. The certificate only covers sidedeck.backloop.dev, which resolves to this iPhone.")
            }
        }
        .navigationTitle("Signing")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showGuide) {
            SigningTutorialView()
        }
        .sheet(item: $picking) { kind in
            DocumentPicker(types: kind == .certificate ? [.signingCertificate, .data]
                                                      : [.mobileProvision, .data]) { url in
                picking = nil
                switch kind {
                case .certificate:
                    importCertificate(url)
                case .profile:
                    importProfile(url)
                }
            }
        }
    }

    // MARK: Rows

    private var trustBadge: some View {
        Group {
            switch local.trust {
            case .unknown:
                Label("Not tested", systemImage: "questionmark.circle")
                    .foregroundStyle(.secondary)
            case .checking:
                HStack(spacing: 6) {
                    ProgressView()
                    Text("Testing…")
                }
                .foregroundStyle(.secondary)
            case .trusted:
                Label("Ready", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
            case .untrusted:
                Label("Needs setup", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            }
        }
        .font(.subheadline)
    }

    // MARK: Actions

    private func importCertificate(_ url: URL) {
        // A .p12 exported without a password is legal, so an empty field is
        // tried as an empty password rather than refused.
        do {
            try signing.importCertificate(from: url, password: password)
            store.setInstallTarget(.sideDeck)
            signing.discardIncoming()
            report("Certificate imported. SideDeck will sign and install apps itself.", error: false)
        } catch {
            report(error.localizedDescription, error: true)
        }
    }

    private func importProfile(_ url: URL) {
        do {
            try signing.importProfile(from: url)
            report("Provisioning profile imported.", error: false)
        } catch {
            report(error.localizedDescription, error: true)
        }
    }

    private func report(_ text: String, error: Bool) {
        status = text
        statusIsError = error
    }

    private func expiryText(for profile: ProvisioningProfile) -> String {
        guard let date = profile.expiration else { return "No expiry" }
        let formatted = date.formatted(date: .abbreviated, time: .omitted)
        guard let days = profile.daysRemaining else { return formatted }
        return "\(formatted) · \(days) days left"
    }
}

#Preview {
    NavigationStack {
        SigningView()
            .environmentObject(SigningStore())
            .environmentObject(StoreModel())
            .environmentObject(LocalInstallService())
    }
}
