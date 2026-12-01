import SwiftUI

@main
struct SideDeckApp: App {
    @StateObject private var store = StoreModel()
    @StateObject private var installer = InstallController()
    @StateObject private var updates = UpdateChecker()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(installer)
                .environmentObject(updates)
                .task { await store.bootstrap() }
        }
    }
}
