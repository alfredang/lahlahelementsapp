import SwiftUI

/// A living Bohr model: electrons circle a nucleus of protons and neutrons, one tilted ring per shell.
/// Drag to turn it. `flat` lays the rings down into the classic shell diagram.
struct AtomView: View {
    let element: Element
    var flat = false
    var interactive = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var turn = CGSize.zero
    @GestureState private var drag = CGSize.zero

    var body: some View {
        AtomCanvas(element: element, flatness: flat ? 1 : 0, yaw: (turn.width + drag.width) / 110,
                   pitch: (turn.height + drag.height) / 110, paused: reduceMotion)
            .animation(.smooth(duration: 0.9), value: flat)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 6)
                .updating($drag) { value, state, _ in state = value.translation }
                .onEnded { value in
                    turn.width += value.translation.width
                    turn.height += value.translation.height
                }, isEnabled: interactive && !flat)
            .accessibilityElement()
            .accessibilityLabel("Animated model of a \(element.name.lowercased()) atom")
            .accessibilityValue("Electrons per shell: \(element.shells.map(String.init).joined(separator: ", "))")
    }
}

private struct AtomCanvas: View, @preconcurrency Animatable {
    let element: Element
    var flatness: Double
    let yaw: Double
    let pitch: Double
    let paused: Bool

    var animatableData: Double {
        get { flatness }
        set { flatness = newValue }
    }

