# TilePlay (拼屏玩)

An Apple-ecosystem local multi-screen Game Box across **1–2 iPads**, **iPhones**, and **Apple Watch** — lay one or two iPads side-by-side as a shared tabletop canvas (with direct touch input), and connect iPhones & Apple Watch as gravity/motion controllers.

First built-in game: **🚣 摇摇船 (Wobble Boat)** — two kids in the same room sharing one boat down a river, tilting to steer and shaking to make the wind.

## Repo Layout

```text
wobble-boat/
├── docs/
│   ├── tileplay.md                # TilePlay Game Box architecture & multi-screen design
│   └── game.md                    # Wobble Boat game design spec (Chinese)
├── prototypes/
│   └── core-loop/                 # Legacy zero-build browser prototype for Wobble Boat
├── ios/
│   ├── TilePlay/                  # Universal iOS / iPadOS SwiftUI app (Game Hub + Games + iPhone Controller)
│   ├── TilePlayWatch/             # watchOS gravity & crown controller companion app
│   ├── Packages/TilePlayCore/     # Pure-Swift Game Box platform, deterministic L/R roster, & game engines
│   ├── project.yml                # XcodeGen spec (generates gitignored ios/TilePlay.xcodeproj)
│   └── Signing.xcconfig.example
└── mise.toml                      # Local toolchain & tasks
```

## Quick Start

### 1. iOS / iPadOS & watchOS App (macOS + Xcode)

```bash
mise run ios:test        # Run TilePlayCore unit tests
mise run ios:open        # Generate ios/TilePlay.xcodeproj and open in Xcode
mise run ios:build       # Verify iOS Simulator build
mise run ios:build-watch # Verify watchOS Simulator build
```

### 2. Legacy Interactive Prototype (Wobble Boat)

Open [prototypes/core-loop/index.html](prototypes/core-loop/index.html) directly in any browser, or run:

```bash
mise run proto           # Serves http://localhost:4173
# or
mise run proto:open      # Opens directly in default browser
```

## Design Docs

- [docs/tileplay.md](docs/tileplay.md) — TilePlay (拼屏玩) Game Box architecture, dual-screen arbitration, and controller protocol
- [docs/game.md](docs/game.md) — Wobble Boat (摇摇船) gameplay design spec
