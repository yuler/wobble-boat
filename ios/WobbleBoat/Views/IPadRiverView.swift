import SwiftUI
import WobbleBoatCore

struct IPadRiverView: View {
    @Bindable var coordinator: AppCoordinator
    @State private var holdingTopSteer = false
    @State private var holdingBottomSteer = false
    @State private var showLevelPicker = false

    var body: some View {
        ZStack {
            RiverCanvasView(
                snapshot: coordinator.snapshot,
                displayMode: coordinator.riverDisplayMode
            )

            // Fallback steer edges (ONLY when no steer phone/watch is connected)
            if coordinator.snapshot.needsSteerFallback && coordinator.snapshot.phase == .sailing && !coordinator.isDualIPadLobbyVisible {
                fallbackSteerOverlay
            }

            // Fallback wind puff button (ONLY when no co-pilot phone is connected)
            if coordinator.snapshot.needsWindFallback && coordinator.snapshot.phase == .sailing && !coordinator.isDualIPadLobbyVisible {
                VStack {
                    Spacer()
                    fallbackWindButton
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

            // Dual-iPad initial pairing overlay ("我在左边")
            if coordinator.isDualIPadLobbyVisible {
                dualIPadLobbyOverlay
            }

            // Device Connection Lobby sheet/overlay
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
                    Text("\(modeLabel) · \(coordinator.connectedPeerCount)")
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

    private var modeLabel: String {
        switch coordinator.riverDisplayMode {
        case .singleFull: return "单屏"
        case .dualLeft: return "左屏主机"
        case .dualRight: return "右屏"
        }
    }

    // MARK: - Device Connection Lobby

    private var connectionLobbyOverlay: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("📡 内网设备连接状态")
                            .font(.title.weight(.heavy))
                        Text("同一 Wi-Fi / 蓝牙下自动发现，无需配对码")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("开始启航") {
                        coordinator.showConnectionLobby = false
                    }
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Color.orange.gradient, in: Capsule())
                }

                HStack(spacing: 14) {
                    deviceStatusTile(
                        icon: "ipad.landscape",
                        title: "左屏主机",
                        detail: coordinator.riverDisplayMode == .dualRight ? "另一台平板" : "本机",
                        active: true,
                        tint: .green
                    )
                    deviceStatusTile(
                        icon: "ipad.landscape",
                        title: "右屏同步",
                        detail: coordinator.roster.hasRightIPad ? "已拼成双屏河" : "单屏整条河",
                        active: coordinator.roster.hasRightIPad,
                        tint: .green
                    )
                    deviceStatusTile(
                        icon: coordinator.snapshot.isWatchSteering ? "applewatch" : "steeringwheel",
                        title: coordinator.snapshot.isWatchSteering ? "Apple Watch 舵" : "轮舵手机",
                        detail: coordinator.snapshot.needsSteerFallback ? "平板边缘补位" : "已连接控向",
                        active: !coordinator.snapshot.needsSteerFallback,
                        tint: .orange
                    )
                    deviceStatusTile(
                        icon: "wind",
                        title: "副驾驶手机",
                        detail: coordinator.snapshot.windPeerIDs.isEmpty ? "平板拍风补位" : "\(coordinator.snapshot.windPeerIDs.count) 台出力气",
                        active: !coordinator.snapshot.windPeerIDs.isEmpty,
                        tint: .cyan
                    )
                }
            }
            .padding(28)
            .frame(maxWidth: 740)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28))
        }
    }

    private func deviceStatusTile(icon: String, title: String, detail: String, active: Bool, tint: Color) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 32))
                .foregroundStyle(active ? tint : .secondary)
            Text(title)
                .font(.headline)
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(active ? tint.opacity(0.14) : Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 18))
    }

    // MARK: - 10-Level Picker Overlay

    private var levelPickerOverlay: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
                .onTapGesture { showLevelPicker = false }
            VStack(spacing: 16) {
                HStack {
                    Text("🗺️ 选择关卡（难度递增）")
                        .font(.title2.weight(.heavy))
                    Spacer()
                    Button("关闭") { showLevelPicker = false }
                        .font(.headline)
                }

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 5), spacing: 12) {
                    ForEach(Array(LevelCatalog.all.enumerated()), id: \.offset) { idx, lvl in
                        Button {
                            coordinator.selectLevel(idx)
                            showLevelPicker = false
                        } label: {
                            VStack(spacing: 6) {
                                Text(lvl.icon)
                                    .font(.system(size: 28))
                                Text("\(lvl.id). \(lvl.name)")
                                    .font(.caption.weight(.bold))
                                    .lineLimit(1)
                                Text(lvl.difficultyStars)
                                    .font(.caption2)
                                    .foregroundStyle(.orange)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                idx == coordinator.snapshot.levelIndex ? Color.orange.opacity(0.25) : Color.secondary.opacity(0.1),
                                in: RoundedRectangle(cornerRadius: 16)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(idx == coordinator.snapshot.levelIndex ? Color.orange : .clear, lineWidth: 2)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(24)
            .frame(maxWidth: 740)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28))
        }
    }

    // MARK: - Fallback Controls

    private var fallbackSteerOverlay: some View {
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
                        coordinator.setFallbackSteerInput(value)
                    }
                }
                .onEnded { _ in
                    isHolding.wrappedValue = false
                    coordinator.setFallbackSteerInput(0)
                }
        )
    }

    private var fallbackWindButton: some View {
        let gauge = coordinator.fallbackWindGauge
        let isWaiting = coordinator.snapshot.isWaitingAtGate
        return Button {
            coordinator.triggerFallbackWind()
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

    // MARK: - Dual-iPad Lobby

    private var dualIPadLobbyOverlay: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
            VStack(spacing: 22) {
                Text("两台 iPad 已连上")
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(.white)
                Text("把两台横着并排摆好，点一下真正放在左边的那台")
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.9))

                Button {
                    coordinator.claimLeftIPad()
                } label: {
                    Label("我在左边", systemImage: "arrow.left.to.line.circle.fill")
                        .font(.system(size: 32, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 44)
                        .padding(.vertical, 22)
                        .background(Color.orange.gradient, in: Capsule())
                        .shadow(radius: 12)
                }
                .buttonStyle(.plain)
            }
            .padding(36)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 32))
        }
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
                        coordinator.requestReplay(nextLevel: false)
                    } label: {
                        Label("重玩", systemImage: "arrow.clockwise")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 28)
                            .padding(.vertical, 16)
                            .background(.white.opacity(0.92), in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        coordinator.requestReplay(nextLevel: true)
                    } label: {
                        Label(isLast ? "从第1关再来" : "第\(nextLvl.id)关 \(nextLvl.icon)\(nextLvl.name)", systemImage: "arrow.right.circle.fill")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 32)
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
