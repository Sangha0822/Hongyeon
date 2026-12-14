//
//  RopeThread.swift
//  Hongyeon
//

import SwiftUI

// A slack red thread that hangs between two ends, sways a little, and swings back when tugged.
// On Invite only my end is tied; the other end hangs loose, waiting.
//
// A small rope simulation (Verlet integration): each point remembers where it was last frame,
// so its speed is the difference. Gravity and a light breeze move the points, then a few passes
// pull neighbouring points back to their fixed spacing, which is what makes it act like thread.
struct RopeThreadArt: View {
    var isOtherEndLoose = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rope = Rope()
    @State private var tugs = 0

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            Canvas { canvas, size in
                rope.step(now: context.date, size: size, looseEnd: isOtherEndLoose, still: reduceMotion)
                draw(in: &canvas, size: size)
            }
        }
        .frame(height: 120)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    guard !reduceMotion else { return }
                    if rope.grabbed == nil, rope.grab(near: value.location) {
                        tugs += 1
                    }
                    rope.grabPoint = value.location
                }
                .onEnded { _ in
                    if rope.grabbed != nil {
                        rope.grabbed = nil
                        tugs += 1
                    }
                }
        )
        .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: tugs)
        .accessibilityHidden(true)
    }

    private func draw(in canvas: inout GraphicsContext, size: CGSize) {
        guard let first = rope.points.first, let last = rope.points.last else { return }
        let style = StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round)

        // Smooth curve through the points: each segment bends toward the next midpoint.
        var thread = Path()
        thread.move(to: first)
        for index in 1..<rope.points.count {
            let previous = rope.points[index - 1]
            let point = rope.points[index]
            thread.addQuadCurve(to: CGPoint(x: (previous.x + point.x) / 2, y: (previous.y + point.y) / 2),
                                control: previous)
        }
        thread.addLine(to: last)

        // The thread carries on off the screen edges from each tied end.
        var tails = Path()
        tails.move(to: CGPoint(x: -4, y: first.y + 6))
        tails.addQuadCurve(to: first, control: CGPoint(x: first.x * 0.5, y: first.y + 4))
        if !isOtherEndLoose {
            tails.move(to: last)
            tails.addQuadCurve(to: CGPoint(x: size.width + 4, y: last.y - 6),
                               control: CGPoint(x: (last.x + size.width) / 2, y: last.y - 4))
        }

        canvas.stroke(tails, with: .color(Theme.accent), style: style)
        canvas.stroke(thread, with: .color(Theme.accent), style: style)

        for end in isOtherEndLoose ? [first] : [first, last] {
            canvas.fill(Path(ellipseIn: CGRect(x: end.x - 4.5, y: end.y - 4.5, width: 9, height: 9)),
                        with: .color(Theme.accent))
        }
    }
}

final class Rope {
    private let count = 26
    var points: [CGPoint] = []
    private var previous: [CGPoint] = []
    private var segment: CGFloat = 0
    private var size: CGSize = .zero
    private var lastTime: Date?
    var grabbed: Int?
    var grabPoint: CGPoint = .zero

    func step(now: Date, size: CGSize, looseEnd: Bool, still: Bool) {
        if size != self.size || points.isEmpty {
            reset(size: size, looseEnd: looseEnd)
            // Let it settle into its hanging shape before the first frame.
            for _ in 0..<240 {
                advance(dt: 1.0 / 60, time: 0, looseEnd: looseEnd, breeze: false)
            }
        }
        guard !still else { return }
        let dt = min(1.0 / 30, lastTime.map { now.timeIntervalSince($0) } ?? 1.0 / 60)
        lastTime = now
        advance(dt: dt, time: now.timeIntervalSinceReferenceDate, looseEnd: looseEnd, breeze: true)
    }

    // Picks up the point closest to the finger, if the finger is near the thread.
    func grab(near location: CGPoint) -> Bool {
        guard let closest = points.indices.min(by: { distance(points[$0], location) < distance(points[$1], location) }),
              distance(points[closest], location) < 44, closest != 0 else { return false }
        grabbed = closest
        return true
    }

    private func anchors(looseEnd: Bool) -> (CGPoint, CGPoint) {
        if looseEnd {
            return (CGPoint(x: size.width * 0.3, y: size.height * 0.14), .zero)
        }
        return (CGPoint(x: size.width * 0.09, y: size.height * 0.26),
                CGPoint(x: size.width * 0.91, y: size.height * 0.22))
    }

    private func reset(size: CGSize, looseEnd: Bool) {
        self.size = size
        let (start, end) = anchors(looseEnd: looseEnd)
        let length = looseEnd ? size.height * 0.8 : distance(start, end) * 1.16 // longer than the gap, so it sags
        segment = length / CGFloat(count - 1)
        points = (0..<count).map { index in
            let t = CGFloat(index) / CGFloat(count - 1)
            return looseEnd ? CGPoint(x: start.x + t * 30, y: start.y + t * length * 0.9)
                            : CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t)
        }
        previous = points
    }

    private func advance(dt: Double, time: Double, looseEnd: Bool, breeze: Bool) {
        let (start, end) = anchors(looseEnd: looseEnd)
        let dt2 = CGFloat(dt * dt)
        let gravity = size.height * 2.2
        let wind = breeze ? CGFloat(sin(time * 0.9)) * size.height * (looseEnd ? 0.5 : 0.25) : 0

        for index in points.indices where index != grabbed {
            let point = points[index]
            let velocity = CGPoint(x: (point.x - previous[index].x) * 0.985, y: (point.y - previous[index].y) * 0.985)
            previous[index] = point
            points[index] = CGPoint(x: point.x + velocity.x + wind * dt2, y: point.y + velocity.y + gravity * dt2)
        }
        // The held point follows the finger; keeping its last position makes the release swing naturally.
        if let grabbed {
            previous[grabbed] = points[grabbed]
            points[grabbed] = grabPoint
        }

        for _ in 0..<24 {
            pin(0, at: start)
            if !looseEnd { pin(count - 1, at: end) }
            if let grabbed { points[grabbed] = grabPoint }

            for index in 0..<(count - 1) {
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
        if !looseEnd { pin(count - 1, at: end) }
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
        RopeThreadArt(isOtherEndLoose: true)
    }
    .background(Theme.background)
}
