import SwiftUI
import WobbleBoatCore

struct IPhoneControllerView: View {
    @Bindable var coordinator: AppCoordinator

    var body: some View {
        Group {
            switch coordinator.localControllerRole {
            case .unassigned:
                rolePickerView
            case .steer:
                steerControllerView
            case .wind:
                windControllerView
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: coordinator.localControllerRole)
    }

    // MARK: - Role Picker

    private var rolePickerView: some View {
        VStack(spacing: 24) {
            VStack(spacing: 8) {
                Text("摇摇船")
                    .font(.system(size: 38, weight: .heavy, design: .rounded))
                HStack(spacing: 6) {
                    Circle()
                        .fill(coordinator.connectedPeerCount > 0 ? Color.green : Color.orange)
                        .frame(width: 10, height: 10)
                    Text(coordinator.connectedPeerCount > 0 ? "已连上平板" : "正在找旁边的 iPad…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 24)

            Button {
                coordinator.selectControllerRole(.steer)
            } label: {
                roleCard(
                    title: "我管方向",
                    subtitle: "左右倾斜控制船头",
                    systemImage: "steeringwheel",
                    gradient: [Color.orange, Color.yellow]
                )
            }
            .buttonStyle(.plain)

            Button {
                coordinator.selectControllerRole(.wind)
            } label: {
                roleCard(
                    title: "我出风",
                    subtitle: "风鼓满了就摇一下",
                    systemImage: "wind",
                    gradient: [Color.cyan, Color.blue]
                )
            }
            .buttonStyle(.plain)

            Spacer()
        }
        .padding(.horizontal, 24)
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
    }

    private func roleCard(title: String, subtitle: String, systemImage: String, gradient: [Color]) -> some View {
        HStack(spacing: 20) {
            Image(systemName: systemImage)
                .font(.system(size: 46, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 74, height: 74)
                .background(.white.opacity(0.22), in: Circle())

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.92))
            }
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(colors: gradient, startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 28)
        )
        .shadow(color: gradient.first?.opacity(0.35) ?? .clear, radius: 12, y: 6)
    }

    // MARK: - Steer Controller

    private var steerControllerView: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 1.0, green: 0.94, blue: 0.78), Color(red: 0.98, green: 0.84, blue: 0.56)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 24) {
                // Top bar with subtle role switch
                HStack {
                    Label("方向", systemImage: "steeringwheel")
                        .font(.headline)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())

                    Spacer()

                    Button("换我出风") {
                        coordinator.selectControllerRole(.wind)
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                Spacer()

                // Kid's smiley head tilting live with phone
                ControllerSmileyBadge(
                    tiltAngle: coordinator.localSteerTilt * 0.55,
                    tint: Color(red: 1.0, green: 0.85, blue: 0.32),
                    excited: coordinator.snapshot.isWaitingAtGate
                )

                // Boat bow direction indicator
                VStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .stroke(Color.orange.opacity(0.28), lineWidth: 14)
                            .frame(width: 190, height: 190)

                        // Glowing ring when waiting at gate
                        if coordinator.snapshot.isWaitingAtGate {
                            Circle()
                                .stroke(Color.yellow, lineWidth: 8)
                                .frame(width: 210, height: 210)
                                .shadow(color: .yellow, radius: 12)
                        }

                        // Boat bow arrow pointing right (0 rad) and rotating with heading
                        Image(systemName: "location.north.fill")
                            .font(.system(size: 82))
                            .foregroundStyle(Color.orange.gradient)
                            .rotationEffect(.radians(.pi / 2 + coordinator.snapshot.boatHeading))
                    }

                    Text(coordinator.snapshot.isWaitingAtGate ? "门亮啦！稳住等风！" : "放平朝前，倾斜转向")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(Color.brown)
                }

                Spacer()