    private struct Point3 { var x, y, z: Double }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: paused)) { timeline in
            // A small number, so the trigonometry keeps its precision.
            let time = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 86_400)
            Canvas { context, size in draw(&context, size, paused ? 4 : time) }
        }
    }

    private func draw(_ context: inout GraphicsContext, _ size: CGSize, _ time: Double) {
        let radius = min(size.width, size.height) / 2 * 0.92
        let centre = CGPoint(x: size.width / 2, y: size.height / 2)
        let count = element.shells.count
        let nucleus = radius * (count == 1 ? 0.2 : 0.15 + 0.012 * Double(count))
        let upright = 1 - flatness
        let spin = (yaw + time * 0.12) * upright, tip = (pitch + 0.35) * upright

        func project(_ shell: Int, _ angle: Double) -> (CGPoint, Double) {
            let r = nucleus * 1.35 + (radius - nucleus * 1.35) * Double(shell + 1) / Double(count)
            var p = Point3(x: cos(angle) * r, y: sin(angle) * r, z: 0)
            // Each shell has its own tilt, spread evenly around the nucleus.
            let tilt = (1.05 + 0.18 * Double(shell % 3)) * upright, swing = Double(shell) * 2.4 * upright
            p = rotateX(p, tilt); p = rotateZ(p, swing)
            p = rotateY(p, spin); p = rotateX(p, tip)
            let scale = 1 + p.z / (radius * 5)
            return (CGPoint(x: centre.x + p.x * scale, y: centre.y + p.y * scale), p.z)
        }

        // Rings: the far half goes behind the nucleus, the near half in front.
        var far = Path(), near = Path()
        for shell in 0..<count {
            var last = project(shell, 0)
            for step in 1...72 {
                let next = project(shell, Double(step) / 72 * 2 * .pi)
                if last.1 + next.1 < 0 { far.move(to: last.0); far.addLine(to: next.0) }
                else { near.move(to: last.0); near.addLine(to: next.0) }
                last = next
            }
        }
        // Electrons, each with a short fading tail.
        var dots: [(CGPoint, Double, Double)] = []
        let electron = max(2.4, radius * (count > 4 ? 0.026 : 0.036))
        for (shell, electrons) in element.shells.enumerated() {
            let speed = (0.9 - 0.09 * Double(shell)) * (shell.isMultiple(of: 2) ? 1 : -1)
            for index in 0..<electrons {
                let angle = Double(index) / Double(electrons) * 2 * .pi + time * speed
                for tail in 0..<4 {
                    let (point, depth) = project(shell, angle - Double(tail) * 0.05 * (speed < 0 ? -1 : 1))
                    dots.append((point, depth, Double(tail)))
                }
            }
        }

        let ring = Theme.ember
        func paint(_ dot: (CGPoint, Double, Double)) {
            let r = electron * (1 + dot.1 / (radius * 3)) * (1 - dot.2 * 0.18)
            let rect = CGRect(x: dot.0.x - r, y: dot.0.y - r, width: r * 2, height: r * 2)
            if dot.2 == 0 {
                context.fill(Path(ellipseIn: rect.insetBy(dx: -r * 0.9, dy: -r * 0.9)), with: .color(ring.opacity(0.18)))
                context.fill(Path(ellipseIn: rect), with: .color(Theme.ink))
            } else {
                context.fill(Path(ellipseIn: rect), with: .color(ring.opacity(0.5 / dot.2)))
            }
        }

        let glow = nucleus * (2.6 + 0.15 * sin(time * 1.6))
        context.fill(Path(ellipseIn: CGRect(x: centre.x - glow, y: centre.y - glow, width: glow * 2, height: glow * 2)),
                     with: .radialGradient(Gradient(colors: [element.category.color.opacity(0.55), element.category.color.opacity(0)]),
                                           center: centre, startRadius: 0, endRadius: glow))
        context.stroke(far, with: .color(ring.opacity(0.28)), lineWidth: 1.2)
        dots.filter { $0.1 < 0 }.forEach(paint)
        drawNucleus(&context, centre, nucleus, time)
        context.stroke(near, with: .color(ring.opacity(0.75)), lineWidth: 1.6)
        dots.filter { $0.1 >= 0 }.forEach(paint)
    }

    private func drawNucleus(_ context: inout GraphicsContext, _ centre: CGPoint, _ radius: Double, _ time: Double) {
        let protons = element.number, total = max(1, Int(element.mass.rounded()))
        // Up to 48 balls, keeping the true share of protons and neutrons.
        let shown = min(total, 48)
        let ball = shown == 1 ? radius * 0.7 : radius * 1.15 / pow(Double(shown), 1 / 3)
        var balls: [(Point3, Bool)] = []
        var carried = 0
        for index in 0..<shown {
            let share = (index + 1) * protons / total
            let isProton = share > carried || total == 1
            if isProton { carried = share }
            let y = shown == 1 ? 0 : 1 - 2 * (Double(index) + 0.5) / Double(shown)
            let ringRadius = sqrt(max(0, 1 - y * y)), angle = Double(index) * 2.399963
            let depth = shown == 1 ? 0 : radius * (index.isMultiple(of: 3) ? 0.45 : 0.85)
            var p = Point3(x: cos(angle) * ringRadius * depth, y: y * depth, z: sin(angle) * ringRadius * depth)
            p = rotateY(p, yaw + time * 0.4); p = rotateX(p, pitch + 0.3)
            balls.append((p, isProton))
        }
        for (p, isProton) in balls.sorted(by: { $0.0.z < $1.0.z }) {
            let light = 0.72 + 0.28 * (p.z / radius + 1) / 2
            let base: (Double, Double, Double) = isProton ? (0.91, 0.455, 0.231) : (0.63, 0.60, 0.55)
            let rect = CGRect(x: centre.x + p.x - ball, y: centre.y + p.y - ball, width: ball * 2, height: ball * 2)
            context.fill(Path(ellipseIn: rect), with: .color(Color(red: base.0 * light, green: base.1 * light, blue: base.2 * light)))
            context.fill(Path(ellipseIn: CGRect(x: rect.minX + ball * 0.4, y: rect.minY + ball * 0.35, width: ball * 0.6, height: ball * 0.5)),
                         with: .color(.white.opacity(0.35 * light)))
        }
    }

    private func rotateX(_ p: Point3, _ a: Double) -> Point3 { Point3(x: p.x, y: p.y * cos(a) - p.z * sin(a), z: p.y * sin(a) + p.z * cos(a)) }
    private func rotateY(_ p: Point3, _ a: Double) -> Point3 { Point3(x: p.x * cos(a) + p.z * sin(a), y: p.y, z: -p.x * sin(a) + p.z * cos(a)) }
    private func rotateZ(_ p: Point3, _ a: Double) -> Point3 { Point3(x: p.x * cos(a) - p.y * sin(a), y: p.x * sin(a) + p.y * cos(a), z: p.z) }
}
