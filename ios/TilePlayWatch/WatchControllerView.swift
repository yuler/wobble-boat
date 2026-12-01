import SwiftUI

struct WatchControllerView: View {
    @Bindable var coordinator: WatchSessionCoordinator

    var body: some View {
        ZStack {
            if coordinator.rockFlash {
                Color.red.opacity(0.45).ignoresSafeArea()
            }

            if coordinator.isInHub {
                hubStandbyView
            } else if coordinator.isArrived {
                arrivedReplayView
            } else {
                gravitySteerView
            }
        }
    }

    private var hubStandbyView: some View {
        VStack(spacing: 8) {
            Text(coordinator.gameIcon)
                .font(.system(size: 38))
            Text("拼屏玩 · TilePlay")
                .font(.headline)
            Text(coordinator.isPhoneReachable ? "已在 iPad 大厅\n选好游戏自动开玩" : "请打开配对的 iPhone")
                .font(.caption2)
                .multilineTextAlignment(.center)
                .foregroundStyle(coordinator.isPhoneReachable ? Color.secondary : Color.orange)
        }
        .padding(.horizontal, 6)
    }

    private var arrivedReplayView: some View {
        Button {
            coordinator.requestReplay()
        } label: {
            VStack(spacing: 8) {
                Text("🎉")
                    .font(.system(size: 40))
                Text("到岸啦！")
                    .font(.headline)
                Text("点一下再来")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.orange)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.plain)
    }

    private var gravitySteerView: some View {
        VStack(spacing: 6) {
            Text(coordinator.levelTitle)
                .font(.caption2.weight(.bold))
                .lineLimit(1)
                .foregroundStyle(.secondary)

            Button {
                coordinator.recalibrateZero()
            } label: {
                ZStack {
                    Circle()
                        .stroke(
                            coordinator.isWaitingAtGate ? Color.yellow : Color.cyan.opacity(0.45),
                            lineWidth: coordinator.isWaitingAtGate ? 6 : 4
                        )
                        .frame(width: 92, height: 92)

                    Image(systemName: "location.north.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(coordinator.isWaitingAtGate ? Color.yellow : Color.orange)
                        .rotationEffect(.radians(.pi / 2 + coordinator.boatHeading))
                }
            }
            .buttonStyle(.plain)

            Text(statusText)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(coordinator.isPhoneReachable ? Color.primary : Color.orange)
        }
        .focusable(true)
        .digitalCrownRotation(
            Binding(
                get: { coordinator.crownTilt },
                set: { coordinator.applyCrownTilt($0) }
            ),
            from: -1.0,
            through: 1.0,
            by: 0.05,
            sensitivity: .medium,
            isContinuous: false,
            isHapticFeedbackEnabled: true
        )
    }

    private var statusText: String {
        if !coordinator.isPhoneReachable {
            return "请打开配对的 iPhone"
        }
        return coordinator.isWaitingAtGate ? "门亮啦！稳住" : "倾斜控向 · 点圆归零"
    }
}
