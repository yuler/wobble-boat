import Foundation

public struct RiverLevelSpec: Sendable, Equatable, Identifiable {
    public let id: Int
    public let icon: String
    public let name: String
    /// 1 to 5 stars
    public let difficulty: Int
    public let speedMultiplier: Double
    public let shoreX: Double
    public let gates: [RiverGate]
    public let rocks: [RiverRock]

    public var difficultyStars: String {
        String(repeating: "★", count: difficulty) + String(repeating: "☆", count: max(0, 5 - difficulty))
    }
}

/// 10 progressive Storybook River Journey levels validated in prototypes/core-loop.
public enum LevelCatalog {
    public static let all: [RiverLevelSpec] = [
        RiverLevelSpec(
            id: 1, icon: "🦆", name: "鸭鸭小浅溪", difficulty: 1, speedMultiplier: 0.85, shoreX: 7.2,
            gates: [
                RiverGate(id: 1, x: 2.0, centerY: 0.50, width: 0.35),
                RiverGate(id: 2, x: 3.9, centerY: 0.46, width: 0.33),
                RiverGate(id: 3, x: 5.8, centerY: 0.54, width: 0.33),
            ],
            rocks: []
        ),
        RiverLevelSpec(
            id: 2, icon: "🌼", name: "蒲公英慢弯", difficulty: 1, speedMultiplier: 0.90, shoreX: 7.5,
            gates: [
                RiverGate(id: 1, x: 2.1, centerY: 0.40, width: 0.31),
                RiverGate(id: 2, x: 4.1, centerY: 0.60, width: 0.30),
                RiverGate(id: 3, x: 6.1, centerY: 0.44, width: 0.30),
            ],
            rocks: [
                RiverRock(id: 1, x: 3.1, y: 0.74, radius: 0.052),
            ]
        ),
        RiverLevelSpec(
            id: 3, icon: "🪨", name: "鹅卵石花滩", difficulty: 2, speedMultiplier: 0.95, shoreX: 7.8,
            gates: [
                RiverGate(id: 1, x: 2.0, centerY: 0.60, width: 0.29),
                RiverGate(id: 2, x: 4.2, centerY: 0.36, width: 0.28),
                RiverGate(id: 3, x: 6.3, centerY: 0.58, width: 0.28),
            ],
            rocks: [
                RiverRock(id: 1, x: 3.1, y: 0.64, radius: 0.056),
                RiverRock(id: 2, x: 5.2, y: 0.34, radius: 0.056),
            ]
        ),
        RiverLevelSpec(
            id: 4, icon: "🍃", name: "柳树风车渡", difficulty: 2, speedMultiplier: 1.00, shoreX: 8.0,
            gates: [
                RiverGate(id: 1, x: 2.1, centerY: 0.34, width: 0.27),
                RiverGate(id: 2, x: 4.3, centerY: 0.66, width: 0.27),
                RiverGate(id: 3, x: 6.5, centerY: 0.36, width: 0.27),
            ],
            rocks: [
                RiverRock(id: 1, x: 1.4, y: 0.68, radius: 0.055),
                RiverRock(id: 2, x: 3.2, y: 0.48, radius: 0.058),
                RiverRock(id: 3, x: 5.4, y: 0.52, radius: 0.058),
            ]
        ),
        RiverLevelSpec(
            id: 5, icon: "🐸", name: "青蛙跳石湾", difficulty: 3, speedMultiplier: 1.05, shoreX: 8.2,
            gates: [
                RiverGate(id: 1, x: 2.1, centerY: 0.50, width: 0.26),
                RiverGate(id: 2, x: 4.4, centerY: 0.34, width: 0.25),
                RiverGate(id: 3, x: 6.6, centerY: 0.64, width: 0.25),
            ],
            rocks: [
                RiverRock(id: 1, x: 1.35, y: 0.68, radius: 0.056),
                RiverRock(id: 2, x: 3.15, y: 0.34, radius: 0.058),
                RiverRock(id: 3, x: 3.55, y: 0.68, radius: 0.056),
                RiverRock(id: 4, x: 5.5, y: 0.48, radius: 0.062),
            ]
        ),
        RiverLevelSpec(
            id: 6, icon: "🚩", name: "彩旗急流口", difficulty: 3, speedMultiplier: 1.10, shoreX: 8.4,
            gates: [
                RiverGate(id: 1, x: 2.0, centerY: 0.66, width: 0.25),
                RiverGate(id: 2, x: 4.3, centerY: 0.32, width: 0.25),
                RiverGate(id: 3, x: 6.7, centerY: 0.66, width: 0.25),
            ],
            rocks: [
                RiverRock(id: 1, x: 1.4, y: 0.36, radius: 0.058),
                RiverRock(id: 2, x: 3.1, y: 0.54, radius: 0.060),
                RiverRock(id: 3, x: 5.2, y: 0.34, radius: 0.058),
                RiverRock(id: 4, x: 5.8, y: 0.68, radius: 0.058),
            ]
        ),
        RiverLevelSpec(
            id: 7, icon: "🐻", name: "大熊巨石峡", difficulty: 4, speedMultiplier: 1.15, shoreX: 8.6,
            gates: [
                RiverGate(id: 1, x: 2.1, centerY: 0.36, width: 0.24),
                RiverGate(id: 2, x: 4.4, centerY: 0.64, width: 0.24),
                RiverGate(id: 3, x: 6.8, centerY: 0.40, width: 0.24),
            ],
            rocks: [
                RiverRock(id: 1, x: 1.45, y: 0.64, radius: 0.064),
                RiverRock(id: 2, x: 3.2, y: 0.44, radius: 0.068),
                RiverRock(id: 3, x: 5.3, y: 0.32, radius: 0.060),
                RiverRock(id: 4, x: 5.7, y: 0.62, radius: 0.068),
                RiverRock(id: 5, x: 7.45, y: 0.66, radius: 0.060),
            ]
        ),
        RiverLevelSpec(
            id: 8, icon: "🌈", name: "彩虹三连闸", difficulty: 4, speedMultiplier: 1.20, shoreX: 8.7,
            gates: [
                RiverGate(id: 1, x: 2.1, centerY: 0.66, width: 0.23),
                RiverGate(id: 2, x: 4.4, centerY: 0.32, width: 0.23),
                RiverGate(id: 3, x: 6.8, centerY: 0.64, width: 0.23),
            ],
            rocks: [
                RiverRock(id: 1, x: 1.4, y: 0.34, radius: 0.060),
                RiverRock(id: 2, x: 3.0, y: 0.34, radius: 0.062),
                RiverRock(id: 3, x: 3.45, y: 0.72, radius: 0.060),
                RiverRock(id: 4, x: 5.4, y: 0.62, radius: 0.064),
                RiverRock(id: 5, x: 6.0, y: 0.28, radius: 0.056),
            ]
        ),
        RiverLevelSpec(
            id: 9, icon: "🌀", name: "旋涡暗礁阵", difficulty: 5, speedMultiplier: 1.25, shoreX: 8.9,
            gates: [
                RiverGate(id: 1, x: 2.2, centerY: 0.34, width: 0.22),
                RiverGate(id: 2, x: 4.5, centerY: 0.68, width: 0.22),
                RiverGate(id: 3, x: 6.9, centerY: 0.34, width: 0.22),
            ],
            rocks: [
                RiverRock(id: 1, x: 1.4, y: 0.52, radius: 0.062),
                RiverRock(id: 2, x: 3.1, y: 0.66, radius: 0.064),
                RiverRock(id: 3, x: 3.6, y: 0.32, radius: 0.060),
                RiverRock(id: 4, x: 5.5, y: 0.36, radius: 0.064),
                RiverRock(id: 5, x: 6.0, y: 0.68, radius: 0.062),
                RiverRock(id: 6, x: 7.8, y: 0.54, radius: 0.062),
            ]
        ),
        RiverLevelSpec(
            id: 10, icon: "🗼", name: "金色灯塔海湾", difficulty: 5, speedMultiplier: 1.30, shoreX: 9.2,
            gates: [
                RiverGate(id: 1, x: 2.2, centerY: 0.50, width: 0.22),
                RiverGate(id: 2, x: 4.6, centerY: 0.32, width: 0.22),
                RiverGate(id: 3, x: 7.0, centerY: 0.68, width: 0.22),
            ],
            rocks: [
                RiverRock(id: 1, x: 1.4, y: 0.30, radius: 0.060),
                RiverRock(id: 2, x: 1.5, y: 0.72, radius: 0.060),
                RiverRock(id: 3, x: 3.3, y: 0.54, radius: 0.066),
                RiverRock(id: 4, x: 5.5, y: 0.52, radius: 0.066),
                RiverRock(id: 5, x: 6.1, y: 0.28, radius: 0.058),
                RiverRock(id: 6, x: 7.9, y: 0.42, radius: 0.062),
                RiverRock(id: 7, x: 8.3, y: 0.70, radius: 0.058),
            ]
        ),
    ]

    public static func level(at index: Int) -> RiverLevelSpec {
        let clamped = max(0, min(all.count - 1, index))
        return all[clamped]
    }
}
