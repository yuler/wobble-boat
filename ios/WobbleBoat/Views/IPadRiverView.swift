import SwiftUI
import WobbleBoatCore

struct IPadRiverView: View {
    @Bindable var coordinator: AppCoordinator
    @State private var holdingTopSteer = false
    @State private var holdingBottomSteer = false

    var body: some View {
        ZStack {
            RiverCanvasView(
                snapshot: coordinator.snapshot,
                displayMode: coordinator.riverDisplayMode
            )

            // Fallback steer edges (ONLY when no steer controller is connected)
            if coordinator.snapshot.needsSteerFallback && coordinator.snapshot.phase == .sailing && !coordinator.isDualIPadLobbyVisible {
                fallbackSteerOverlay
            }

            // Fallback wind puff button (ONLY when no wind controller is connected)
            if coordinator.snapshot.needsWindFallback && coordinator.snapshot.phase == .sailing && !coordinator.isDualIPadLobbyVisible {
                VStack {
                    Spacer()
                    fallbackWindButton
                        .padding(.bottom, 26)
                }
            }

            // Top HUD bar (minimal, unobtrusive)
            VStack {
                topStatusBar
                    .padding(.top, 14)
                    .padding(.horizontal, 20)
                Spacer()
            }

            // Dual-iPad initial pairing overlay ("我在左边")
            if coordinator.isDualIPadLobbyVisible {
                dualIPadLobbyOverlay
            }

            // Pause overlay when host iPad was locked / backgrounded
            if coordinator.snapshot.isPaused {
                pausedOverlay
            }

            // Shore arrival "再来" overlay on BOTH iPads
            if coordinator.snapshot.phase == .arrived {
                shoreOverlay
            }
        }
        .statusBarHidden(true)
    }

    // MARK: - Top Status

    private var topStatusBar: some View {
        HStack(spacing: 12) {
            // Mode badge
            HStack(spacing: 6) {
                Image(systemName: coordinator.riverDisplayMode == .singleFull ? "ipad.landscape" : "rectangle.split.2x1")
                Text(modeLabel)
                    .font(.subheadline.weight(.semibold))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.ultraThinMaterial, in: Capsule())

            // Gate stars
            HStack(spacing: 6) {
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

            // Connected devices indicator
            HStack(spacing: 8) {
                Label("\(coordinator.connectedPeerCount)", systemImage: "antenna.radiowaves.left.and.right")
                    .font(.subheadline.weight(.semibold))
                if !coordinator.snapshot.needsSteerFallback {
                    Image(systemName: "steeringwheel")
                        .foregroundStyle(.green)
                }
                if !coordinator.snapshot.needsWindFallback {
                    Image(systemName: "wind")
                        .foregroundStyle(.cyan)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(.ultraThinMaterial, in: Capsule())
        }
    }

    private var modeLabel: String {
        switch coordinator.riverDisplayMode {
        case .singleFull: return "单屏整条河"
        case .dualLeft: return "左屏主机"
        case .dualRight: return "右屏"
        }
    }

    // MARK: - Fallback Controls

    private var fallbackSteerOverlay: some View {
        HStack {
            // Left edge: hold to steer toward top bank
            steerEdgeButton(systemName: "arrow.up.circle.fill", isHolding: $holdingTopSteer, value: -0.85)
            Spacer()
            // Right edge: hold to steer toward bottom bank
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
                    .font(.system(size: 30, weight: .bold))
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
            .animation(.spring(response: 0.28, dampingFraction: 0.6), value: gauge.isReady)
            .animation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true), value: isWaiting)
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
        VStack(spacing: 20) {
            Spacer()
            VStack(spacing: 16) {
                HStack(spacing: 10) {
                    ForEach(0..<3, id: \.self) { index in
                        Image(systemName: index < coordinator.snapshot.gatesPassed ? "star.fill" : "star")
                            .font(.system(size: 40))
                            .foregroundStyle(index < coordinator.snapshot.gatesPassed ? .yellow : .white.opacity(0.5))
                    }
                }
                Text("到岸啦！")
                    .font(.system(size: 44, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)

                Button {
                    coordinator.requestReplay()
                } label: {
                    Label("再来", systemImage: "arrow.clockwise.circle.fill")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 52)
                        .padding(.vertical, 20)
                        .background(Color.orange.gradient, in: Capsule())
                        .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 40)
            .padding(.vertical, 28)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 34))
            .padding(.bottom, 34)
        }
    }
}
