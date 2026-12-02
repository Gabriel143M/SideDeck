import SwiftUI

@main
struct SideDeckApp: App {
    @StateObject private var store: StoreModel
    @StateObject private var signing: SigningStore
    @StateObject private var local: LocalInstallService
    @StateObject private var installer: InstallController
    @StateObject private var updates = UpdateChecker()

    init() {
        let store = StoreModel()
        let signing = SigningStore()
        let local = LocalInstallService()
        _store = StateObject(wrappedValue: store)
        _signing = StateObject(wrappedValue: signing)
        _local = StateObject(wrappedValue: local)
        _installer = StateObject(wrappedValue: InstallController(signing: signing, local: local))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(signing)
                .environmentObject(local)
                .environmentObject(installer)
                .environmentObject(updates)
                .task { await store.bootstrap() }
        }
    }
}
