import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: StoreModel
    @EnvironmentObject private var installer: InstallController
    @EnvironmentObject private var updates: UpdateChecker
    @EnvironmentObject private var local: LocalInstallService
    @EnvironmentObject private var signing: SigningStore
    @State private var tab: Tab = .browse
    @State private var showRecommendation = false
    @State private var showSetupGuide = false
    @State private var showSigning = false

    enum Tab: Hashable {
        case browse, launcher, sources, settings
    }

    var body: some View {
        TabView(selection: $tab) {
            BrowseView()
                .tabItem { Label("Browse", systemImage: "square.grid.2x2.fill") }
                .tag(Tab.browse)

            LauncherView()
                .tabItem { Label("Launcher", systemImage: "bolt.fill") }
                .tag(Tab.launcher)

            SourcesView()
                .tabItem { Label("Sources", systemImage: "antenna.radiowaves.left.and.right") }
                .tag(Tab.sources)

            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                .badge(updates.availableUpdate == nil ? 0 : 1)
                .tag(Tab.settings)
        }
        .tint(Theme.accent)
        .task {
            if !store.hasSeenEngineRecommendation {
                showRecommendation = true
            } else if !store.hasSeenSetupGuide {
                // Installs from before this guide existed get it on the next launch.
                showSetupGuide = true
            }
            await updates.checkIfNeeded()
        }
        .fullScreenCover(isPresented: $showRecommendation) {
            EngineRecommendationView { showRecommendation = false }
                .environmentObject(store)
        }
        .onChange(of: showRecommendation) { showing in
            // The walkthrough is unmissable: it opens by itself the first time
            // the app is set up, right after the engine screen closes.
            if !showing, !store.hasSeenSetupGuide {
                showSetupGuide = true
            }
        }
        .sheet(isPresented: $showSetupGuide) {
            SigningTutorialView()
                .onDisappear { store.markSetupGuideSeen() }
        }
        .onChange(of: updates.availableUpdate) { info in
            guard let info, store.autoUpdateWithKSign,
                  store.autoUpdateOfferedVersion != info.version else { return }
            if installer.autoUpdate(info, target: store.installTarget) {
                store.markAutoUpdateOffered(info.version)
            }
        }
        .overlay {
            if local.isActive {
                LocalInstallCard(local: local)
            } else if let label = installer.busyLabel {
                VStack(spacing: 12) {
                    ProgressView()
                    Text(label)
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                }
                .padding(22)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(40)
            }
        }
        .sheet(item: $installer.share) { file in
            ShareSheet(url: file.url) { installer.finishShare() }
        }
        .sheet(isPresented: $showSigning) {
            NavigationStack {
                SigningView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showSigning = false }
                        }
                    }
            }
        }
        .onOpenURL { url in
            let ext = url.pathExtension.lowercased()
            guard ext == "p12" || ext == "pfx" || ext == "mobileprovision" else { return }
            signing.accept(url)
            showSigning = true
        }
        .alert("SideDeck", isPresented: alertBinding) {
            Button("OK", role: .cancel) {
                installer.message = nil
                store.lastError = nil
            }
        } message: {
            Text(alertText)
        }
    }

    /// One alert for both the store and the installer, so the two never fight
    /// over the same presentation slot.
    private var alertBinding: Binding<Bool> {
        Binding(
            get: { installer.message != nil || store.lastError != nil },
            set: { presented in
                if !presented {
                    installer.message = nil
                    store.lastError = nil
                }
            }
        )
    }

    private var alertText: String {
        installer.message ?? store.lastError ?? ""
    }
}

/// The install screen. iOS downloads the IPA while this is up, so the app has
/// to stay in the foreground until the system prompt appears.
private struct LocalInstallCard: View {
    @ObservedObject var local: LocalInstallService

    var body: some View {
        VStack(spacing: 12) {
            switch local.phase {
            case .failed:
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.largeTitle)
                    .foregroundStyle(.orange)
            default:
                ProgressView()
                    .scaleEffect(1.2)
            }

            if let name = local.appName {
                Text(name)
                    .font(.headline)
                    .multilineTextAlignment(.center)
            }

            Text(title)
                .font(.subheadline)
                .multilineTextAlignment(.center)

            Text(detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if case .waiting = local.phase, local.safariURL != nil {
                Button("Open in Safari instead") {
                    Task { await local.openInSafariFallback() }
                }
                .font(.footnote)
            }

            Button("Done") {
                local.finish()
            }
            .buttonStyle(.bordered)
            .padding(.top, 2)
        }
        .padding(24)
        .frame(maxWidth: 320)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(30)
    }

    private var title: String {
        switch local.phase {
        case .idle: return ""
        case .preparing(let text): return text
        case .waiting: return "iOS is installing"
        case .failed: return "Install didn't start"
        }
    }

    private var detail: String {
        switch local.phase {
        case .idle:
            return ""
        case .preparing:
            return "Keep SideDeck open."
        case .waiting:
            if local.isSelfUpdate {
                return "SideDeck signs and installs the update itself, then closes and reopens. Keep it open until then."
            }
            return "Keep SideDeck open. If nothing appears, tap “Open in Safari instead”. Tap Done only once the install has finished."
        case .failed(let message):
            return message
        }
    }
}

#Preview {
    RootView()
        .environmentObject(StoreModel())
        .environmentObject(InstallController(signing: SigningStore(), local: LocalInstallService()))
        .environmentObject(UpdateChecker())
        .environmentObject(LocalInstallService())
}
