# Wobble Boat (摇摇船)

A local co-op family game across iPads, iPhones, and Apple Watch — two kids in the same room, sharing one boat down a river. One steers, the other makes the wind.

## Repo Layout (Monorepo)

```text
wobble-boat/
├── docs/
│   └── game.md                  # Full game design spec (Chinese)
├── prototypes/
│   └── core-loop/               # Zero-build browser prototype (dual-iPad, multi-phone, 3 themes, live tuning)
├── ios/
│   ├── WobbleBoat/              # Universal iOS / iPadOS SwiftUI app
│   ├── Packages/WobbleBoatCore/ # Pure-Swift deterministic simulation engine & wire protocol
│   ├── project.yml              # XcodeGen spec (generates gitignored ios/WobbleBoat.xcodeproj)
│   └── Signing.xcconfig.example
└── mise.toml                    # Local toolchain & tasks
```

## Quick Start

### 1. Play & Tune the Interactive Prototype
Open [prototypes/core-loop/index.html](prototypes/core-loop/index.html) directly in any browser, or run:

```bash
mise run proto        # Serves http://localhost:4173
# or
mise run proto:open   # Opens directly in default browser
```

- **↑ / ↓** or **W / S**: Tilt Steer iPhone
- **Space**: Shake Wind iPhone #1
- **Enter**: Shake Wind iPhone #2 (stacks gusts)
- Toggle between **dual-iPad / single-iPad**, **3 visual themes**, **left-edge vs right-edge gate wait**, **device disconnect fallbacks**, and drop local photos onto the two bobbleheads.

### 2. iOS / iPadOS App
```bash
mise run ios:test     # Run WobbleBoatCore unit tests
mise run ios:open     # Generate ios/WobbleBoat.xcodeproj and open in Xcode
mise run ios:build    # Verify iOS Simulator build
```

## Design Doc

See [docs/game.md](docs/game.md) for the full game design.
