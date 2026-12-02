import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: StoreModel
    @EnvironmentObject private var installer: InstallController
    @EnvironmentObject private var updates: UpdateChecker
    @State private var tab: Tab = .browse
    @State private var showRecommendation = false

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
            }
            await updates.checkIfNeeded()
        }
        .fullScreenCover(isPresented: $showRecommendation) {
            EngineRecommendationView { showRecommendation = false }
                .environmentObject(store)
        }
        .onChange(of: updates.availableUpdate) { info in
            guard let info, store.autoUpdateWithKSign, store.installTarget == .kSign,
                  store.autoUpdateOfferedVersion != info.version else { return }
            if installer.autoUpdate(info, target: store.installTarget) {
                store.markAutoUpdateOffered(info.version)
            }
        }
        .overlay {
            if let label = installer.busyLabel {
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

#Preview {
    RootView()
        .environmentObject(StoreModel())
        .environmentObject(InstallController())
        .environmentObject(UpdateChecker())
}
