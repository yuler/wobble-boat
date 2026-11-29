import SwiftUI
import WobbleBoatCore

struct RiverCanvasView: View {
    let snapshot: GameSnapshot
    let displayMode: RiverDisplayMode

    var body: some View {
        TimelineView(.animation) { timeline in
            let now = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                let windowStartX: Double
                let windowWidth: Double
                switch displayMode {
                case .singleFull:
                    windowStartX = snapshot.cameraX
                    windowWidth = RiverConstants.viewportWidth
                case .dualLeft:
                    windowStartX = snapshot.cameraX
                    windowWidth = RiverConstants.halfViewportWidth
                case .dualRight:
                    windowStartX = snapshot.cameraX + RiverConstants.halfViewportWidth
                    windowWidth = RiverConstants.halfViewportWidth
                }

                func toScreenX(_ worldX: Double) -> CGFloat {
                    CGFloat((worldX - windowStartX) / windowWidth) * size.width
                }

                func toScreenY(_ worldY: Double) -> CGFloat {
                    CGFloat(worldY) * size.height
                }

                drawWaterAndBanks(context: &context, size: size, windowStartX: windowStartX, windowWidth: windowWidth, time: now)
                drawShore(context: &context, size: size, toScreenX: toScreenX, time: now)
                drawWake(context: &context, toScreenX: toScreenX, toScreenY: toScreenY)
                drawGates(context: &context, size: size, toScreenX: toScreenX, toScreenY: toScreenY, time: now)
                drawBoatAndHeads(context: &context, size: size, toScreenX: toScreenX, toScreenY: toScreenY, time: now)
            }
        }
        .ignoresSafeArea()
    }

    // MARK: - Water & Riverbanks

    private func drawWaterAndBanks(
        context: inout GraphicsContext,
        size: CGSize,
        windowStartX: Double,
        windowWidth: Double,
        time: TimeInterval
    ) {
        // River water gradient
        let waterRect = CGRect(origin: .zero, size: size)
        let waterGradient = Gradient(colors: [
            Color(red: 0.25, green: 0.72, blue: 0.88),
            Color(red: 0.16, green: 0.62, blue: 0.82),
            Color(red: 0.22, green: 0.68, blue: 0.85)
        ])
        context.fill(
            Path(waterRect),
            with: .linearGradient(waterGradient, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height))
        )

        // Subtle animated ripples anchored in world space
        let rippleSpacing = 0.35
        let firstRippleIndex = Int(floor(windowStartX / rippleSpacing)) - 1
        let lastRippleIndex = Int(ceil((windowStartX + windowWidth) / rippleSpacing)) + 1

        for idx in firstRippleIndex...lastRippleIndex {
            let worldX = Double(idx) * rippleSpacing + sin(time * 1.4 + Double(idx)) * 0.03
            let screenX = CGFloat((worldX - windowStartX) / windowWidth) * size.width
            let lane = Double((abs(idx * 37) % 7) + 1) / 8.0
            let screenY = CGFloat(0.14 + lane * 0.72) * size.height

            var wave = Path()
            wave.move(to: CGPoint(x: screenX - 24, y: screenY))
            wave.addQuadCurve(
                to: CGPoint(x: screenX + 24, y: screenY),
                control: CGPoint(x: screenX, y: screenY - 7)
            )
            context.stroke(wave, with: .color(.white.opacity(0.24)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }

        // Top and bottom green grassy banks
        let bankHeight = size.height * 0.10
        let topBank = CGRect(x: 0, y: 0, width: size.width, height: bankHeight)
        let bottomBank = CGRect(x: 0, y: size.height - bankHeight, width: size.width, height: bankHeight)

        let grassColor = Color(red: 0.44, green: 0.77, blue: 0.41)
        let edgeColor = Color(red: 0.88, green: 0.82, blue: 0.62)

        context.fill(Path(topBank), with: .color(grassColor))
        context.fill(Path(CGRect(x: 0, y: bankHeight - 6, width: size.width, height: 8)), with: .color(edgeColor))

        context.fill(Path(bottomBank), with: .color(grassColor))
        context.fill(Path(CGRect(x: 0, y: size.height - bankHeight - 2, width: size.width, height: 8)), with: .color(edgeColor))
    }

    // MARK: - Shore

    private func drawShore(
        context: inout GraphicsContext,
        size: CGSize,
        toScreenX: (Double) -> CGFloat,
        time: TimeInterval
    ) {
        let shoreLeft = toScreenX(snapshot.shoreX)
        guard shoreLeft < size.width + 80 else { return }

        let sandRect = CGRect(x: shoreLeft, y: 0, width: max(0, size.width - shoreLeft + 100), height: size.height)
        context.fill(Path(sandRect), with: .color(Color(red: 0.96, green: 0.87, blue: 0.65)))

        let meadowRect = CGRect(x: shoreLeft + 52, y: 0, width: max(0, size.width - shoreLeft + 80), height: size.height)
        context.fill(Path(meadowRect), with: .color(Color(red: 0.48, green: 0.80, blue: 0.45)))

        // Shore richness scales with gatesPassed (0..3)
        let passed = snapshot.gatesPassed
        if passed >= 1 {
            // Flowers along the meadow
            let flowerColors: [Color] = [.pink, .yellow, .orange, .white]
            for i in 0..<(passed * 6) {
                let fx = shoreLeft + 85 + CGFloat((i * 47) % 180)
                let fy = size.height * (0.14 + CGFloat(i % 7) * 0.115)
                let bloom = 10 + sin(time * 3 + Double(i)) * 2
                context.fill(
                    Path(ellipseIn: CGRect(x: fx - bloom / 2, y: fy - bloom / 2, width: bloom, height: bloom)),
                    with: .color(flowerColors[i % flowerColors.count])
                )
            }
        }

        if passed >= 2 {
            // Festive garland line
            var garland = Path()
            garland.move(to: CGPoint(x: shoreLeft + 36, y: size.height * 0.12))
            garland.addQuadCurve(
                to: CGPoint(x: shoreLeft + 36, y: size.height * 0.88),
                control: CGPoint(x: shoreLeft + 74, y: size.height * 0.5)
            )
            context.stroke(garland, with: .color(.orange.opacity(0.85)), lineWidth: 3)

            for i in 0..<7 {
                let t = CGFloat(i) / 6.0
                let ly = size.height * (0.16 + t * 0.68)
                let lx = shoreLeft + 48 + sin(t * .pi) * 14
                context.fill(
                    Path(ellipseIn: CGRect(x: lx - 8, y: ly - 8, width: 16, height: 16)),
                    with: .color(i.isMultiple(of: 2) ? .yellow : .red.opacity(0.85))
                )
            }
        }

        if passed >= 3 && snapshot.phase == .arrived {
            // Celebratory floating confetti
            let confettiColors: [Color] = [.yellow, .pink, .mint, .orange, .cyan]
            for i in 0..<24 {
                let cx = shoreLeft - 40 + CGFloat((i * 53) % 280)
                let fall = (time * 65 + Double(i * 41)).truncatingRemainder(dividingBy: Double(size.height))
                let cy = CGFloat(fall)
                let rect = CGRect(x: cx, y: cy, width: 10, height: 6)
                context.fill(Path(rect), with: .color(confettiColors[i % confettiColors.count]))
            }
        }
    }

    // MARK: - Wake Trail

    private func drawWake(
        context: inout GraphicsContext,
        toScreenX: (Double) -> CGFloat,
        toScreenY: (Double) -> CGFloat
    ) {
        guard snapshot.wake.count >= 2 else { return }
        for i in 1..<snapshot.wake.count {
            let p0 = snapshot.wake[i - 1]
            let p1 = snapshot.wake[i]
            let ageRatio = Double(i) / Double(snapshot.wake.count)
            let alpha = max(0.08, ageRatio * (0.25 + p1.intensity * 0.65))
            let width = CGFloat(4 + ageRatio * (6 + p1.intensity * 18))

            var seg = Path()
            seg.move(to: CGPoint(x: toScreenX(p0.x), y: toScreenY(p0.y)))
            seg.addLine(to: CGPoint(x: toScreenX(p1.x), y: toScreenY(p1.y)))

            let color = p1.intensity > 0.5
                ? Color(red: 1.0, green: 0.96, blue: 0.68).opacity(alpha)
                : Color.white.opacity(alpha * 0.85)
            context.stroke(seg, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
        }
    }

    // MARK: - Gates

    private func drawGates(
        context: inout GraphicsContext,
        size: CGSize,
        toScreenX: (Double) -> CGFloat,
        toScreenY: (Double) -> CGFloat,
        time: TimeInterval
    ) {
        for gate in snapshot.gates {
            let gx = toScreenX(gate.x)
            guard gx > -120 && gx < size.width + 120 else { continue }

            let topY = toScreenY(gate.centerY - gate.width * 0.5)
            let bottomY = toScreenY(gate.centerY + gate.width * 0.5)
            let height = bottomY - topY

            let pulse = 0.5 + 0.5 * sin(time * 5.2)

            switch gate.status {
            case .glowing:
                // Bright golden glowing lane
                let glowWidth: CGFloat = 46 + CGFloat(pulse * 16)
                let glowRect = CGRect(x: gx - glowWidth / 2, y: topY, width: glowWidth, height: height)
                context.fill(
                    Path(roundedRect: glowRect, cornerRadius: glowWidth / 2),
                    with: .color(Color.yellow.opacity(0.32 + pulse * 0.24))
                )
                let coreRect = CGRect(x: gx - 10, y: topY + 6, width: 20, height: max(10, height - 12))
                context.fill(
                    Path(roundedRect: coreRect, cornerRadius: 10),
                    with: .color(Color.white.opacity(0.55 + pulse * 0.3))
                )
            case .passed:
                let passedRect = CGRect(x: gx - 14, y: topY, width: 28, height: height)
                context.fill(
                    Path(roundedRect: passedRect, cornerRadius: 14),
                    with: .color(Color.mint.opacity(0.45))
                )
            case .upcoming:
                let guideRect = CGRect(x: gx - 6, y: topY, width: 12, height: height)
                context.fill(
                    Path(roundedRect: guideRect, cornerRadius: 6),
                    with: .color(Color.white.opacity(0.22))
                )
            case .missed:
                let missedRect = CGRect(x: gx - 5, y: topY, width: 10, height: height)
                context.fill(
                    Path(roundedRect: missedRect, cornerRadius: 5),
                    with: .color(Color.white.opacity(0.10))
                )
            }

            // Wooden gate posts / buoys at top & bottom of opening
            let postColor: Color = {
                switch gate.status {
                case .glowing: return Color(red: 1.0, green: 0.80, blue: 0.18)
                case .passed: return Color(red: 0.35, green: 0.90, blue: 0.65)
                case .upcoming: return Color(red: 0.88, green: 0.52, blue: 0.28)
                case .missed: return Color.gray.opacity(0.55)
                }
            }()

            for py in [topY, bottomY] {
                let buoyRect = CGRect(x: gx - 14, y: py - 14, width: 28, height: 28)
                context.fill(Path(ellipseIn: buoyRect), with: .color(postColor))
                context.stroke(Path(ellipseIn: buoyRect), with: .color(.white.opacity(0.85)), lineWidth: 3)
            }
        }
    }

    // MARK: - Boat & Two Big Bobbleheads

    private func drawBoatAndHeads(
        context: inout GraphicsContext,
        size: CGSize,
        toScreenX: (Double) -> CGFloat,
        toScreenY: (Double) -> CGFloat,
        time: TimeInterval
    ) {
        let bx = toScreenX(snapshot.boatX)
        let by = toScreenY(snapshot.boatY)
        guard bx > -160 && bx < size.width + 160 else { return }

        let excitedFactor: Double = {
            if snapshot.phase == .arrived {
                return 1.2 + Double(snapshot.gatesPassed) * 0.45
            }
            return 1.0 + min(1.5, snapshot.surgeEnergy * 1.1)
        }()

        // Boat hull transform
        var boatContext = context
        boatContext.translateBy(x: bx, y: by)
        boatContext.rotate(by: Angle(radians: snapshot.boatHeading))

        // Water shadow
        let shadowPath = Path(ellipseIn: CGRect(x: -74, y: -32, width: 154, height: 74))
        boatContext.fill(shadowPath, with: .color(.black.opacity(0.14)))

        // Wooden boat hull pointing right
        var hull = Path()
        hull.move(to: CGPoint(x: 78, y: 0))
        hull.addQuadCurve(to: CGPoint(x: -54, y: -36), control: CGPoint(x: 22, y: -42))
        hull.addLine(to: CGPoint(x: -66, y: -24))
        hull.addLine(to: CGPoint(x: -66, y: 24))
        hull.addLine(to: CGPoint(x: -54, y: 36))
        hull.addQuadCurve(to: CGPoint(x: 78, y: 0), control: CGPoint(x: 22, y: 42))
        hull.closeSubpath()

        boatContext.fill(hull, with: .color(Color(red: 0.82, green: 0.47, blue: 0.22)))
        boatContext.stroke(hull, with: .color(Color(red: 0.52, green: 0.27, blue: 0.11)), lineWidth: 4)

        // Inner deck
        var deck = Path()
        deck.move(to: CGPoint(x: 56, y: 0))
        deck.addQuadCurve(to: CGPoint(x: -44, y: -24), control: CGPoint(x: 14, y: -28))
        deck.addLine(to: CGPoint(x: -50, y: 0))
        deck.addLine(to: CGPoint(x: -44, y: 24))
        deck.addQuadCurve(to: CGPoint(x: 56, y: 0), control: CGPoint(x: 14, y: 28))
        deck.closeSubpath()
        boatContext.fill(deck, with: .color(Color(red: 0.94, green: 0.72, blue: 0.46)))

        // Two BIG bobblehead smileys at the bow (offset rhythms, role-reactive motion)
        let steerBob = sin(time * 3.1 * excitedFactor) * 0.14 * excitedFactor
        let steerHeadAngle = steerBob + snapshot.steerInput * 0.42

        let timeSinceGust = max(0, snapshot.elapsedTime - snapshot.lastGustTime)
        let gustNod = timeSinceGust < 0.55 ? sin(timeSinceGust * .pi / 0.55) * 0.48 : 0.0
        let windBob = sin(time * 3.7 * excitedFactor + 1.5) * 0.14 * excitedFactor
        let windHeadAngle = windBob + gustNod

        drawSmileyHead(
            context: boatContext,
            center: CGPoint(x: 16, y: -22),
            radius: 31,
            angle: steerHeadAngle,
            tint: Color(red: 1.0, green: 0.86, blue: 0.35),
            cheekColor: Color.orange.opacity(0.45),
            excited: excitedFactor > 1.35
        )

        drawSmileyHead(
            context: boatContext,
            center: CGPoint(x: 12, y: 24),
            radius: 29,
            angle: windHeadAngle,
            tint: Color(red: 1.0, green: 0.90, blue: 0.45),
            cheekColor: Color.pink.opacity(0.42),
            excited: excitedFactor > 1.35 || timeSinceGust < 0.55
        )
    }

    private func drawSmileyHead(
        context: GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        angle: Double,
        tint: Color,
        cheekColor: Color,
        excited: Bool
    ) {
        var ctx = context
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: Angle(radians: angle))

        let circle = Path(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2))
        ctx.fill(circle, with: .color(tint))
        ctx.stroke(circle, with: .color(.white), lineWidth: 3)

        // Rosy cheeks
        ctx.fill(Path(ellipseIn: CGRect(x: -radius * 0.62, y: 2, width: 10, height: 7)), with: .color(cheekColor))
        ctx.fill(Path(ellipseIn: CGRect(x: radius * 0.28, y: 2, width: 10, height: 7)), with: .color(cheekColor))

        // Eyes
        let eyeColor = Color(red: 0.20, green: 0.16, blue: 0.14)
        ctx.fill(Path(ellipseIn: CGRect(x: -11, y: -11, width: 7, height: 8)), with: .color(eyeColor))
        ctx.fill(Path(ellipseIn: CGRect(x: 4, y: -11, width: 7, height: 8)), with: .color(eyeColor))

        // Smile
        var smile = Path()
        let smileDepth: CGFloat = excited ? 18 : 13
        smile.move(to: CGPoint(x: -11, y: 4))
        smile.addQuadCurve(to: CGPoint(x: 11, y: 4), control: CGPoint(x: 0, y: smileDepth))
        ctx.stroke(smile, with: .color(eyeColor), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
    }
}
