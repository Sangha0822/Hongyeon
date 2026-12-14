//
//  RopeThread.swift
//  Hongyeon
//

import SwiftUI

// Two threads, one for each of us, drop in from the top corners. Their loose ends almost meet in
// the middle, drift in a light breeze, and follow a finger, springing back when let go. On Invite
// my partner's thread is only a faint dashed outline, and the two ends keep reaching for each other.
//
// Each thread is a small rope simulation (Verlet integration): every point remembers where it was
// last frame, so its speed is the difference. Gravity, the breeze and a soft spring on the loose
// tip move the points, then a few passes pull neighbouring points back to their fixed spacing,
// which is what makes it act like thread.
struct RopeThreadArt: View {
    var partnerIsWaiting = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ropes = [Rope(side: .left), Rope(side: .right)]
    @State private var held: Rope?
    @State private var tugs = 0
    // Until the thread is first touched, a ghost fingertip shows that it can be pulled.
    @AppStorage("hasPlayedWithThread") private var hasPlayed = false
    @State private var demo = GhostTouch()

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            Canvas { canvas, size in
                let ghost = !hasPlayed && !reduceMotion && held == nil
                    ? demo.update(now: context.date, rope: ropes[0], size: size)
                    : nil
                for rope in ropes {
                    rope.step(now: context.date, size: size, still: reduceMotion, reaching: partnerIsWaiting)
                }
                draw(ropes[0], dashed: false, in: &canvas)
                draw(ropes[1], dashed: partnerIsWaiting, in: &canvas)
                if let ghost {
                    drawGhost(ghost, in: &canvas)
                }
            }
        }
        .frame(height: 130)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    guard !reduceMotion else { return }
                    // Wherever the finger lands, the closer thread's loose end follows it.
                    if held == nil, let rope = ropes.min(by: { $0.tipDistance(to: value.location) < $1.tipDistance(to: value.location) }) {
                        demo.cancel()
                        hasPlayed = true
                        rope.grabTip(at: value.location)
                        held = rope
                        tugs += 1
                    }
                    held?.grabPoint = value.location
                }
                .onEnded { _ in
                    if let held {
                        held.grabbed = nil
                        self.held = nil
                        tugs += 1
                    }
                }
        )
        .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: tugs)
        .accessibilityHidden(true)
    }

    private func drawGhost(_ ghost: GhostTouch.Ghost, in canvas: inout GraphicsContext) {
        let ring = Path(ellipseIn: CGRect(x: ghost.point.x - 16, y: ghost.point.y - 16, width: 32, height: 32))
        canvas.fill(ring, with: .color(Theme.textPrimary.opacity(0.10 * ghost.opacity)))
        canvas.stroke(ring, with: .color(Theme.textPrimary.opacity(0.28 * ghost.opacity)), lineWidth: 1.5)
    }

    private func draw(_ rope: Rope, dashed: Bool, in canvas: inout GraphicsContext) {
        guard let first = rope.points.first, let tip = rope.points.last else { return }

        // Smooth curve through the points: each segment bends toward the next midpoint.
        var thread = Path()
        thread.move(to: first)
        for index in 1..<rope.points.count {
            let previous = rope.points[index - 1]
            let point = rope.points[index]
            thread.addQuadCurve(to: CGPoint(x: (previous.x + point.x) / 2, y: (previous.y + point.y) / 2),
                                control: previous)
        }
        thread.addLine(to: tip)

        let dot = Path(ellipseIn: CGRect(x: tip.x - 2.8, y: tip.y - 2.8, width: 5.6, height: 5.6))
        if dashed {
            canvas.stroke(thread, with: .color(Theme.blush),
                          style: StrokeStyle(lineWidth: 1.4, lineCap: .round, dash: [3, 4]))
            canvas.stroke(dot, with: .color(Theme.blush), lineWidth: 1)
        } else {
            canvas.stroke(thread, with: .color(Theme.accent),
                          style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
            canvas.fill(dot, with: .color(Theme.accent))
        }
    }
}

// A translucent fingertip that shows the thread can be pulled: it appears by my thread's loose
// end, draws it a little left and up, lets go so it swings back toward the other thread, then fades.
// Every 8 seconds.
final class GhostTouch {
    struct Ghost {
        let point: CGPoint
        let opacity: Double
    }

    private var start: Date?
    private var holding = false

    // Moves the ghost (and, while it pulls, the rope's tip) for this moment; nil when hidden.
    func update(now: Date, rope: Rope, size: CGSize) -> Ghost? {
        if start == nil { start = now }
        let elapsed = now.timeIntervalSince(start!) - 1.5
        guard elapsed >= 0 else { return nil }

        let t = elapsed.truncatingRemainder(dividingBy: 8)
        let rest = rope.rest(in: size)
        // A little left and up, so on release it swings back toward the other thread, as if chasing it.
        let pulled = CGPoint(x: rest.x - size.width * 0.2, y: rest.y - size.height * 0.16)

        switch t {
        case ..<0.4:
            release(rope)
            return Ghost(point: rest, opacity: t / 0.4)
        case ..<1.4:
            let progress = (t - 0.4) / 1.0
            let eased = CGFloat(progress * progress * (3 - 2 * progress))
            let point = CGPoint(x: rest.x + (pulled.x - rest.x) * eased, y: rest.y + (pulled.y - rest.y) * eased)
            if !holding {
                rope.grabTip(at: point)
                holding = true
            }
            rope.grabPoint = point
            return Ghost(point: point, opacity: 1)
        case ..<2.0:
            release(rope)
            return Ghost(point: pulled, opacity: 1 - (t - 1.4) / 0.6)
        default:
            release(rope)
            return nil
        }
    }

