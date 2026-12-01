# TilePlay（拼屏玩）— 架构与重构设计文档

> 英文名：**TilePlay** ｜ 中文名：**拼屏玩** ｜ Bundle ID：`cc.yuler.tileplay` / `cc.yuler.tileplay.watchkitapp`

## 1. 产品定位

**TilePlay（拼屏玩）** 是一个聚焦 Apple 生态的本地多屏互动游戏合集（Game Box）：

- **1~2 台 iPad** 作为桌面共享画布，同时也是原生一等公民的触控输入源（单台 iPad 即可完整开玩，两台 iPad 自动无缝拼成左右超宽双屏）。
- **iPhone 与 Apple Watch** 作为物理体感手柄，通过重力感应（倾斜、归零校准）、摇晃脉冲与触控按键操控游戏，随 iPad 大厅切换游戏自动适配手柄界面。
- **纯局域网零服务器**：基于 Apple `Network.framework`（Bonjour `_tileplay._tcp` + `includePeerToPeer = true`）与 `WatchConnectivity`，无需账号、无需公网。

## 2. 设备拓扑与角色矩阵

| 设备类型    | 画布角色                        | 输入能力                                     |
| ----------- | ------------------------------- | -------------------------------------------- |
| 1 台 iPad   | 单屏全画布（`ScreenSlot.single`） | 原生屏幕触控（随时可用 / 无手柄时自动展开）  |
| 2 台 iPad   | 自动分配左屏（L）与右屏（R）    | 两台均可直接触控输入，并支持一键「左右互换」 |
| iPhone      | 体感手柄（随主机游戏动态适配）  | 1D/2D 重力感应倾斜 + 归零校准 + 摇晃 + 按键  |
| Apple Watch | 手腕体感手柄（经配对 iPhone 桥接） | 手腕重力感应倾斜 + 表冠微调 + 归零 + 触觉反馈 |

## 3. 双屏「两边都显示左边」Bug 根因与修复方案

### 根因

旧版 `SessionRoster` 中，每台 iPad 启动时默认将自己初始化为 `iPadRole = .leftHost`。两台 iPad 互相连接后，双方都判定 `isLocalHost == true`，各自把对方设为 `.rightDisplay` 而把自己留在 `.leftHost`，导致两台屏幕都渲染 `dualLeft`。

### 修复方案（确定性单一主机 + 视口解耦）

1. **职责解耦**：将「模拟主机权（`hostPeerID`）」与「渲染视口位（`leftPeerID` / `rightPeerID` -> `ScreenSlot`）」彻底拆开。
2. **确定性仲裁**：`SessionRoster.reconcileDisplayLayout()` 在两台 iPad 连接时，若其中一台已在进行游戏则保留其主机权；否则双方按 `peerID` 字典序确定唯一 `hostPeerID`，默认 `leftPeerID = hostPeerID`、`rightPeerID = secondaryPeerID`，绝不出现脑裂或双左冲突。
3. **一键「左右互换」**：任意一台 iPad 点击「左右互换」（`WireMessage.swapScreens`），主机只对调 `leftPeerID` 与 `rightPeerID` 并广播 `SessionStateSnapshot`，模拟权威不迁移、游戏状态不中断。
4. **断连自动降级**：任意一台 iPad 断开后，剩余一台自动成为唯一主机并切回 `ScreenSlot.single` 单屏全画布。

## 4. 模块划分

```text
ios/
├── Packages/TilePlayCore/
│   ├── Sources/TilePlayCore/
│   │   ├── Platform/
│   │   │   ├── TilePlayModels.swift   # GameID, GameCatalog, ScreenSlot, ControllerInput, SessionStateSnapshot
│   │   │   ├── SessionRoster.swift    # 确定性单主机仲裁、L/R 视口分配、手柄角色管理
│   │   │   └── WireProtocol.swift     # 局域网消息协议与 JSON 编解码
│   │   └── Games/WobbleBoat/
│   │       ├── WobbleBoatModels.swift # 摇摇船状态模型
│   │       ├── LevelCatalog.swift     # 10 关递增关卡
│   │       └── RiverSimulationEngine.swift
│   └── Tests/TilePlayCoreTests/
├── TilePlay/                          # 通用 iOS / iPadOS App
│   ├── TilePlayApp.swift
│   ├── Services/                      # AppCoordinator, LocalNetworkTransport, MotionController, WatchBridge, Sound, Haptics
│   └── Views/                         # IPadRootView, IPadGameHubView, WobbleBoatIPadView, RiverCanvasView, IPhoneControllerView
└── TilePlayWatch/                     # watchOS 伴侣手柄 App
    ├── TilePlayWatchApp.swift
    ├── WatchSessionCoordinator.swift
    └── WatchControllerView.swift
```

## 5. 如何接入新游戏

1. 在 `GameID` 新增枚举值，并在 `GameCatalog` 注册 `GameDescriptor`（声明名称、图标及 `roles` 所需的 `MotionCapability`）。
2. 在 `TilePlayCore/Sources/TilePlayCore/Games/<NewGame>/` 实现纯 Swift 确定性模拟引擎，并将其快照挂载到 `SessionStateSnapshot`。
3. 在 `IPadRootView` 的 `switch coordinator.activeGame` 中接入新游戏的 iPad 视图；iPhone / Apple Watch 手柄会自动读取 `GameDescriptor.roles` 并启用对应重力感应/摇晃能力。
