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
        .task {
            withAnimation(.easeIn(duration: 0.2)) { shown = true }
            // The jar fills for about 2.6s, then stays a moment.
            try? await Task.sleep(for: .seconds(3.8))
            withAnimation(.easeOut(duration: 0.5)) { shown = false }
            try? await Task.sleep(for: .seconds(0.9))
            // Replaced by a newer nudge: that one clears itself when it's done.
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
    @State private var arrived = 0

    // A long combo still flies at most 20, each worth its share of the count.
    private var flyerCount: Int { min(nudge.count, 20) }
    private var countSoFar: Int {
        Int((Double(nudge.count) * Double(arrived) / Double(flyerCount)).rounded())
    }

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                Rectangle()
                    .fill(Theme.accent.opacity(0.85))
                    .frame(height: 150 * CGFloat(arrived) / CGFloat(flyerCount))
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .mask(HeartShape())
                    .animation(.spring(response: 0.35, dampingFraction: 0.6), value: arrived)
                HeartShape()
                    .trim(from: 0, to: outline)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                ForEach(flying) { flyer in
                    FlyingHeart(startX: flyer.startX, startY: screenHeight * 0.6)
                }
            }
            .frame(width: 170, height: 150)
            .keyframeAnimator(initialValue: 1.0, trigger: arrived) { content, scale in
                content.scaleEffect(scale)
            } keyframes: { _ in
                SpringKeyframe(1.06, duration: 0.08)
                SpringKeyframe(1.0, spring: .bouncy)
            }
            .padding(.bottom, 8)

            if nudge.count > 1 {
                Text("×\(countSoFar)")
                    .font(Theme.bigNumberFont)
                    .foregroundColor(Theme.textPrimary)
                    .contentTransition(.numericText(value: Double(countSoFar)))
                    .animation(.snappy, value: countSoFar)
            }
            Text("from \(nudge.from)")
                .font(Theme.nameEntryFont)
                .foregroundColor(Theme.accent)
        }
        .task {
            if reduceMotion {
                outline = 1
                arrived = flyerCount
                return
            }
            withAnimation(.easeInOut(duration: 0.6)) { outline = 1 }
            for index in 0..<flyerCount {
                let flyer = JarFlyer(id: index, startX: .random(in: -150...150))
                Task {
                    try? await Task.sleep(for: .seconds(0.5 + 1.4 * Double(index) / Double(flyerCount)))
                    flying.append(flyer)
                    try? await Task.sleep(for: .seconds(0.7))
                    flying.removeAll { $0.id == flyer.id }
                    arrived += 1
                }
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
