import SwiftUI
import UIKit

@main
struct WobbleBoatApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var coordinator = AppCoordinator()

    var body: some Scene {
        WindowGroup {
            Group {
                if coordinator.formFactor == .iPad {
                    IPadRiverView(coordinator: coordinator)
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
