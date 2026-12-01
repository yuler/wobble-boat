import SwiftUI
import UIKit

@main
struct TilePlayApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var coordinator = AppCoordinator()

    var body: some Scene {
        WindowGroup {
            Group {
                if coordinator.formFactor == .iPad {
                    IPadRootView(coordinator: coordinator)
                } else {
                    IPhoneControllerView(coordinator: coordinator)
                }
            }
            .onAppear {
                UIApplication.shared.isIdleTimerDisabled = true
            }
            .onChange(of: scenePhase) { _, newPhase in
                coordinator.handleScenePhaseChange(newPhase)
            }
        }
    }
}
