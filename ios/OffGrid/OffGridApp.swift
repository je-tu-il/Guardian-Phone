import SwiftUI

@main
struct OffGridApp: App {
    @Environment(\.scenePhase) private var phase
    @State private var store = Store.shared

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environment(store)
                .onChange(of: phase, initial: true) { _, now in
                    guard now == .active else { return }
                    store.settle()
                    store.applyShield()
                    Task { await store.readSleep() }
                    Task { await store.sync() }
                }
                .onOpenURL { store.receive($0.absoluteString) }
        }
    }
}
