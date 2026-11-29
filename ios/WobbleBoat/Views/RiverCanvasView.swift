import SwiftUI
import WobbleBoatCore

struct RiverCanvasView: View {
    let snapshot: GameSnapshot
    let displayMode: RiverDisplayMode

    var body: some View {
        TimelineView(.animation) { timeline in
            let now = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                let palette = ThemePalette.forTheme(snapshot.theme)

                if snapshot.cameraShake > 0.01 {
                    let mag = CGFloat(snapshot.cameraShake * 9.0)
                    let dx = CGFloat(sin(now * 62.0)) * mag
                    let dy = CGFloat(cos(now * 51.0)) * mag * 0.7
                    context.translateBy(x: dx, y: dy)
                }

                let windowStartX: Double
                let windowWidth: Double
                let screenOffsetNorm: Double
                switch displayMode {
                case .singleFull:
                    windowStartX = snapshot.cameraX
                    windowWidth = RiverConstants.viewportWidth
                    screenOffsetNorm = 0.0
                case .dualLeft:
                    windowStartX = snapshot.cameraX
                    windowWidth = RiverConstants.halfViewportWidth
                    screenOffsetNorm = 0.0
                case .dualRight:
                    windowStartX = snapshot.cameraX + RiverConstants.halfViewportWidth
                    windowWidth = RiverConstants.halfViewportWidth
                    screenOffsetNorm = 1.0
                }

                func toScreenX(_ worldX: Double) -> CGFloat {
                    CGFloat((worldX - windowStartX) / windowWidth) * size.width
                }

                func toScreenY(_ worldY: Double) -> CGFloat {
                    CGFloat(worldY) * size.height
                }

                drawWaterAndBanks(context: &context, size: size, windowStartX: windowStartX, windowWidth: windowWidth, palette: palette, time: now)
                drawShore(context: &context, size: size, toScreenX: toScreenX, palette: palette, time: now)
                drawRocks(context: &context, size: size, toScreenX: toScreenX, toScreenY: toScreenY, palette: palette, time: now)
                drawWake(context: &context, toScreenX: toScreenX, toScreenY: toScreenY)
                drawGates(context: &context, size: size, toScreenX: toScreenX, toScreenY: toScreenY, palette: palette, time: now)
                drawBoatAndHeads(context: &context, size: size, toScreenX: toScreenX, toScreenY: toScreenY, palette: palette, time: now)

                if snapshot.phase == .arrived {
                    drawConfetti(context: &context, size: size, screenOffsetNorm: screenOffsetNorm, time: now)
                }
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
        palette: ThemePalette,
        time: TimeInterval
    ) {
        let waterRect = CGRect(x: -14, y: -14, width: size.width + 28, height: size.height + 28)
        let waterGradient = Gradient(colors: [palette.waterTop, palette.waterMid, palette.waterBot])
        context.fill(
            Path(waterRect),
            with: .linearGradient(waterGradient, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height))
        )

        let rippleSpacing = 0.35
        let firstIdx = Int(floor(windowStartX / rippleSpacing)) - 1
        let lastIdx = Int(ceil((windowStartX + windowWidth) / rippleSpacing)) + 1

        for idx in firstIdx...lastIdx {
            let worldX = Double(idx) * rippleSpacing + sin(time * 1.4 + Double(idx)) * 0.03
            let screenX = CGFloat((worldX - windowStartX) / windowWidth) * size.width
            let lane = Double((abs(idx * 37) % 7) + 1) / 8.0
            let screenY = CGFloat(0.14 + lane * 0.72) * size.height

            var wave = Path()
            if snapshot.theme == .origami {
                wave.move(to: CGPoint(x: screenX - 20, y: screenY))
                wave.addLine(to: CGPoint(x: screenX, y: screenY - 7))
                wave.addLine(to: CGPoint(x: screenX + 20, y: screenY))
            } else {
                wave.move(to: CGPoint(x: screenX - 24, y: screenY))
                wave.addQuadCurve(
                    to: CGPoint(x: screenX + 24, y: screenY),
                    control: CGPoint(x: screenX, y: screenY - 7)
                )
            }
            context.stroke(wave, with: .color(palette.ripple), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }

        let bankHeight = size.height * 0.10
        context.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: bankHeight)), with: .color(palette.grass))
        context.fill(Path(CGRect(x: 0, y: bankHeight - 6, width: size.width, height: 8)), with: .color(palette.bankEdge))
        context.fill(Path(CGRect(x: 0, y: size.height - bankHeight, width: size.width, height: bankHeight)), with: .color(palette.grass))
        context.fill(Path(CGRect(x: 0, y: size.height - bankHeight - 2, width: size.width, height: 8)), with: .color(palette.bankEdge))
    }

    // MARK: - Shore

    private func drawShore(
        context: inout GraphicsContext,
        size: CGSize,
        toScreenX: (Double) -> CGFloat,
        palette: ThemePalette,
        time: TimeInterval
    ) {
        let shoreLeft = toScreenX(snapshot.shoreX)
        guard shoreLeft < size.width + 80 else { return }

        context.fill(Path(CGRect(x: shoreLeft, y: 0, width: max(0, size.width - shoreLeft + 100), height: size.height)), with: .color(palette.sand))
        context.fill(Path(CGRect(x: shoreLeft + 52, y: 0, width: max(0, size.width - shoreLeft + 80), height: size.height)), with: .color(palette.meadow))

        let flowerColors: [Color] = [.pink, .yellow, .orange, .white]
        for i in 0..<max(5, snapshot.gatesPassed * 6) {
            let fx = shoreLeft + 80 + CGFloat((i * 47) % 180)
            let fy = size.height * (0.14 + CGFloat(i % 7) * 0.115)
            let bloom = 10 + sin(time * 3 + Double(i)) * 2
            context.fill(
                Path(ellipseIn: CGRect(x: fx - bloom / 2, y: fy - bloom / 2, width: bloom, height: bloom)),
                with: .color(flowerColors[i % flowerColors.count])
            )
        }
    }

    // MARK: - River Rocks

    private func drawRocks(
        context: inout GraphicsContext,
        size: CGSize,
        toScreenX: (Double) -> CGFloat,
        toScreenY: (Double) -> CGFloat,
        palette: ThemePalette,
        time: TimeInterval
    ) {
        for rock in snapshot.rocks {
            let rx = toScreenX(rock.x)
            guard rx > -90 && rx < size.width + 90 else { continue }
            let ry = toScreenY(rock.y)
            let rr = CGFloat(rock.radius) * size.height

            // Animated water foam ring around rock
            let foam = CGFloat(1.0 + 0.08 * sin(time * 3.5 + Double(rock.id)))
            let foamRect = CGRect(x: rx - rr * 1.24 * foam, y: ry - rr * 0.88 * foam + 3, width: rr * 2.48 * foam, height: rr * 1.76 * foam)
            context.stroke(Path(ellipseIn: foamRect), with: .color(.white.opacity(0.58)), lineWidth: 3)

            // Main rock body + highlight
            let bodyRect = CGRect(x: rx - rr * 1.08, y: ry - rr * 0.82, width: rr * 2.16, height: rr * 1.64)
            context.fill(Path(ellipseIn: bodyRect), with: .color(palette.rock))
            let hiRect = CGRect(x: rx - rr * 0.72, y: ry - rr * 0.56, width: rr * 1.05, height: rr * 0.72)
            context.fill(Path(ellipseIn: hiRect), with: .color(palette.rockHighlight))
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
        palette: ThemePalette,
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
                let glowWidth: CGFloat = 46 + CGFloat(pulse * 16)
                context.fill(
                    Path(roundedRect: CGRect(x: gx - glowWidth / 2, y: topY, width: glowWidth, height: height), cornerRadius: glowWidth / 2),
                    with: .color(Color.yellow.opacity(0.32 + pulse * 0.24))
                )
                context.fill(
                    Path(roundedRect: CGRect(x: gx - 10, y: topY + 6, width: 20, height: max(10, height - 12)), cornerRadius: 10),
                    with: .color(Color.white.opacity(0.55 + pulse * 0.3))
                )
            case .passed:
                context.fill(
                    Path(roundedRect: CGRect(x: gx - 14, y: topY, width: 28, height: height), cornerRadius: 14),
                    with: .color(Color.mint.opacity(0.45))
                )
            case .upcoming:
                context.fill(
                    Path(roundedRect: CGRect(x: gx - 6, y: topY, width: 12, height: height), cornerRadius: 6),
                    with: .color(Color.white.opacity(0.24))
                )
            case .missed:
                context.fill(
                    Path(roundedRect: CGRect(x: gx - 5, y: topY, width: 10, height: height), cornerRadius: 5),
                    with: .color(Color.white.opacity(0.10))
                )
            }

            let postColor: Color = {
                switch gate.status {
                case .glowing: return palette.postGlow
                case .passed: return palette.postPassed
                case .upcoming: return palette.postUpcoming
                case .missed: return Color.gray.opacity(0.55)
                }
            }()

            for py in [topY, bottomY] {
                let rect = CGRect(x: gx - 14, y: py - 14, width: 28, height: 28)
                let shape = snapshot.theme == .woodtoy
                    ? Path(roundedRect: rect, cornerRadius: 8)
                    : Path(ellipseIn: rect)
                context.fill(shape, with: .color(postColor))
                context.stroke(shape, with: .color(.white.opacity(0.9)), lineWidth: 3)
            }
        }
    }

    // MARK: - Boat & Two Big Bobbleheads

    private func drawBoatAndHeads(
        context: inout GraphicsContext,
        size: CGSize,
        toScreenX: (Double) -> CGFloat,
        toScreenY: (Double) -> CGFloat,
        palette: ThemePalette,
        time: TimeInterval
    ) {
        let bx = toScreenX(snapshot.boatX)
        let by = toScreenY(snapshot.boatY)
        guard bx > -160 && bx < size.width + 160 else { return }

        let excitedFactor: Double = snapshot.phase == .arrived
            ? 1.3 + Double(snapshot.gatesPassed) * 0.4
            : 1.0 + min(1.5, snapshot.surgeEnergy * 1.1)

        var boatContext = context
        boatContext.translateBy(x: bx, y: by)
        boatContext.rotate(by: Angle(radians: snapshot.boatHeading))

        boatContext.fill(Path(ellipseIn: CGRect(x: -74, y: -32, width: 154, height: 74)), with: .color(.black.opacity(0.14)))

        var hull = Path()
        if snapshot.theme == .origami {
            hull.move(to: CGPoint(x: 78, y: 0))
            hull.addLine(to: CGPoint(x: -48, y: -36))
            hull.addLine(to: CGPoint(x: -66, y: 0))
            hull.addLine(to: CGPoint(x: -48, y: 36))
            hull.closeSubpath()
        } else if snapshot.theme == .woodtoy {
            hull.addRoundedRect(in: CGRect(x: -64, y: -36, width: 132, height: 72), cornerSize: CGSize(width: 32, height: 32))
        } else {
            hull.move(to: CGPoint(x: 78, y: 0))
            hull.addQuadCurve(to: CGPoint(x: -54, y: -36), control: CGPoint(x: 22, y: -42))
            hull.addLine(to: CGPoint(x: -66, y: -24))
            hull.addLine(to: CGPoint(x: -66, y: 24))
            hull.addLine(to: CGPoint(x: -54, y: 36))
            hull.addQuadCurve(to: CGPoint(x: 78, y: 0), control: CGPoint(x: 22, y: 42))
            hull.closeSubpath()
        }

        boatContext.fill(hull, with: .color(palette.hull))
        boatContext.stroke(hull, with: .color(palette.hullStroke), lineWidth: 4)

        boatContext.fill(Path(ellipseIn: CGRect(x: -48, y: -23, width: 92, height: 46)), with: .color(palette.deck))

        let steerBob = sin(time * 3.1 * excitedFactor) * 0.14 * excitedFactor
        let steerHeadAngle = steerBob + snapshot.steerInput * 0.42

        let timeSinceGust = max(0, snapshot.elapsedTime - snapshot.lastGustTime)
        let gustNod = timeSinceGust < 0.55 ? sin(timeSinceGust * .pi / 0.55) * 0.48 : 0.0
        let windBob = sin(time * 3.7 * excitedFactor + 1.5) * 0.14 * excitedFactor
        let windHeadAngle = windBob + gustNod

        drawSmileyHead(context: boatContext, center: CGPoint(x: 16, y: -22), radius: 31, angle: steerHeadAngle, tint: Color(red: 1.0, green: 0.86, blue: 0.35), cheekColor: Color.orange.opacity(0.45), excited: excitedFactor > 1.35)
        drawSmileyHead(context: boatContext, center: CGPoint(x: 12, y: 24), radius: 29, angle: windHeadAngle, tint: Color(red: 1.0, green: 0.90, blue: 0.45), cheekColor: Color.pink.opacity(0.42), excited: excitedFactor > 1.35 || timeSinceGust < 0.55)
    }

    private func drawSmileyHead(context: GraphicsContext, center: CGPoint, radius: CGFloat, angle: Double, tint: Color, cheekColor: Color, excited: Bool) {
        var ctx = context
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: Angle(radians: angle))

        let circle = Path(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2))
        ctx.fill(circle, with: .color(tint))
        ctx.stroke(circle, with: .color(.white), lineWidth: 3)

        ctx.fill(Path(ellipseIn: CGRect(x: -radius * 0.62, y: 2, width: 10, height: 7)), with: .color(cheekColor))
        ctx.fill(Path(ellipseIn: CGRect(x: radius * 0.28, y: 2, width: 10, height: 7)), with: .color(cheekColor))

        let eyeColor = Color(red: 0.20, green: 0.16, blue: 0.14)
        ctx.fill(Path(ellipseIn: CGRect(x: -11, y: -11, width: 7, height: 8)), with: .color(eyeColor))
        ctx.fill(Path(ellipseIn: CGRect(x: 4, y: -11, width: 7, height: 8)), with: .color(eyeColor))

        var smile = Path()
        smile.move(to: CGPoint(x: -11, y: 4))
        smile.addQuadCurve(to: CGPoint(x: 11, y: 4), control: CGPoint(x: 0, y: excited ? 18 : 13))
        ctx.stroke(smile, with: .color(eyeColor), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
    }

    // MARK: - Dual-Screen Confetti ("撒花")

    private func drawConfetti(context: inout GraphicsContext, size: CGSize, screenOffsetNorm: Double, time: TimeInterval) {
        let colors: [Color] = [.yellow, .pink, .mint, .orange, .cyan, .purple]
        let span = displayMode == .singleFull ? 2.0 : 1.0
        for i in 0..<64 {
            let seed = Double(i)
            let normX = (sin(seed * 12.9898) * 43758.5453).truncatingRemainder(dividingBy: 2.0)
            let worldNormX = normX < 0 ? normX + 2.0 : normX
            let localX = (worldNormX - screenOffsetNorm) / span
            guard localX >= -0.05 && localX <= 1.05 else { continue }

            let speed = 0.22 + (Double(i % 7) * 0.04)
            let yNorm = (time * speed + seed * 0.13).truncatingRemainder(dividingBy: 1.15) - 0.05
            let cx = CGFloat(localX) * size.width
            let cy = CGFloat(yNorm) * size.height

            var ctx = context
            ctx.translateBy(x: cx, y: cy)
            ctx.rotate(by: Angle(radians: time * 3.0 + seed))
            ctx.fill(Path(CGRect(x: -6, y: -3.5, width: 12, height: 7)), with: .color(colors[i % colors.count]))
        }
    }
}

