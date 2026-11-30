import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: StoreModel
    @State private var tab: Tab = .browse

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
                .tag(Tab.settings)
        }
        .tint(Theme.accent)
        .alert("SideDeck", isPresented: Binding(
            get: { store.lastError != nil },
            set: { if !$0 { store.lastError = nil } }
        )) {
            Button("OK", role: .cancel) { store.lastError = nil }
        } message: {
            Text(store.lastError ?? "")
        }
    }
}

#Preview {
    RootView()
        .environmentObject(StoreModel())
}
