//
//  HeartShower.swift
//  Hongyeon
//

import SwiftUI

// Card candidates for the shower, switched in the dev menu while I compare them (#198).
enum HeartShowerCard: String, CaseIterable {
    case classic, stamp, thread, note, jar
}

let heartShowerCardKey = "heartShowerCard"

// What I see when my partner's nudge arrives while the app is open, or when I open it from the
// notification: hearts float up the screen and a card says how many, then it all fades away.
struct HeartShower: View {
    let nudge: IncomingNudge
    let onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(heartShowerCardKey) private var card: HeartShowerCard = .classic
    @State private var cardShown = false
    @State private var hearts: [ShowerHeart] = []

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                cardView(screenHeight: geometry.size.height)
                    .position(x: geometry.size.width / 2, y: geometry.size.height * 0.42)

                // Above the card, so no card ever cuts a heart off.
                ForEach(hearts) { heart in
                    RisingHeart(heart: heart, height: geometry.size.height)
                        .position(x: heart.x * geometry.size.width, y: geometry.size.height + 30)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .task {
            // The jar's own hearts fly into it instead.
            if !reduceMotion && card != .jar {
                // More taps, more hearts, up to a screenful.
                hearts = (0..<min(8 + nudge.count, 36)).map { _ in ShowerHeart() }
            }
            withAnimation(reduceMotion ? .easeIn(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.55)) {
                cardShown = true
            }
            // The thread heart draws itself first, and the jar fills up first.
            try? await Task.sleep(for: .seconds(card == .jar ? 3.8 : card == .thread ? 3.2 : 2.6))
            withAnimation(.easeOut(duration: 0.5)) { cardShown = false }
            try? await Task.sleep(for: .seconds(0.9))
            // Replaced by a newer nudge: that one clears itself when it's done.
            guard !Task.isCancelled else { return }
            onFinished()
        }
        .onAppear {
            UIAccessibility.post(notification: .announcement, argument: accessibilityText)
        }
    }

    @ViewBuilder
    private func cardView(screenHeight: CGFloat) -> some View {
        switch card {
        case .classic:
            ClassicCard(nudge: nudge)
                .scaleEffect(cardShown ? 1 : 0.4)
                .opacity(cardShown ? 1 : 0)
        case .stamp:
            StampCard(nudge: nudge, shown: cardShown)
        case .thread:
            ThreadCard(nudge: nudge, shown: cardShown)
        case .note:
            NoteCard(nudge: nudge)
                .offset(y: cardShown ? 0 : -60)
                .rotationEffect(.degrees(cardShown ? -3 : -10))
                .opacity(cardShown ? 1 : 0)
        case .jar:
            JarCard(nudge: nudge, screenHeight: screenHeight)
                .opacity(cardShown ? 1 : 0)
        }
    }

    private var accessibilityText: String {
        nudge.count > 1 ? "\(nudge.from) sent you \(nudge.count) hearts" : "\(nudge.from) sent you a heart"
    }
}

private func countText(_ nudge: IncomingNudge) -> String {
    nudge.count > 1 ? "×\(nudge.count)" : "♡"
}

private struct ClassicCard: View {
    let nudge: IncomingNudge

    var body: some View {
        VStack(spacing: 0) {
            Text(countText(nudge))
                .font(.system(size: 56, weight: .heavy, design: .rounded))
                .foregroundColor(Theme.accent)
            Text("from \(nudge.from)")
                .font(Theme.namesFont)
                .foregroundColor(Theme.textPrimary)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 14)
        .background(Theme.cardBackground.opacity(0.92), in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).stroke(Theme.accent.opacity(0.4), lineWidth: 1.5))
        .rotationEffect(.degrees(-6))
    }
}

// Mail from far away: a perforated stamp lands with a thump, then the postmark is pressed on.
private struct StampCard: View {
    let nudge: IncomingNudge
    let shown: Bool
    @State private var postmarked = false

