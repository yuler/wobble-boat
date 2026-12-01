import SwiftUI
import TilePlayCore

/// Host-driven universal iPhone controller for TilePlay (拼屏玩).
/// Dynamically renders role choices from the active `GameDescriptor` and adapts its gravity/shake UI.
struct IPhoneControllerView: View {
    @Bindable var coordinator: AppCoordinator
    @State private var shakeOffset: CGFloat = 0

    var body: some View {
        Group {
            switch coordinator.localControllerRoleID {
            case .none:
                rolePickerView
            case GameCatalog.wobbleBoatSteerRoleID:
                steerControllerView
            case GameCatalog.wobbleBoatWindRoleID:
                windControllerView
            default:
                rolePickerView
            }
        }
        .offset(x: shakeOffset)
        .onChange(of: coordinator.localRockShakeTick) { _, _ in
            performImpactShake()
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: coordinator.localControllerRoleID)
    }

    private func performImpactShake() {
        withAnimation(.easeInOut(duration: 0.06)) { shakeOffset = -14 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
            withAnimation(.easeInOut(duration: 0.06)) { shakeOffset = 14 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            withAnimation(.easeInOut(duration: 0.06)) { shakeOffset = -8 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            withAnimation(.spring(response: 0.18, dampingFraction: 0.5)) { shakeOffset = 0 }
        }
    }

    // MARK: - Dynamic Role Picker

    private var rolePickerView: some View {
        let game = coordinator.activeGameDescriptor
        return VStack(spacing: 22) {
            VStack(spacing: 8) {
                Text("🧩 拼屏玩 · 手柄")
                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                HStack(spacing: 6) {
                    Circle()
                        .fill(coordinator.connectedPeerCount > 0 ? Color.green : Color.orange)
                        .frame(width: 10, height: 10)
                    Text(connectionStatusText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Text("\(game.icon) 当前游戏：\(game.title)")
                    .font(.subheadline.weight(.bold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Color.blue.opacity(0.12), in: Capsule())
            }
            .padding(.top, 24)

            ForEach(game.roles) { role in
                Button {
                    coordinator.selectControllerRole(role.id)
                } label: {
                    roleCard(
                        title: "我当\(role.title)",
                        subtitle: role.subtitle,
                        systemImage: role.systemImage,
                        gradient: roleGradient(for: role.accentName)
                    )
                }
                .buttonStyle(.plain)
            }

            if coordinator.snapshot.isWatchSteering {
                Label("Apple Watch 正在重力控方向", systemImage: "applewatch")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.orange.opacity(0.18), in: Capsule())
            }

            Spacer()
        }
        .padding(.horizontal, 24)
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
    }

    private var connectionStatusText: String {
        if coordinator.connectedPeerCount == 0 {
            return "正在局域网找旁边的 iPad…"
        }
        if coordinator.activeGame == nil {
            return "已连上 iPad · 等待在大厅选游戏（可先选角色）"
        }
        return coordinator.isDualScreen ? "已连上双屏 iPad" : "已连上 iPad 主屏"
    }

    private func roleGradient(for accentName: String) -> [Color] {
        switch accentName {
        case "cyan": return [Color.cyan, Color.blue]
        default: return [Color.orange, Color.yellow]
        }
    }

    private func roleCard(title: String, subtitle: String, systemImage: String, gradient: [Color]) -> some View {
        HStack(spacing: 20) {
            Image(systemName: systemImage)
                .font(.system(size: 44, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 72, height: 72)
                .background(.white.opacity(0.22), in: Circle())

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.92))
            }
            Spacer()
        }
        .padding(22)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(colors: gradient, startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 28)
        )
        .shadow(color: gradient.first?.opacity(0.35) ?? .clear, radius: 12, y: 6)
    }

    // MARK: - Gravity Steer Controller

    private var steerControllerView: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 1.0, green: 0.94, blue: 0.78), Color(red: 0.98, green: 0.84, blue: 0.56)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 18) {
                HStack {
                    Label("轮舵手 · 重力感应", systemImage: "steeringwheel")
                        .font(.subheadline.weight(.bold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())

                    Spacer()

                    Button("归零校准") {
                        coordinator.recalibrateMotionZero()
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())

                    Button("换角色") {
                        coordinator.selectControllerRole(GameCatalog.wobbleBoatWindRoleID)
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)

                if !coordinator.localHapticBanner.isEmpty {
                    Text(coordinator.localHapticBanner)
                        .font(.subheadline.weight(.bold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.85), in: Capsule())
                }

                Spacer()

                ControllerSmileyBadge(
                    tiltAngle: coordinator.localGravityX * 0.55,
                    tint: Color(red: 1.0, green: 0.85, blue: 0.32),
                    excited: coordinator.snapshot.isWaitingAtGate
                )

                ShipHelmWheelView(
                    tilt: coordinator.localGravityX,
                    isGlowing: coordinator.snapshot.isWaitingAtGate
                )

                Text(coordinator.snapshot.isWaitingAtGate ? "门亮啦！稳住等风！" : "重力倾斜控方向 · 拿不平可点归零校准")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Color.brown)

                Spacer()

                #if targetEnvironment(simulator)
                simulatorSteerBar
                #endif
            }
        }
    }

    // MARK: - Co-Pilot Wind Controller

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

            VStack(spacing: 16) {
                HStack {
                    Label("副驾驶 · 体感出风", systemImage: "wind")
                        .font(.subheadline.weight(.bold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(.ultraThinMaterial, in: Capsule())

                    Spacer()

                    Button("换当轮舵手") {
                        coordinator.selectControllerRole(GameCatalog.wobbleBoatSteerRoleID)
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)

                HStack(spacing: 14) {
                    ControllerSmileyBadge(
                        tiltAngle: 0,
                        tint: Color(red: 1.0, green: 0.90, blue: 0.44),
                        excited: isWaiting || isArrived
                    )
                    .scaleEffect(0.75)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(coordinator.localHapticBanner.isEmpty ? "摇晃或连点踩船出力！" : coordinator.localHapticBanner)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(.white.opacity(0.35))
                                Capsule()
                                    .fill(LinearGradient(colors: [.yellow, .orange], startPoint: .leading, endPoint: .trailing))
                                    .frame(width: geo.size.width * CGFloat(gauge.tapPower))
                                    .animation(.spring(response: 0.2), value: gauge.tapPower)
                            }
                        }
                        .frame(height: 14)
                        Text("踩船力气 \(Int(gauge.tapPower * 100))%")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white.opacity(0.92))
                    }
                }
                .padding(.horizontal, 22)

                WindPuffView(
                    charge: gauge.charge,
                    isWaitingAtGate: isWaiting,
                    wiggleTick: coordinator.localWindWiggleTick,
                    burstTick: coordinator.localWindBurstTick
                )

                Button {
                    coordinator.sendControllerAction(isArrived ? .replay : .primaryTap)
                } label: {
                    HStack(spacing: 12) {
                        Text("🦶")
                            .font(.system(size: 34))
                        Text(isArrived ? "点一下 · 下一关！" : "连点踩船攒力气！")
                            .font(.title2.weight(.heavy))
                            .foregroundStyle(.white)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 22)
                    .background(Color.orange.gradient, in: RoundedRectangle(cornerRadius: 24))
                    .shadow(color: .orange.opacity(0.45), radius: 12, y: 6)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 24)

                #if targetEnvironment(simulator)
                Button {
                    coordinator.sendControllerAction(.shake)
                } label: {
                    Label("模拟猛摇一下", systemImage: "iphone.radiowaves.left.and.right")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 10)
                        .background(Color.blue.opacity(0.75), in: Capsule())
                }
                #endif

                Spacer()
            }
        }
    }

    #if targetEnvironment(simulator)
    private var simulatorSteerBar: some View {
        VStack(spacing: 6) {
            Text("模拟器重力转向调试")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Slider(
                value: Binding(
                    get: { coordinator.localGravityX },
                    set: { coordinator.sendGravityInput(x: $0) }
                ),
                in: -1...1
            )
            .padding(.horizontal, 28)
        }
        .padding(.bottom, 18)
    }
    #endif
}

