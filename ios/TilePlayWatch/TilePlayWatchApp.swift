import SwiftUI

@main
struct TilePlayWatchApp: App {
    @State private var coordinator = WatchSessionCoordinator()

    var body: some Scene {
        WindowGroup {
            WatchControllerView(coordinator: coordinator)
                .onAppear {
                    coordinator.activate()
                }
                .onDisappear {
                    coordinator.deactivate()
                }
        }
    }
}
