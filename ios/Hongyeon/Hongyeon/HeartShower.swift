//
//  HeartShower.swift
//  Hongyeon
//

import SwiftUI

// What I see when my partner's nudge arrives while the app is open, or when I open it from the
// notification: hearts float up the screen and a stamp says how many, then it all fades away.
struct HeartShower: View {
    let nudge: IncomingNudge
    let onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stampShown = false
    @State private var hearts: [ShowerHeart] = []

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ForEach(hearts) { heart in
                    RisingHeart(heart: heart, height: geometry.size.height)
                        .position(x: heart.x * geometry.size.width, y: geometry.size.height + 30)
                }

                stamp
                    .scaleEffect(stampShown ? 1 : 0.4)
                    .opacity(stampShown ? 1 : 0)
                    .position(x: geometry.size.width / 2, y: geometry.size.height * 0.42)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .task {
            if !reduceMotion {
                // More taps, more hearts, up to a screenful.
                hearts = (0..<min(8 + nudge.count, 36)).map { _ in ShowerHeart() }
            }
            withAnimation(reduceMotion ? .easeIn(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.55)) {
                stampShown = true
            }
            try? await Task.sleep(for: .seconds(2.6))
            withAnimation(.easeOut(duration: 0.5)) { stampShown = false }
            try? await Task.sleep(for: .seconds(0.9))
            // Replaced by a newer nudge: that one clears itself when it's done.
            guard !Task.isCancelled else { return }
            onFinished()
        }
        .onAppear {
            UIAccessibility.post(notification: .announcement, argument: accessibilityText)
        }
    }

    private var stamp: some View {
        VStack(spacing: 0) {
            Text(nudge.count > 1 ? "×\(nudge.count)" : "♡")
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

    private var accessibilityText: String {
        nudge.count > 1 ? "\(nudge.from) sent you \(nudge.count) hearts" : "\(nudge.from) sent you a heart"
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
