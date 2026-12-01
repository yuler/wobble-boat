import SwiftUI
import TilePlayCore

/// Wobble Boat gameplay view hosted inside TilePlay (拼屏玩) for 1 or 2 iPads.
/// Supports first-class iPad touch input (always toggleable + auto-shown when no external controller is active),
/// 1-tap Left/Right screen swap when dual-screen, and Back-to-Hub navigation.
struct WobbleBoatIPadView: View {
    @Bindable var coordinator: AppCoordinator
    @State private var holdingTopSteer = false
    @State private var holdingBottomSteer = false
    @State var showLevelPicker = false

    var body: some View {
        ZStack {
            RiverCanvasView(
                snapshot: coordinator.snapshot,
                screenSlot: coordinator.screenSlot
            )

            // First-class iPad steer edges (auto-shown when no steer controller, or toggled on anytime)
            if coordinator.showIPadSteerControls && coordinator.snapshot.phase == .sailing {
                iPadSteerOverlay
            }

            // First-class iPad wind button (auto-shown when no wind controller, or toggled on anytime)
            if coordinator.showIPadWindControls && coordinator.snapshot.phase == .sailing {
                VStack {
                    Spacer()
                    iPadWindButton
                        .padding(.bottom, 24)
                }
            }

            // Top HUD bar
            VStack {
                topStatusBar
                    .padding(.top, 14)
                    .padding(.horizontal, 18)
                Spacer()
            }

            // Device Connection Lobby overlay
            if coordinator.showConnectionLobby {
                connectionLobbyOverlay
            }

            // 10-Level Picker overlay
            if showLevelPicker {
                levelPickerOverlay
            }

            // Pause overlay when host iPad was locked / backgrounded
            if coordinator.snapshot.isPaused {
                pausedOverlay
            }

            // Shore arrival overlay on BOTH iPads
            if coordinator.snapshot.phase == .arrived {
                shoreOverlay
            }
        }
        .statusBarHidden(true)
    }

    // MARK: - Top Status

