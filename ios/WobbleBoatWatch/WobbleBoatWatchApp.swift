import SwiftUI

@main
struct WobbleBoatWatchApp: App {
    @State private var coordinator = WatchSessionCoordinator()

    var body: some Scene {
        WindowGroup {
            WatchSteerView(coordinator: coordinator)
                .onAppear {
                    coordinator.activate()
                }
                .onDisappear {
                    coordinator.deactivate()
                }
        }
    }
}
