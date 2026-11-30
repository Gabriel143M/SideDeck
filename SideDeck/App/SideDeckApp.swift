import SwiftUI

@main
struct SideDeckApp: App {
    @StateObject private var store = StoreModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .task { await store.bootstrap() }
        }
    }
}
