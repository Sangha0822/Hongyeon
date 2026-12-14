//
//  TiedThread.swift
//  Hongyeon
//

import SwiftUI

// Connected: the same two threads from Partner choice and Invite swing in from their corners and
// tie. From then on the two tips are held together as one knot, so the joined thread hangs and
// sways as one piece, and a blossom wash blooms out behind it like ink on paper.
struct TiedThreadArt: View {
    let leftName: String
    let rightName: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scene = KnotScene()
    @State private var start = Date()
    @State private var knotted = false
    @State private var namesShown = false
    @State private var held: Rope?
    @State private var tugs = 0

    static let tieDelay = 1.8 // seconds from opening until the ends tie

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            Canvas { canvas, size in
                let elapsed = context.date.timeIntervalSince(start)
                let approach = smooth((elapsed - 0.4) / (TiedThreadArt.tieDelay - 0.4))
                scene.update(now: context.date, size: size, approach: approach, knotted: knotted, still: reduceMotion)

                let bloom = reduceMotion ? 1 : smooth((elapsed - TiedThreadArt.tieDelay) / 1.6)
                if knotted { drawWash(in: &canvas, size: size, progress: bloom) }
                for rope in [scene.left, scene.right] { drawThread(rope, in: &canvas) }
                if knotted, let knot = scene.knot { drawKnot(at: knot, in: &canvas) }
            }
        }
        .frame(height: 180)
        .overlay { names }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    guard !reduceMotion else { return }
                    if held == nil, let rope = [scene.left, scene.right].min(by: {
                        $0.tipDistance(to: value.location) < $1.tipDistance(to: value.location)
                    }) {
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
        .sensoryFeedback(.impact(weight: .medium), trigger: knotted)
        .accessibilityHidden(true)
        .task {
            if reduceMotion {
                knotted = true
                namesShown = true
                return
            }
            withAnimation(.easeOut(duration: 0.6)) { namesShown = true }
            try? await Task.sleep(for: .seconds(TiedThreadArt.tieDelay))
            knotted = true
        }
    }

    // Our names sit along each thread near its corner.
    private var names: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack {
                name(leftName)
                    .rotationEffect(.degrees(22))
                    .position(x: size.width * 0.15, y: size.height * 0.16)
                name(rightName)
                    .rotationEffect(.degrees(-22))
                    .position(x: size.width * 0.85, y: size.height * 0.16)
            }
        }
        .opacity(namesShown ? 1 : 0)
        .allowsHitTesting(false)
    }

    private func name(_ text: String) -> some View {
        Text(text)
            .font(Theme.handwrittenFont)
            .foregroundColor(Theme.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: 110)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }

    // Two soft blossom blots, slightly offset, so it reads as watercolour rather than a gradient.
    private func drawWash(in canvas: inout GraphicsContext, size: CGSize, progress: CGFloat) {
        guard progress > 0 else { return }
        let center = scene.knotRest(in: size)
        for (offset, scale, strength) in [(CGPoint(x: 0, y: 6), 1.0, 0.9), (CGPoint(x: -size.width * 0.07, y: -4), 0.55, 0.55)] {
            let width = size.width * 0.72 * scale * progress
            let height = size.height * 0.62 * scale * progress
            let rect = CGRect(x: center.x + offset.x - width / 2, y: center.y + offset.y - height / 2, width: width, height: height)
            canvas.fill(Path(ellipseIn: rect), with: .radialGradient(
                Gradient(colors: [Theme.blossom.opacity(strength), Theme.blossom.opacity(strength * 0.45), Theme.blossom.opacity(0)]),
                center: CGPoint(x: rect.midX, y: rect.midY), startRadius: 0, endRadius: max(width, height) / 2))
        }
    }

    private func drawThread(_ rope: Rope, in canvas: inout GraphicsContext) {
        guard let first = rope.points.first, let tip = rope.points.last else { return }
        var thread = Path()
        thread.move(to: first)
        for index in 1..<rope.points.count {
            let previous = rope.points[index - 1]
            let point = rope.points[index]
            thread.addQuadCurve(to: CGPoint(x: (previous.x + point.x) / 2, y: (previous.y + point.y) / 2),
                                control: previous)
        }
        thread.addLine(to: tip)
        canvas.stroke(thread, with: .color(Theme.accent),
                      style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
        if !knotted {
            canvas.fill(Path(ellipseIn: CGRect(x: tip.x - 2.8, y: tip.y - 2.8, width: 5.6, height: 5.6)),
                        with: .color(Theme.accent))
        }
    }

    // The knot, with two short loose tails hanging from it.
    private func drawKnot(at knot: CGPoint, in canvas: inout GraphicsContext) {
        var tails = Path()
        tails.move(to: CGPoint(x: knot.x - 1, y: knot.y + 2))
        tails.addQuadCurve(to: CGPoint(x: knot.x - 8, y: knot.y + 20), control: CGPoint(x: knot.x - 2, y: knot.y + 12))
        tails.move(to: CGPoint(x: knot.x + 1, y: knot.y + 2))
        tails.addQuadCurve(to: CGPoint(x: knot.x + 9, y: knot.y + 18), control: CGPoint(x: knot.x + 3, y: knot.y + 11))
        canvas.stroke(tails, with: .color(Theme.accent), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        canvas.fill(Path(ellipseIn: CGRect(x: knot.x - 4.6, y: knot.y - 4.6, width: 9.2, height: 9.2)),
                    with: .color(Theme.threadDeep))
    }

    private func smooth(_ t: Double) -> CGFloat {
        let x = min(1, max(0, t))
        return CGFloat(x * x * (3 - 2 * x))
    }
}

// The two threads and the knot between them.
final class KnotScene {
    let left = Rope(side: .left)
    let right = Rope(side: .right)
    private var settledStill = false

    // Where the knot comes to rest: the middle, a little below where the loose ends waited.
    func knotRest(in size: CGSize) -> CGPoint {
        CGPoint(x: size.width * 0.5, y: size.height * 0.66)
    }

    var knot: CGPoint? {
        guard let a = left.points.last, let b = right.points.last else { return nil }
        return CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
    }

    // approach: 0 = tips resting apart, 1 = tips brought together in the middle.
    func update(now: Date, size: CGSize, approach: CGFloat, knotted: Bool, still: Bool) {
        let center = knotRest(in: size)

        if still {
            // Reduce Motion: settle straight into the tied, hanging shape once, then stay put.
            guard !settledStill, knotted else { return }
            for rope in [left, right] {
                rope.restOverride = center
                rope.step(now: now, size: size, still: true)
            }
            var time = now
            for _ in 0..<300 {
                time += 1.0 / 60
                advanceTied(now: time, size: size, breeze: false)
            }
            settledStill = true
            return
        }

        if knotted {
            advanceTied(now: now, size: size, breeze: true)
        } else {
            for rope in [left, right] {
                let base = rope.rest(in: size)
                rope.restOverride = CGPoint(x: base.x + (center.x - base.x) * approach,
                                            y: base.y + (center.y - base.y) * approach)
                rope.springStrength = 0.06 + 0.12 * approach
                rope.step(now: now, size: size, still: false)
            }
        }
    }

    private func advanceTied(now: Date, size: CGSize, breeze: Bool) {
        for rope in [left, right] {
            rope.restOverride = nil
            rope.springStrength = 0 // the knot hangs freely now
            rope.step(now: now, size: size, still: false, breeze: breeze)
        }
        join()
    }

    // Holds the two tips together. A tip under a finger leads; otherwise they meet halfway.
    private func join() {
        guard let a = left.points.last, let b = right.points.last else { return }
        let leftTip = left.points.count - 1, rightTip = right.points.count - 1
        if left.grabbed == leftTip {
            right.setTip(a)
        } else if right.grabbed == rightTip {
            left.setTip(b)
        } else {
            let middle = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
            left.setTip(middle)
            right.setTip(middle)
        }
    }
}

#Preview {
    TiedThreadArt(leftName: "Alex", rightName: "Mina")
        .background(Theme.background)
}
