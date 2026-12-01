import SwiftUI
import TilePlayCore

/// TilePlay (拼屏玩) Game Box Hub for 1 or 2 iPads.
/// - Single iPad or Dual-Left: displays the Game Box catalog, connected devices, and launch controls.
/// - Dual-Right: displays the live seam-alignment guide (◀️ Left screen here) + connected controllers + 1-tap Swap.
struct IPadGameHubView: View {
    @Bindable var coordinator: AppCoordinator

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.96, green: 0.98, blue: 1.0),
                    Color(red: 0.89, green: 0.95, blue: 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 24) {
                headerBar
                    .padding(.horizontal, 28)
                    .padding(.top, 22)

                if coordinator.screenSlot == .right {
                    rightScreenAlignmentView
                        .padding(.horizontal, 28)
                } else {
                    gameCatalogView
                        .padding(.horizontal, 28)
                }

                Spacer()
            }

            if coordinator.isDualScreen {
                seamEdgeIndicator
            }
        }
    }

    // MARK: - Header Bar

    private var headerBar: some View {
        HStack(spacing: 14) {
            HStack(spacing: 12) {
                Text("🧩")
                    .font(.system(size: 38))
                VStack(alignment: .leading, spacing: 2) {
                    Text("拼屏玩 · TilePlay")
                        .font(.system(size: 28, weight: .heavy, design: .rounded))
                    Text("Apple 生态多屏互动游戏盒")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            // Screen slot badge
            HStack(spacing: 8) {
                Image(systemName: coordinator.isDualScreen ? "rectangle.split.2x1.fill" : "ipad.landscape")
                    .foregroundStyle(coordinator.isDualScreen ? .green : .blue)
                Text(screenBadgeText)
                    .font(.subheadline.weight(.bold))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(.ultraThinMaterial, in: Capsule())

            if coordinator.isDualScreen {
                Button {
                    coordinator.swapScreens()
                } label: {
                    Label("左右互换", systemImage: "arrow.left.arrow.right")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(Color.orange.gradient, in: Capsule())
                }
                .buttonStyle(.plain)
            }

            // Connected peers summary
            HStack(spacing: 8) {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .foregroundStyle(coordinator.connectedPeerCount > 0 ? .green : .secondary)
                Text("已连 \(coordinator.roster.peers.count) 台设备")
                    .font(.subheadline.weight(.semibold))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(.ultraThinMaterial, in: Capsule())
        }
    }

    private var screenBadgeText: String {
        switch coordinator.screenSlot {
        case .single: return "单屏模式"
        case .left: return "双屏 · 左屏 (L)"
        case .right: return "双屏 · 右屏 (R)"
        }
    }

    // MARK: - Left / Single Screen: Game Catalog

    private var gameCatalogView: some View {
        VStack(alignment: .leading, spacing: 20) {
            connectedDeviceStrip

            Text("选择游戏")
                .font(.title2.weight(.heavy))

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 20), GridItem(.flexible(), spacing: 20)], spacing: 20) {
                ForEach(GameCatalog.all) { game in
                    Button {
                        coordinator.openGame(game.id)
                    } label: {
                        gameCard(game)
                    }
                    .buttonStyle(.plain)
                }

                comingSoonCard
            }
        }
    }

    private func gameCard(_ game: GameDescriptor) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(game.icon)
                    .font(.system(size: 52))
                Spacer()
                Text(game.badge)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.white.opacity(0.24), in: Capsule())
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("\(game.title) · \(game.englishTitle)")
                    .font(.title2.weight(.heavy))
                    .foregroundStyle(.white)
                Text(game.summary)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.92))
                    .lineLimit(2)
            }

            HStack {
                ForEach(game.roles) { role in
                    Label(role.title, systemImage: role.systemImage)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(.black.opacity(0.18), in: Capsule())
                }
                Spacer()
                Label("开始玩", systemImage: "play.fill")
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(.white, in: Capsule())
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 220, alignment: .topLeading)
        .background(
            LinearGradient(
                colors: [Color(red: 0.16, green: 0.62, blue: 0.92), Color(red: 0.10, green: 0.42, blue: 0.78)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 28)
        )
        .shadow(color: .blue.opacity(0.22), radius: 14, y: 6)
    }

    private var comingSoonCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("✨")
                    .font(.system(size: 44))
                Spacer()
                Text("扩展槽位")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.secondary.opacity(0.12), in: Capsule())
            }

            Text("更多多屏小游戏即将上线")
                .font(.title3.weight(.bold))
                .foregroundStyle(.primary)

            Text("TilePlay 已内置统一双屏画布与重力体感手柄协议，后续新游戏可直接接入即玩。")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 220, alignment: .topLeading)
        .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 28))
        .overlay(
            RoundedRectangle(cornerRadius: 28)
                .strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                .foregroundStyle(Color.secondary.opacity(0.3))
        )
    }

    // MARK: - Right Screen: Live Seam Alignment & Device Status

    private var rightScreenAlignmentView: some View {
        VStack(spacing: 26) {
            Spacer()

            HStack(spacing: 18) {
                Image(systemName: "arrow.left.circle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(.orange)

                VStack(alignment: .leading, spacing: 6) {
                    Text("我是右屏 (R)")
                        .font(.system(size: 36, weight: .heavy, design: .rounded))
                    Text("把左屏 iPad 贴紧我的左侧，在左屏点选游戏即可同步开玩")
                        .font(.title3.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(28)
            .background(.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 28))
            .shadow(color: .black.opacity(0.06), radius: 12, y: 4)

            connectedDeviceStrip

            HStack(spacing: 16) {
                Button {
                    coordinator.swapScreens()
                } label: {
                    Label("摆反了？一键左右互换", systemImage: "arrow.left.arrow.right")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 14)
                        .background(Color.orange.gradient, in: Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    coordinator.openGame(.wobbleBoat)
                } label: {
                    Label("直接开始「摇摇船」", systemImage: "play.fill")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 14)
                        .background(Color.blue.gradient, in: Capsule())
                }
                .buttonStyle(.plain)
            }

            Spacer()
        }
    }

    // MARK: - Shared Device Strip & Seam Edge Indicator

    private var connectedDeviceStrip: some View {
        let ipads = coordinator.roster.peers.values.filter { $0.formFactor == .iPad }
        let phones = coordinator.roster.peers.values.filter { $0.formFactor == .iPhone }
        let watches = coordinator.roster.peers.values.filter { $0.formFactor == .appleWatch }

        return HStack(spacing: 12) {
            devicePill(
                icon: "ipad.landscape",
                title: "iPad 屏幕",
                detail: ipads.count >= 2 ? "2 台已拼成双屏" : "1 台单屏（再开一台自动拼屏）",
                active: true,
                tint: .blue
            )
            devicePill(
                icon: "iphone.gen3",
                title: "iPhone 手柄",
                detail: phones.isEmpty ? "可直接在 iPad 触控玩" : "已连 \(phones.count) 台（支持重力感应）",
                active: !phones.isEmpty,
                tint: .orange
            )
            devicePill(
                icon: "applewatch",
                title: "Apple Watch",
                detail: watches.isEmpty ? "打开手表 App 自动接管重力舵" : "已连接手腕重力感应",
                active: !watches.isEmpty,
                tint: .green
            )
        }
    }

    private func devicePill(icon: String, title: String, detail: String, active: Bool, tint: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(active ? tint : .secondary)
                .frame(width: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.bold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.white.opacity(0.8), in: RoundedRectangle(cornerRadius: 18))
    }

    private var seamEdgeIndicator: some View {
        HStack {
            if coordinator.screenSlot == .right {
                Capsule()
                    .fill(Color.orange.gradient)
                    .frame(width: 8, height: 180)
                    .padding(.leading, 4)
                Spacer()
            } else if coordinator.screenSlot == .left {
                Spacer()
                Capsule()
                    .fill(Color.orange.gradient)
                    .frame(width: 8, height: 180)
                    .padding(.trailing, 4)
            }
        }
        .allowsHitTesting(false)
    }
}
