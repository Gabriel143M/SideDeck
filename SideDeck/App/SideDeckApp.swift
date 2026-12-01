import SwiftUI

@main
struct SideDeckApp: App {
    @StateObject private var store = StoreModel()
    @StateObject private var installer = InstallController()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(installer)
                .task { await store.bootstrap() }
        }
    }
}
