//
//  HeartShower.swift
//  Hongyeon
//

import SwiftUI

// What I see when my partner's nudge arrives while the app is open, or when I open it from the
// notification: the heart jar fills up, signed with their name, then fades away.
struct HeartShower: View {
    let nudge: IncomingNudge
    let onFinished: () -> Void

    @State private var shown = false

    var body: some View {
        GeometryReader { geometry in
            JarCard(nudge: nudge, screenHeight: geometry.size.height)
                .opacity(shown ? 1 : 0)
                .position(x: geometry.size.width / 2, y: geometry.size.height * 0.42)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        // Restarts when more hearts join, so the jar stays until the last ones have landed.
        .task(id: nudge.count) {
            withAnimation(.easeIn(duration: 0.2)) { shown = true }
            // The hearts take about 2.6s to land, then the jar stays a moment.
            try? await Task.sleep(for: .seconds(3.8))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.5)) { shown = false }
            try? await Task.sleep(for: .seconds(0.9))
            guard !Task.isCancelled else { return }
            onFinished()
        }
        .onAppear {
            UIAccessibility.post(notification: .announcement, argument: accessibilityText)
        }
    }

    private var accessibilityText: String {
        nudge.count > 1 ? "\(nudge.from) sent you \(nudge.count) hearts" : "\(nudge.from) sent you a heart"
    }
}

// A heart outline draws itself, then the hearts fly up into it one by one and it fills like a
// jar, counting up as each one lands.
private struct JarCard: View {
    let nudge: IncomingNudge
    let screenHeight: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var outline: CGFloat = 0
    @State private var flying: [JarFlyer] = []
    @State private var sent = 0      // hearts already flying or landed
    @State private var landed = 0    // hearts in the jar, shown as the count
    @State private var fill: CGFloat = 0 // never goes down, even when more hearts join
    @State private var nextID = 0

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Rectangle()
                    .fill(Theme.accent.opacity(0.85))
                    .frame(height: 150 * fill)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .mask(HeartShape())
                    .animation(.spring(response: 0.35, dampingFraction: 0.6), value: fill)
                HeartShape()
                    .trim(from: 0, to: outline)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                ForEach(flying) { flyer in
                    FlyingHeart(startX: flyer.startX, startY: screenHeight * 0.6)
                }
            }
            .frame(width: 170, height: 150)
            .keyframeAnimator(initialValue: 1.0, trigger: landed) { content, scale in
                content.scaleEffect(scale)
            } keyframes: { _ in
                SpringKeyframe(1.06, duration: 0.08)
                SpringKeyframe(1.0, spring: .bouncy)
            }
            .padding(.bottom, 8)

            if nudge.count > 1 {
                Text("×\(landed)")
                    .font(Theme.bigNumberFont)
                    .foregroundColor(Theme.textPrimary)
                    .contentTransition(.numericText(value: Double(landed)))
                    .animation(.snappy, value: landed)
            }
            Text("from \(nudge.from)")
                .font(Theme.nameEntryFont)
                .foregroundColor(Theme.accent)
        }
        .task {
            if !reduceMotion {
                withAnimation(.easeInOut(duration: 0.6)) { outline = 1 }
            } else {
                outline = 1
            }
            launch(nudge.count)
        }
        .onChange(of: nudge.count) { _, newCount in
            launch(newCount - sent)
        }
    }

    // Sends `hearts` into the jar; a big batch flies at most 20, each worth its share.
    private func launch(_ hearts: Int) {
        guard hearts > 0 else { return }
        sent += hearts
        if reduceMotion {
            landed += hearts
            fill = 1
            return
        }
        let flyers = min(hearts, 20)
        for index in 0..<flyers {
            let worth = hearts / flyers + (index < hearts % flyers ? 1 : 0)
            let flyer = JarFlyer(id: nextID, startX: .random(in: -150...150))
            nextID += 1
            Task {
                try? await Task.sleep(for: .seconds(0.5 + 1.4 * Double(index) / Double(flyers)))
                flying.append(flyer)
                try? await Task.sleep(for: .seconds(0.7))
                flying.removeAll { $0.id == flyer.id }
                landed += worth
                fill = max(fill, CGFloat(landed) / CGFloat(sent))
            }
        }
    }
}

private struct JarFlyer: Identifiable {
    let id: Int
    let startX: CGFloat
}

private struct FlyingHeart: View {
    let startX: CGFloat
    let startY: CGFloat
    @State private var flown = false

    var body: some View {
        Image(systemName: "heart.fill")
            .font(.system(size: 26))
            .foregroundColor(Theme.accent)
            .scaleEffect(flown ? 0.5 : 1)
            .offset(x: flown ? 0 : startX, y: flown ? 10 : startY)
            .accessibilityHidden(true)
            .onAppear {
                withAnimation(.easeIn(duration: 0.7)) { flown = true }
            }
    }
}

// A classic rounded heart, used as the jar.
private struct HeartShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        let bottom = CGPoint(x: rect.midX, y: rect.maxY)
        var path = Path()
        path.move(to: bottom)
        path.addCurve(to: CGPoint(x: rect.minX, y: rect.minY + h * 0.3),
                      control1: CGPoint(x: rect.midX - w * 0.12, y: rect.minY + h * 0.86),
                      control2: CGPoint(x: rect.minX, y: rect.minY + h * 0.58))
        path.addArc(center: CGPoint(x: rect.minX + w / 4, y: rect.minY + h * 0.3), radius: w / 4,
                    startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        path.addArc(center: CGPoint(x: rect.minX + w * 3 / 4, y: rect.minY + h * 0.3), radius: w / 4,
                    startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        path.addCurve(to: bottom,
                      control1: CGPoint(x: rect.maxX, y: rect.minY + h * 0.58),
                      control2: CGPoint(x: rect.midX + w * 0.12, y: rect.minY + h * 0.86))
        return path
    }
}

#Preview {
    ZStack {
        Theme.background.ignoresSafeArea()
        HeartShower(nudge: IncomingNudge(count: 12, from: "Alex")) {}
    }
}