    var body: some View {
        VStack(spacing: 2) {
            Image(systemName: "heart.fill")
                .font(.system(size: 44))
                .foregroundColor(Theme.accent)
            Text(countText(nudge))
                .font(Theme.bigNumberFont)
                .foregroundColor(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text("HONGYEON")
                .font(.caption2.weight(.semibold))
                .tracking(2)
                .foregroundColor(Theme.textSecondary)
        }
        .padding(18)
        .frame(width: 168, height: 208)
        .overlay(Rectangle().stroke(Theme.accent.opacity(0.5), lineWidth: 1).padding(12))
        .background(PerforatedEdge().fill(Theme.cardBackground).shadow(color: .black.opacity(0.12), radius: 8, y: 4))
        .overlay(alignment: .topTrailing) {
            Postmark(from: nudge.from)
                .scaleEffect(postmarked ? 1 : 1.6)
                .opacity(postmarked ? 1 : 0)
                .offset(x: 52, y: -26)
        }
        .rotationEffect(.degrees(shown ? -4 : -14))
        .scaleEffect(shown ? 1 : 1.5)
        .opacity(shown ? 1 : 0)
        .onChange(of: shown) { _, isShown in
            withAnimation(isShown ? .spring(response: 0.25, dampingFraction: 0.6).delay(0.35) : .easeOut(duration: 0.3)) {
                postmarked = isShown
            }
        }
    }
}

// A rectangle with half-circle bites along every edge, like a torn-off stamp.
private struct PerforatedEdge: Shape {
    func path(in rect: CGRect) -> Path {
        let radius: CGFloat = 4.5
        let step = radius * 3
        var holes = Path()
        for x in stride(from: rect.minX + step / 2, through: rect.maxX, by: step) {
            holes.addEllipse(in: CGRect(x: x - radius, y: rect.minY - radius, width: radius * 2, height: radius * 2))
            holes.addEllipse(in: CGRect(x: x - radius, y: rect.maxY - radius, width: radius * 2, height: radius * 2))
        }
        for y in stride(from: rect.minY + step / 2, through: rect.maxY, by: step) {
            holes.addEllipse(in: CGRect(x: rect.minX - radius, y: y - radius, width: radius * 2, height: radius * 2))
            holes.addEllipse(in: CGRect(x: rect.maxX - radius, y: y - radius, width: radius * 2, height: radius * 2))
        }
        return Path(rect).subtracting(holes)
    }
}

private struct Postmark: View {
    let from: String

    var body: some View {
        HStack(spacing: 4) {
            ZStack {
                Circle().stroke(lineWidth: 1.6)
                Circle().inset(by: 5).stroke(lineWidth: 0.8)
                VStack(spacing: 1) {
                    Text("FROM")
                        .font(.system(size: 8, weight: .bold))
                        .tracking(1.5)
                    Text(from.uppercased())
                        .font(.system(size: 12, weight: .heavy))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Text(Date().formatted(date: .omitted, time: .shortened))
                        .font(.system(size: 8, weight: .semibold))
                }
                .padding(12)
            }
            .frame(width: 80, height: 80)

            CancelWaves()
                .stroke(lineWidth: 1.4)
                .frame(width: 46, height: 30)
        }
        .foregroundColor(Theme.threadDeep.opacity(0.7))
        .rotationEffect(.degrees(-12))
    }
}

// The wavy lines a post office prints next to the postmark.
private struct CancelWaves: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for row in 0..<3 {
            let y = rect.minY + rect.height * (CGFloat(row) + 0.5) / 3
            path.move(to: CGPoint(x: rect.minX, y: y))
            let waves = 3
            let width = rect.width / CGFloat(waves)
            for wave in 0..<waves {
                let x = rect.minX + CGFloat(wave) * width
                path.addQuadCurve(to: CGPoint(x: x + width / 2, y: y), control: CGPoint(x: x + width / 4, y: y - 4))
                path.addQuadCurve(to: CGPoint(x: x + width, y: y), control: CGPoint(x: x + width * 3 / 4, y: y + 4))
            }
        }
        return path
    }
}