private struct ThemePalette {
    let waterTop: Color
    let waterMid: Color
    let waterBot: Color
    let ripple: Color
    let grass: Color
    let bankEdge: Color
    let sand: Color
    let meadow: Color
    let hull: Color
    let hullStroke: Color
    let deck: Color
    let rock: Color
    let rockHighlight: Color
    let postUpcoming: Color
    let postGlow: Color
    let postPassed: Color

    static func forTheme(_ theme: RiverTheme) -> ThemePalette {
        switch theme {
        case .storybook:
            return ThemePalette(
                waterTop: Color(red: 0.30, green: 0.76, blue: 0.88),
                waterMid: Color(red: 0.18, green: 0.65, blue: 0.80),
                waterBot: Color(red: 0.25, green: 0.71, blue: 0.84),
                ripple: .white.opacity(0.28),
                grass: Color(red: 0.45, green: 0.77, blue: 0.42),
                bankEdge: Color(red: 0.90, green: 0.83, blue: 0.61),
                sand: Color(red: 0.96, green: 0.87, blue: 0.66),
                meadow: Color(red: 0.46, green: 0.79, blue: 0.42),
                hull: Color(red: 0.83, green: 0.47, blue: 0.23),
                hullStroke: Color(red: 0.54, green: 0.28, blue: 0.12),
                deck: Color(red: 0.95, green: 0.73, blue: 0.47),
                rock: Color(red: 0.50, green: 0.55, blue: 0.56),
                rockHighlight: Color(red: 0.66, green: 0.71, blue: 0.72),
                postUpcoming: Color(red: 0.87, green: 0.53, blue: 0.28),
                postGlow: Color(red: 1.0, green: 0.82, blue: 0.15),
                postPassed: Color(red: 0.33, green: 0.89, blue: 0.64)
            )
        case .origami:
            return ThemePalette(
                waterTop: Color(red: 0.47, green: 0.77, blue: 0.94),
                waterMid: Color(red: 0.35, green: 0.68, blue: 0.89),
                waterBot: Color(red: 0.41, green: 0.73, blue: 0.91),
                ripple: .white.opacity(0.45),
                grass: Color(red: 0.60, green: 0.82, blue: 0.55),
                bankEdge: Color(red: 1.0, green: 0.96, blue: 0.90),
                sand: Color(red: 0.98, green: 0.93, blue: 0.78),
                meadow: Color(red: 0.65, green: 0.85, blue: 0.59),
                hull: Color(red: 1.0, green: 0.98, blue: 0.95),
                hullStroke: Color(red: 0.91, green: 0.35, blue: 0.30),
                deck: Color(red: 1.0, green: 0.89, blue: 0.86),
                rock: Color(red: 0.55, green: 0.60, blue: 0.65),
                rockHighlight: Color(red: 0.72, green: 0.76, blue: 0.81),
                postUpcoming: Color(red: 0.91, green: 0.35, blue: 0.30),
                postGlow: Color(red: 1.0, green: 0.75, blue: 0.18),
                postPassed: Color(red: 0.22, green: 0.79, blue: 0.59)
            )
        case .woodtoy:
            return ThemePalette(
                waterTop: Color(red: 0.54, green: 0.81, blue: 0.83),
                waterMid: Color(red: 0.42, green: 0.74, blue: 0.76),
                waterBot: Color(red: 0.49, green: 0.78, blue: 0.80),
                ripple: Color(red: 1.0, green: 0.98, blue: 0.94).opacity(0.35),
                grass: Color(red: 0.71, green: 0.79, blue: 0.54),
                bankEdge: Color(red: 0.92, green: 0.85, blue: 0.72),
                sand: Color(red: 0.94, green: 0.87, blue: 0.75),
                meadow: Color(red: 0.71, green: 0.79, blue: 0.54),
                hull: Color(red: 0.88, green: 0.62, blue: 0.35),
                hullStroke: Color(red: 0.64, green: 0.40, blue: 0.17),
                deck: Color(red: 0.96, green: 0.84, blue: 0.66),
                rock: Color(red: 0.61, green: 0.55, blue: 0.48),
                rockHighlight: Color(red: 0.75, green: 0.69, blue: 0.62),
                postUpcoming: Color(red: 0.85, green: 0.48, blue: 0.22),
                postGlow: Color(red: 0.96, green: 0.77, blue: 0.26),
                postPassed: Color(red: 0.40, green: 0.72, blue: 0.61)
            )
        }
    }
}
