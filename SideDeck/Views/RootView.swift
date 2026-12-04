import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: StoreModel
    @EnvironmentObject private var installer: InstallController
    @EnvironmentObject private var updates: UpdateChecker
    @EnvironmentObject private var local: LocalInstallService
    @EnvironmentObject private var signing: SigningStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab: Tab = .browse
    @State private var showSigning = false
    @State private var showCertificateNotice = false
    @State private var showUpdatePrompt = false
    /// An update arrived while the first-launch alert was up; it waits its turn.
    @State private var pendingUpdatePrompt = false

    enum Tab: Hashable {
        case browse, store, sources, settings
    }

    var body: some View {
        TabView(selection: $tab) {
            BrowseView()
                .tabItem { Label("Browse", systemImage: "square.grid.2x2.fill") }
                .tag(Tab.browse)

            AppStoreView()
                .tabItem { Label("App Store", systemImage: "app.badge") }
                .tag(Tab.store)

            SourcesView()
                .tabItem { Label("Sources", systemImage: "antenna.radiowaves.left.and.right") }
                .tag(Tab.sources)

            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                .badge(updates.availableUpdate == nil ? 0 : 1)
                .tag(Tab.settings)
        }
        .tint(Theme.accent)
        .alert("Certificate may not work", isPresented: $showCertificateNotice) {
            Button("Open Settings") {
                tab = .settings
                showPendingUpdateIfNeeded()
            }
            Button("OK", role: .cancel) {
                showPendingUpdateIfNeeded()
            }
        } message: {
            Text("A build that isn't already signed needs your own certificate. Settings explains how to get it out of kSign.")
        }
        .task {
            // One notice on first launch, and nothing else: no tour, no guide.
            if !store.hasSeenCertificateNotice {
                store.markCertificateNoticeSeen()
                showCertificateNotice = true
            }
            await updates.checkIfNeeded()
        }
        .onChange(of: scenePhase) { phase in
            // A release published while SideDeck was in the background is
            // picked up when the app comes back, not only on the next launch.
            guard phase == .active else { return }
            Task { await updates.checkIfNeeded() }
        }
        .onChange(of: updates.availableUpdate) { info in
            guard let info, store.autoUpdateOfferedVersion != info.version else { return }
            // A normal app updates itself in place when it can. When it can't
            // — no certificate yet, or silent updates switched off — the
            // update screen asks, and one tap still installs it here.
            if store.autoUpdateWithKSign, installer.autoUpdate(info) {
                store.markAutoUpdateOffered(info.version)
            } else {
                requestUpdatePrompt()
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
        .sheet(isPresented: $showUpdatePrompt) {
            if let info = updates.availableUpdate {
                UpdateSheet(info: info)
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

    /// The first-launch certificate alert owns the screen at that moment, so
    /// the update screen is held back until it has been dismissed.
    private func requestUpdatePrompt() {
        if showCertificateNotice {
            pendingUpdatePrompt = true
        } else {
            showUpdatePrompt = true
        }
    }

    private func showPendingUpdateIfNeeded() {
        guard pendingUpdatePrompt else { return }
        pendingUpdatePrompt = false
        Task {
            // Let the alert finish dismissing before the sheet slides up.
            try? await Task.sleep(nanoseconds: 400_000_000)
            showUpdatePrompt = true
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
    RootViewPreview()
}

private struct RootViewPreview: View {
    @StateObject private var installed: InstalledApps
    @StateObject private var signing: SigningStore
    @StateObject private var local: LocalInstallService
    @StateObject private var installer: InstallController

    init() {
        let installed = InstalledApps()
        let signing = SigningStore()
        let local = LocalInstallService()
        _installed = StateObject(wrappedValue: installed)
        _signing = StateObject(wrappedValue: signing)
        _local = StateObject(wrappedValue: local)
        _installer = StateObject(wrappedValue: InstallController(signing: signing,
                                                               local: local,
                                                               installed: installed))
    }

    var body: some View {
        RootView()
            .environmentObject(StoreModel())
            .environmentObject(signing)
            .environmentObject(local)
            .environmentObject(installer)
            .environmentObject(installed)
            .environmentObject(UpdateChecker())
    }
}