                #if targetEnvironment(simulator)
                simulatorSteerBar
                #endif
            }
        }
    }

    // MARK: - Wind Controller

    private var windControllerView: some View {
        let gauge = coordinator.localWindGauge
        let isWaiting = coordinator.snapshot.isWaitingAtGate
        let isArrived = coordinator.snapshot.phase == .arrived

        return ZStack {
            LinearGradient(
                colors: [Color(red: 0.72, green: 0.93, blue: 1.0), Color(red: 0.45, green: 0.82, blue: 0.98)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 20) {
                HStack {
                    Label("出风", systemImage: "wind")
                        .font(.headline)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())

                    Spacer()

                    Button("换我管方向") {
                        coordinator.selectControllerRole(.steer)
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                ControllerSmileyBadge(
                    tiltAngle: 0,
                    tint: Color(red: 1.0, green: 0.90, blue: 0.44),
                    excited: isWaiting || isArrived
                )

                Spacer()

                // Big puffing wind cloud
                WindPuffView(
                    charge: gauge.charge,
                    isWaitingAtGate: isWaiting,
                    wiggleTick: coordinator.localWindWiggleTick,
                    burstTick: coordinator.localWindBurstTick
                )

                Text(windPromptText(isReady: gauge.isReady, isWaiting: isWaiting, isArrived: isArrived))
                    .font(.title2.weight(.heavy))
                    .foregroundStyle(.white)
                    .shadow(color: .blue.opacity(0.25), radius: 4)

                Spacer()

                #if targetEnvironment(simulator)
                Button {
                    coordinator.sendWindShake()
                } label: {
                    Label("模拟摇一下", systemImage: "iphone.radiowaves.left.and.right")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 12)
                        .background(Color.blue.opacity(0.75), in: Capsule())
                }
                .padding(.bottom, 16)
                #endif
            }
        }
    }

    private func windPromptText(isReady: Bool, isWaiting: Bool, isArrived: Bool) -> String {
        if isArrived { return "摇一下，再来一局！" }
        if isWaiting && isReady { return "门亮啦！快摇一下！" }
        if isReady { return "风鼓满啦，摇一下！" }
        return "正在鼓风…"
    }

    #if targetEnvironment(simulator)
    private var simulatorSteerBar: some View {
        VStack(spacing: 6) {
            Text("模拟器转向调试")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Slider(
                value: Binding(
                    get: { coordinator.localSteerTilt },
                    set: { coordinator.sendSteerInput($0) }
                ),
                in: -1...1
            )
            .padding(.horizontal, 28)
        }
        .padding(.bottom, 18)
    }
    #endif
}

// MARK: - Supporting Controller Subviews

private struct ControllerSmileyBadge: View {
    let tiltAngle: Double
    let tint: Color
    let excited: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(tint)
                .frame(width: 96, height: 96)
                .overlay(Circle().stroke(.white, lineWidth: 4))
                .shadow(color: .black.opacity(0.12), radius: 8, y: 4)

            VStack(spacing: 10) {
                HStack(spacing: 20) {
                    Circle().fill(Color.brown).frame(width: 11, height: 12)
                    Circle().fill(Color.brown).frame(width: 11, height: 12)
                }
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: 30, y: 0), control: CGPoint(x: 15, y: excited ? 20 : 13))
                }
                .stroke(Color.brown, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .frame(width: 30, height: 16)
            }
        }
        .rotationEffect(.radians(tiltAngle))
        .scaleEffect(excited ? 1.07 : 1.0)
        .animation(.spring(response: 0.25, dampingFraction: 0.65), value: excited)
    }
}

private struct WindPuffView: View {
    let charge: Double
    let isWaitingAtGate: Bool
    let wiggleTick: Int
    let burstTick: Int

    @State private var wiggleOffset: CGFloat = 0
    @State private var burstScale: CGFloat = 1.0
    @State private var burstOpacity: Double = 0.0

    var body: some View {
        let clamped = max(0.15, min(1.0, charge))
        ZStack {
            // Burst shockwave when a full gust fires
            Circle()
                .stroke(Color.white.opacity(burstOpacity), lineWidth: 12)
                .frame(width: 240, height: 240)
                .scaleEffect(burstScale)

            // Main puffing wind cloud
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.92))
                    .frame(width: 190, height: 190)
                    .shadow(color: isWaitingAtGate ? .yellow.opacity(0.7) : .white.opacity(0.6), radius: isWaitingAtGate ? 24 : 12)

                Image(systemName: "wind")
                    .font(.system(size: 84, weight: .bold))
                    .foregroundStyle(Color.cyan.gradient)
            }
            .scaleEffect(0.45 + clamped * 0.62)
            .offset(x: wiggleOffset)
            .animation(.spring(response: 0.28, dampingFraction: 0.65), value: clamped)
            .modifier(WaitingPulseModifier(active: isWaitingAtGate && charge >= 0.99))
        }
        .frame(height: 250)
        .onChange(of: wiggleTick) { _, _ in
            withAnimation(.easeInOut(duration: 0.07)) { wiggleOffset = -14 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) {
                withAnimation(.easeInOut(duration: 0.07)) { wiggleOffset = 14 }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                withAnimation(.spring(response: 0.18, dampingFraction: 0.5)) { wiggleOffset = 0 }
            }
        }
        .onChange(of: burstTick) { _, _ in
            burstScale = 0.75
            burstOpacity = 0.95
            withAnimation(.easeOut(duration: 0.42)) {
                burstScale = 1.65
                burstOpacity = 0.0
            }
        }
    }
}

private struct WaitingPulseModifier: ViewModifier {
    let active: Bool
    @State private var pulse = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(active && pulse ? 1.08 : 1.0)
            .onAppear {
                if active { startPulse() }
            }
            .onChange(of: active) { _, nowActive in
                if nowActive {
                    startPulse()
                } else {
                    pulse = false
                }
            }
    }

    private func startPulse() {
        withAnimation(.easeInOut(duration: 0.45).repeatForever(autoreverses: true)) {
            pulse = true
        }
    }
}