// MARK: - Ship's Helm Wheel & Supporting Visuals

private struct ShipHelmWheelView: View {
    let tilt: Double
    let isGlowing: Bool

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                if isGlowing {
                    Circle()
                        .stroke(Color.yellow, lineWidth: 10)
                        .frame(width: 215, height: 215)
                        .shadow(color: .yellow, radius: 16)
                }

                ForEach(0..<4, id: \.self) { idx in
                    Capsule()
                        .fill(Color(red: 0.60, green: 0.31, blue: 0.12))
                        .frame(width: 205, height: 14)
                        .rotationEffect(.degrees(Double(idx) * 45))
                }

                Circle()
                    .stroke(Color(red: 0.72, green: 0.40, blue: 0.16), lineWidth: 20)
                    .frame(width: 164, height: 164)
                    .shadow(color: .brown.opacity(0.3), radius: 8)

                Circle()
                    .fill(Color(red: 1.0, green: 0.94, blue: 0.78))
                    .frame(width: 58, height: 58)
                    .overlay(Circle().stroke(Color.orange, lineWidth: 5))
                Image(systemName: "steeringwheel")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(Color.brown)
            }
            .rotationEffect(.degrees(tilt * 95))
            .animation(.interactiveSpring(response: 0.15, dampingFraction: 0.75), value: tilt)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.brown.opacity(0.18))
                    Capsule()
                        .fill(Color.orange)
                        .frame(width: 34, height: 12)
                        .offset(x: (geo.size.width - 34) * CGFloat((tilt + 1.0) * 0.5))
                }
            }
            .frame(width: 220, height: 12)
        }
    }
}

