import SwiftUI
import TilePlayCore

/// Device connection status and 10-level picker overlays for `WobbleBoatIPadView`.
extension WobbleBoatIPadView {
    var connectionLobbyOverlay: some View {
        ZStack {
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("📡 TilePlay 设备连接状态")
                            .font(.title.weight(.heavy))
                        Text("同一 Wi-Fi / 蓝牙下自动发现，1~2 台 iPad 均可直接触控或接手机/手表体感")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if coordinator.isDualScreen {
                        Button {
                            coordinator.swapScreens()
                        } label: {
                            Label("左右互换", systemImage: "arrow.left.arrow.right")
                                .font(.subheadline.weight(.bold))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(Color.orange.opacity(0.2), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    Button("继续玩") {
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
                        title: "左屏 (L)",
                        detail: coordinator.screenSlot == .left ? "本机" : (coordinator.isDualScreen ? "另一台平板" : "单屏全显"),
                        active: true,
                        tint: .green
                    )
                    deviceStatusTile(
                        icon: "ipad.landscape",
                        title: "右屏 (R)",
                        detail: coordinator.screenSlot == .right ? "本机" : (coordinator.isDualScreen ? "已拼成双屏" : "单屏整条河"),
                        active: coordinator.isDualScreen,
                        tint: .green
                    )
                    deviceStatusTile(
                        icon: coordinator.snapshot.isWatchSteering ? "applewatch" : "steeringwheel",
                        title: coordinator.snapshot.isWatchSteering ? "Watch 重力舵" : "轮舵手柄",
                        detail: coordinator.snapshot.needsSteerFallback ? "iPad 屏幕直控" : "重力感应控向中",
                        active: !coordinator.snapshot.needsSteerFallback,
                        tint: .orange
                    )
                    deviceStatusTile(
                        icon: "wind",
                        title: "副驾驶手柄",
                        detail: coordinator.snapshot.windPeerIDs.isEmpty ? "iPad 拍风直控" : "\(coordinator.snapshot.windPeerIDs.count) 台出力气",
                        active: !coordinator.snapshot.windPeerIDs.isEmpty,
                        tint: .cyan
                    )
                }
            }
            .padding(28)
            .frame(maxWidth: 760)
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

    var levelPickerOverlay: some View {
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
}
