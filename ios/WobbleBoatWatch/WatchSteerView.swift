import SwiftUI

struct WatchSteerView: View {
    @Bindable var coordinator: WatchSessionCoordinator

    var body: some View {
        ZStack {
            if coordinator.rockFlash {
                Color.red.opacity(0.45).ignoresSafeArea()
            }

            if coordinator.isArrived {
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
            } else {
                VStack(spacing: 8) {
                    Text(coordinator.levelTitle)
                        .font(.caption2.weight(.bold))
                        .lineLimit(1)
                        .foregroundStyle(.secondary)

                    ZStack {
                        Circle()
                            .stroke(
                                coordinator.isWaitingAtGate ? Color.yellow : Color.cyan.opacity(0.45),
                                lineWidth: coordinator.isWaitingAtGate ? 6 : 4
                            )
                            .frame(width: 96, height: 96)

                        Image(systemName: "location.north.fill")
                            .font(.system(size: 42))
                            .foregroundStyle(coordinator.isWaitingAtGate ? Color.yellow : Color.orange)
                            .rotationEffect(.radians(.pi / 2 + coordinator.boatHeading))
                    }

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
        }
    }

    private var statusText: String {
        if !coordinator.isPhoneReachable {
            return "请打开配对的 iPhone"
        }
        return coordinator.isWaitingAtGate ? "门亮啦！稳住" : "倾斜手腕控方向"
    }
}