private struct ControllerSmileyBadge: View {
    let tiltAngle: Double
    let tint: Color
    let excited: Bool

    var body: some View {
        ZStack {
            Circle()
                .fill(tint)
                .frame(width: 88, height: 88)
                .overlay(Circle().stroke(.white, lineWidth: 4))
                .shadow(color: .black.opacity(0.12), radius: 8, y: 4)

            VStack(spacing: 9) {
                HStack(spacing: 18) {
                    Circle().fill(Color.brown).frame(width: 10, height: 11)
                    Circle().fill(Color.brown).frame(width: 10, height: 11)
                }
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 0))
                    path.addQuadCurve(to: CGPoint(x: 28, y: 0), control: CGPoint(x: 14, y: excited ? 18 : 12))
                }
                .stroke(Color.brown, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                .frame(width: 28, height: 14)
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
            Circle()
                .stroke(Color.white.opacity(burstOpacity), lineWidth: 10)
                .frame(width: 190, height: 190)
                .scaleEffect(burstScale)

            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.92))
                    .frame(width: 150, height: 150)
                    .shadow(color: isWaitingAtGate ? .yellow.opacity(0.75) : .white.opacity(0.55), radius: isWaitingAtGate ? 20 : 10)

                Image(systemName: "wind")
                    .font(.system(size: 64, weight: .bold))
                    .foregroundStyle(Color.cyan.gradient)
            }
            .scaleEffect(0.5 + clamped * 0.56)
            .offset(x: wiggleOffset)
            .animation(.spring(response: 0.28, dampingFraction: 0.65), value: clamped)
        }
        .frame(height: 190)
        .onChange(of: wiggleTick) { _, _ in
            withAnimation(.easeInOut(duration: 0.07)) { wiggleOffset = -12 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) {
                withAnimation(.easeInOut(duration: 0.07)) { wiggleOffset = 12 }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                withAnimation(.spring(response: 0.18, dampingFraction: 0.5)) { wiggleOffset = 0 }
            }
        }
        .onChange(of: burstTick) { _, _ in
            burstScale = 0.75
            burstOpacity = 0.95
            withAnimation(.easeOut(duration: 0.42)) {
                burstScale = 1.6
                burstOpacity = 0.0
            }
        }
    }
}