// The red thread draws itself into a heart with the count inside, signed underneath.
private struct ThreadCard: View {
    let nudge: IncomingNudge
    let shown: Bool
    @State private var signed = false

    var body: some View {
        VStack(spacing: 4) {
            ZStack {
                ThreadHeartArt()
                    .frame(width: 250)
                Text(countText(nudge))
                    .font(Theme.bigNumberFont)
                    .foregroundColor(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .frame(width: 90)
                    .offset(x: 12, y: -12) // the heart's loop sits right of centre
                    .opacity(signed ? 1 : 0)
            }
            Text("from \(nudge.from)")
                .font(Theme.nameEntryFont)
                .foregroundColor(Theme.accent)
                .opacity(signed ? 1 : 0)
                .offset(y: signed ? 0 : 8)
        }
        .padding(.vertical, 24)
        .padding(.horizontal, 30)
        .overlay(alignment: .topLeading) { Sparkle(delay: 1.0).offset(x: 20, y: 18) }
        .overlay(alignment: .topTrailing) { Sparkle(delay: 1.3).offset(x: -16, y: 40) }
        .overlay(alignment: .bottomTrailing) { Sparkle(delay: 1.6).offset(x: -40, y: -50) }
        .opacity(shown ? 1 : 0)
        .onAppear {
            withAnimation(.easeOut(duration: 0.6).delay(1.2)) { signed = true }
        }
    }
}

private struct Sparkle: View {
    let delay: Double
    @State private var lit = false

    var body: some View {
        Image(systemName: "sparkle")
            .font(.system(size: 16))
            .foregroundColor(Theme.accent.opacity(0.7))
            .scaleEffect(lit ? 1 : 0.2)
            .opacity(lit ? 1 : 0)
            .onAppear {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.5).delay(delay)) { lit = true }
            }
            .accessibilityHidden(true)
    }
}

// A handwritten note held on by a strip of rose tape.
private struct NoteCard: View {
    let nudge: IncomingNudge

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(nudge.from) is\nthinking of you")
                .font(Theme.namesFont)
                .foregroundColor(Theme.textPrimary)
            HStack {
                Spacer()
                Text(nudge.count > 1 ? "×\(nudge.count) ♡" : "♡")
                    .font(Theme.taglineFont)
                    .foregroundColor(Theme.accent)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 28)
        .padding(.bottom, 18)
        .frame(width: 250, alignment: .leading)
        .background(Theme.cardBackground)
        .shadow(color: .black.opacity(0.12), radius: 10, y: 6)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.blossom.opacity(0.85))
                .frame(width: 92, height: 26)
                .rotationEffect(.degrees(-4))
                .offset(y: -13)
        }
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

private struct ShowerHeart: Identifiable {
    let id = UUID()
    let x = CGFloat.random(in: 0.06...0.94)
    let size = CGFloat.random(in: 16...38)
    let delay = Double.random(in: 0...1.4)
    let duration = Double.random(in: 1.8...2.8)
    let drift = CGFloat.random(in: -30...30)
}

private struct RisingHeart: View {
    let heart: ShowerHeart
    let height: CGFloat
    @State private var risen = false

    var body: some View {
        Image(systemName: "heart.fill")
            .font(.system(size: heart.size))
            .foregroundColor(Theme.accent.opacity(0.85))
            .offset(x: risen ? heart.drift : 0, y: risen ? -height * 0.85 : 0)
            .opacity(risen ? 0 : 1)
            .accessibilityHidden(true)
            .onAppear {
                withAnimation(.easeOut(duration: heart.duration).delay(heart.delay)) { risen = true }
            }
    }
}

#Preview {
    ZStack {
        Theme.background.ignoresSafeArea()
        HeartShower(nudge: IncomingNudge(count: 12, from: "Alex")) {}
    }
}
