import SwiftUI
import TilePlayCore

/// Top-level iPad router switching cleanly between the TilePlay Game Hub and the active game.
struct IPadRootView: View {
    @Bindable var coordinator: AppCoordinator

    var body: some View {
        Group {
            switch coordinator.activeGame {
            case .none:
                IPadGameHubView(coordinator: coordinator)
            case .wobbleBoat:
                WobbleBoatIPadView(coordinator: coordinator)
            }
        }
        .statusBarHidden(true)
        .animation(.easeInOut(duration: 0.25), value: coordinator.activeGame)
    }
}