    private var topStatusBar: some View {
        let level = coordinator.snapshot.currentLevel
        return HStack(spacing: 10) {
            // Back to Game Hub
            Button {
                coordinator.returnToHub()
            } label: {
                Label("大厅", systemImage: "square.grid.2x2.fill")
                    .font(.subheadline.weight(.bold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(.ultraThinMaterial, in: Capsule())
            }
            .buttonStyle(.plain)

            // Level pill (tap to open 10-level picker)
            Button {
                showLevelPicker.toggle()
            } label: {
                HStack(spacing: 6) {
                    Text("\(level.icon) 第\(level.id)关 · \(level.name)")
                        .font(.subheadline.weight(.bold))
                    Text(level.difficultyStars)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(.ultraThinMaterial, in: Capsule())
            }
            .buttonStyle(.plain)

            // Theme quick cycle pill
            Menu {
                ForEach(RiverTheme.allCases) { theme in
                    Button {
                        coordinator.selectTheme(theme)
                    } label: {
                        Label(theme.displayName, systemImage: coordinator.snapshot.theme == theme ? "checkmark" : "paintpalette")
                    }
                }
            } label: {
                Label(coordinator.snapshot.theme.displayName, systemImage: "paintpalette.fill")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(.ultraThinMaterial, in: Capsule())
            }

            // Gate stars
            HStack(spacing: 5) {
                ForEach(coordinator.snapshot.gates) { gate in
                    Image(systemName: gate.status == .passed ? "star.fill" : "star")
                        .foregroundStyle(gate.status == .passed ? .yellow : .white.opacity(0.65))
                        .font(.title3)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.ultraThinMaterial, in: Capsule())

            Spacer()

            // Toggle iPad direct touch input
            Button {
                coordinator.forceShowIPadControls.toggle()
            } label: {
                Image(systemName: coordinator.forceShowIPadControls ? "hand.tap.fill" : "hand.tap")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(coordinator.forceShowIPadControls ? .orange : .primary)
                    .padding(9)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)

            // Swap Left/Right when dual-screen
            if coordinator.isDualScreen {
                Button {
                    coordinator.swapScreens()
                } label: {
                    Label("互换", systemImage: "arrow.left.arrow.right")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(.ultraThinMaterial, in: Capsule())
                }
                .buttonStyle(.plain)
            }

            // Mute toggle
            Button {
                coordinator.toggleMute()
            } label: {
                Image(systemName: coordinator.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.subheadline.weight(.bold))
                    .padding(9)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.plain)

            // Device Connection Lobby button
            Button {
                coordinator.showConnectionLobby = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                    Text("\(coordinator.screenSlot.label) · \(coordinator.connectedPeerCount)")
                        .font(.subheadline.weight(.semibold))
                    if coordinator.snapshot.isWatchSteering {
                        Image(systemName: "applewatch")
                            .foregroundStyle(.orange)
                    } else if !coordinator.snapshot.needsSteerFallback {
                        Image(systemName: "steeringwheel")
                            .foregroundStyle(.green)
                    }
                    if !coordinator.snapshot.needsWindFallback {
                        Image(systemName: "wind")
                            .foregroundStyle(.cyan)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(.ultraThinMaterial, in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    // Connection lobby and 10-level picker overlays live in WobbleBoatIPadOverlays.swift

    // MARK: - First-Class iPad Touch Controls

    private var iPadSteerOverlay: some View {
        HStack {
            steerEdgeButton(systemName: "arrow.up.circle.fill", isHolding: $holdingTopSteer, value: -0.85)
            Spacer()
            steerEdgeButton(systemName: "arrow.down.circle.fill", isHolding: $holdingBottomSteer, value: 0.85)
        }
        .padding(.horizontal, 14)
    }

    private func steerEdgeButton(systemName: String, isHolding: Binding<Bool>, value: Double) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24)
                .fill(isHolding.wrappedValue ? Color.white.opacity(0.35) : Color.white.opacity(0.14))
                .frame(width: 72, height: 180)
            Image(systemName: systemName)
                .font(.system(size: 36))
                .foregroundStyle(.white.opacity(0.9))
        }
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !isHolding.wrappedValue {
                        isHolding.wrappedValue = true
                        coordinator.setIPadSteerInput(value)
                    }
                }
                .onEnded { _ in
                    isHolding.wrappedValue = false
                    coordinator.setIPadSteerInput(0)
                }
        )
    }

    private var iPadWindButton: some View {
        let gauge = coordinator.fallbackWindGauge
        let isWaiting = coordinator.snapshot.isWaitingAtGate
        return Button {
            coordinator.triggerIPadWind()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "wind")
                    .font(.system(size: 28, weight: .bold))
                Text(isWaiting ? "拍一下出风！" : "拍一下出风")
                    .font(.title3.weight(.bold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 28)
            .padding(.vertical, 16)
            .background(
                Capsule()
                    .fill(gauge.isReady ? Color.cyan.gradient : Color.gray.opacity(0.55).gradient)
                    .shadow(color: isWaiting ? .yellow.opacity(0.8) : .black.opacity(0.2), radius: isWaiting ? 16 : 8)
            )
            .scaleEffect(gauge.isReady ? (isWaiting ? 1.08 : 1.0) : 0.90)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Paused Overlay

    private var pausedOverlay: some View {
        ZStack {
            Color.black.opacity(0.32).ignoresSafeArea()
            VStack(spacing: 12) {
                Image(systemName: "pause.circle.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(.white)
                Text("先歇一下")
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(.white)
            }
            .padding(32)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28))
        }
    }

    // MARK: - Shore Arrival Overlay

    private var shoreOverlay: some View {
        let lvl = coordinator.snapshot.currentLevel
        let isLast = coordinator.snapshot.levelIndex >= LevelCatalog.all.count - 1
        let nextLvl = LevelCatalog.level(at: isLast ? 0 : coordinator.snapshot.levelIndex + 1)

        return VStack(spacing: 20) {
            Spacer()
            VStack(spacing: 14) {
                HStack(spacing: 10) {
                    ForEach(0..<3, id: \.self) { index in
                        Image(systemName: index < coordinator.snapshot.gatesPassed ? "star.fill" : "star")
                            .font(.system(size: 38))
                            .foregroundStyle(index < coordinator.snapshot.gatesPassed ? .yellow : .white.opacity(0.5))
                    }
                }
                Text("\(lvl.icon) \(lvl.name) · 到岸啦！")
                    .font(.system(size: 36, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)

                HStack(spacing: 16) {
                    Button {
                        coordinator.returnToHub()
                    } label: {
                        Label("回大厅", systemImage: "square.grid.2x2")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 16)
                            .background(.white.opacity(0.86), in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        coordinator.requestReplay(nextLevel: false)
                    } label: {
                        Label("重玩", systemImage: "arrow.clockwise")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 16)
                            .background(.white.opacity(0.92), in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        coordinator.requestReplay(nextLevel: true)
                    } label: {
                        Label(isLast ? "从第1关再来" : "第\(nextLvl.id)关 \(nextLvl.icon)\(nextLvl.name)", systemImage: "arrow.right.circle.fill")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 28)
                            .padding(.vertical, 16)
                            .background(Color.orange.gradient, in: Capsule())
                            .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 36)
            .padding(.vertical, 26)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 34))
            .padding(.bottom, 30)
        }
    }
}
