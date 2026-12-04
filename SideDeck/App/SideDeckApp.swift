import SwiftUI

@main
struct SideDeckApp: App {
    @StateObject private var store: StoreModel
    @StateObject private var signing: SigningStore
    @StateObject private var local: LocalInstallService
    @StateObject private var installed: InstalledApps
    @StateObject private var installer: InstallController
    @StateObject private var updates = UpdateChecker()

    init() {
        let store = StoreModel()
        let signing = SigningStore()
        let local = LocalInstallService()
        let installed = InstalledApps()
        _store = StateObject(wrappedValue: store)
        _signing = StateObject(wrappedValue: signing)
        _local = StateObject(wrappedValue: local)
        _installed = StateObject(wrappedValue: installed)
        _installer = StateObject(wrappedValue: InstallController(signing: signing,
                                                               local: local,
                                                               installed: installed))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(signing)
                .environmentObject(local)
                .environmentObject(installer)
                .environmentObject(installed)
                .environmentObject(updates)
                .task { await store.bootstrap() }
        }
    }
}