    // The user took over: stop without letting go of their hold.
    func cancel() {
        holding = false
        start = nil
    }

    private func release(_ rope: Rope) {
        guard holding else { return }
        rope.grabbed = nil
        holding = false
    }
}

final class Rope {
    enum Side { case left, right }

    let side: Side
    private let count = 22
    var points: [CGPoint] = []
    private var previous: [CGPoint] = []
    private var segment: CGFloat = 0
    private var size: CGSize = .zero
    private var lastTime: Date?
    var grabbed: Int?
    var grabPoint: CGPoint = .zero
    private var reach: CGFloat = 0 // 0 = resting apart, 1 = tips almost touching
    var restOverride: CGPoint?      // set by a scene that steers where the tip rests
    var springStrength: CGFloat = 0.06

    init(side: Side) {
        self.side = side
    }

    // Tied just off the screen at the top corner.
    func anchor(in size: CGSize) -> CGPoint {
        CGPoint(x: side == .left ? -6 : size.width + 6, y: size.height * 0.08)
    }

    // Where the loose tip rests: beside the middle, leaving a small gap to the other tip.
    // Reaching moves it toward the middle and lifts it a little, as if leaning in.
    func rest(in size: CGSize, reach: CGFloat = 0) -> CGPoint {
        let inward = size.width * 0.035 * reach
        return CGPoint(x: size.width * (side == .left ? 0.46 : 0.54) + (side == .left ? inward : -inward),
                       y: size.height * (0.74 - 0.06 * reach))
    }

    // On Invite the ends lean in and ease back, about every five seconds.
    static func reach(at time: Double) -> CGFloat {
        CGFloat(0.5 - 0.5 * cos(time * 1.2))
    }

    func step(now: Date, size: CGSize, still: Bool, reaching: Bool = false, breeze: Bool = true) {
        if size != self.size || points.isEmpty {
            reset(size: size)
            // Let it settle into its resting curve before the first frame.
            for _ in 0..<240 {
                advance(dt: 1.0 / 60, time: 0, breeze: false)
            }
        }
        guard !still else { return }
        let dt = min(1.0 / 30, lastTime.map { now.timeIntervalSince($0) } ?? 1.0 / 60)
        lastTime = now
        let time = now.timeIntervalSinceReferenceDate
        reach = reaching ? Rope.reach(at: time) : 0
        advance(dt: dt, time: time, breeze: breeze)
    }

    func tipDistance(to location: CGPoint) -> CGFloat {
        points.last.map { distance($0, location) } ?? .infinity
    }

    // Moves the loose end without changing its speed (used to hold two tips together as a knot).
    func setTip(_ point: CGPoint) {
        points[count - 1] = point
    }

    // The loose end starts following the finger.
    func grabTip(at location: CGPoint) {
        grabbed = count - 1
        grabPoint = location
    }

    private func reset(size: CGSize) {
        self.size = size
        let start = anchor(in: size)
        let end = rest(in: size)
        segment = distance(start, end) * 1.12 / CGFloat(count - 1) // a little longer, so it curves
        points = (0..<count).map { index in
            let t = CGFloat(index) / CGFloat(count - 1)
            return CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t)
        }
        previous = points
    }

    private func advance(dt: Double, time: Double, breeze: Bool) {
        let start = anchor(in: size)
        let end = restOverride ?? rest(in: size, reach: reach)
        let tip = count - 1
        let dt2 = CGFloat(dt * dt)
        let gravity = size.height * 2.0
        // The two threads sway slightly out of step, so they never move as one.
        let phase = side == .left ? 0.0 : 1.7
        let wind = breeze ? CGFloat(sin(time * 0.9 + phase)) * size.height * 0.35 : 0

        for index in points.indices where index != grabbed {
            let point = points[index]
            let velocity = CGPoint(x: (point.x - previous[index].x) * 0.985, y: (point.y - previous[index].y) * 0.985)
            previous[index] = point
            points[index] = CGPoint(x: point.x + velocity.x + wind * dt2, y: point.y + velocity.y + gravity * dt2)
        }
        // A soft spring draws the loose tip back toward its resting spot.
        if grabbed != tip {
            points[tip].x += (end.x - points[tip].x) * springStrength
            points[tip].y += (end.y - points[tip].y) * springStrength
        }
        // The held tip glides after the finger rather than jumping to it; keeping its last
        // position makes the release swing naturally.
        if let grabbed {
            previous[grabbed] = points[grabbed]
            points[grabbed].x += (grabPoint.x - points[grabbed].x) * 0.35
            points[grabbed].y += (grabPoint.y - points[grabbed].y) * 0.35
        }
        let held = grabbed.map { points[$0] }

        for _ in 0..<24 {
            pin(0, at: start)
            if let grabbed, let held { points[grabbed] = held }

            for index in 0..<tip {
                let a = points[index], b = points[index + 1]
                let gap = max(0.0001, distance(a, b))
                let pull = (gap - segment) / gap * 0.5
                let shift = CGPoint(x: (b.x - a.x) * pull, y: (b.y - a.y) * pull)
                points[index].x += shift.x
                points[index].y += shift.y
                points[index + 1].x -= shift.x
                points[index + 1].y -= shift.y
            }
        }
        pin(0, at: start)
    }

    private func pin(_ index: Int, at point: CGPoint) {
        points[index] = point
        previous[index] = point
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }
}

#Preview {
    VStack(spacing: 40) {
        RopeThreadArt()
        RopeThreadArt(partnerIsWaiting: true)
    }
    .background(Theme.background)
}
