//
//  NudgeButton.swift
//  Hongyeon
//

import SwiftUI

// "Thinking of you": tap as often as you like. Each tap pops a heart, and the combo is sent as
// one nudge two seconds after the last tap, so my partner gets one buzz, not twelve.
struct NudgeButton: View {
    @ObservedObject private var permission = NotificationPermission.shared
    @ObservedObject private var appState = AppState.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var combo = 0      // taps not sent yet
    @State private var allTaps = 0    // drives the haptic and the squeeze
    @State private var hearts: [FloatingHeartID] = []
    @State private var result: SendResult?
    @State private var waitTask: Task<Void, Never>?

    private enum SendResult { case sent, failed }

    var body: some View {
        HStack(spacing: 12) {
            if combo > 1 {
                comboStamp
            } else if let result {
                Text(result == .sent ? "Sent to \(partnerName) ♡" : "Couldn’t send")
                    .font(Theme.captionFont.weight(.semibold))
                    .foregroundColor(result == .sent ? Theme.accent : Theme.textSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Theme.cardBackground, in: Capsule())
                    .overlay(Capsule().stroke(Theme.line, lineWidth: 1))
                    .transition(.opacity)
            }

            ZStack {
                ForEach(hearts) { heart in
                    FloatingHeart(drift: heart.drift)
                }

                Button(action: tap) {
                    Image(systemName: "heart.fill")
                        .font(.title2)
                        .foregroundColor(.white)
                        .frame(width: 60, height: 60)
                        .background(Theme.accent, in: Circle())
                        .shadow(color: Theme.accent.opacity(0.3), radius: 8, y: 4)
                }
                .buttonStyle(.plain)
                .keyframeAnimator(initialValue: 1.0, trigger: reduceMotion ? 0 : allTaps) { content, scale in
                    content.scaleEffect(scale)
                } keyframes: { _ in
                    SpringKeyframe(0.86, duration: 0.08)
                    SpringKeyframe(1.0, spring: .bouncy)
                }
                .accessibilityLabel("Thinking of you")
                .accessibilityHint("Sends \(partnerName) a heart")
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: allTaps)
    }

    private var partnerName: String { appState.partnerName ?? "your partner" }

    // Grows with the combo, and pops on every tap.
    private var comboStamp: some View {
        Text("×\(combo)")
            .font(.system(size: min(22 + CGFloat(combo) * 0.6, 44), weight: .heavy, design: .rounded))
            .foregroundColor(Theme.accent)
            .contentTransition(.numericText(value: Double(combo)))
            .rotationEffect(.degrees(-8))
            .keyframeAnimator(initialValue: 1.0, trigger: reduceMotion ? 0 : allTaps) { content, scale in
                content.scaleEffect(scale)
            } keyframes: { _ in
                SpringKeyframe(1.3, duration: 0.07)
                SpringKeyframe(1.0, spring: .bouncy)
            }
            .accessibilityLabel("\(combo) hearts")
            .transition(.scale.combined(with: .opacity))
    }

    private func tap() {
        // The first tap is a natural moment to ask, so I can receive nudges back.
        if permission.status == .notDetermined {
            Task { await permission.request() }
        }

        withAnimation(.snappy) {
            combo = min(combo + 1, 9999) // the server accepts up to 9999
            result = nil
        }
        allTaps += 1

        if !reduceMotion {
            let heart = FloatingHeartID(id: allTaps, drift: .random(in: -22...22))
            hearts.append(heart)
            Task {
                try? await Task.sleep(for: .seconds(1))
                hearts.removeAll { $0.id == heart.id }
            }
        }

        waitTask?.cancel()
        waitTask = Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            send()
        }
    }

    // Its own task, so a tap during the request can't cancel it.
    private func send() {
        let count = combo
        combo = 0
        Task {
            let sent = await sendNudge(count: count)
            withAnimation { result = sent ? .sent : .failed }
            try? await Task.sleep(for: .seconds(3))
            if combo == 0 {
                withAnimation { result = nil }
            }
        }
    }
}

private struct FloatingHeartID: Identifiable {
    let id: Int
    let drift: CGFloat
}

private struct FloatingHeart: View {
    let drift: CGFloat
    @State private var risen = false

    var body: some View {
        Image(systemName: "heart.fill")
            .font(.callout)
            .foregroundColor(Theme.accent)
            .offset(x: risen ? drift : 0, y: risen ? -90 : -24)
            .opacity(risen ? 0 : 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                withAnimation(.easeOut(duration: 0.9)) { risen = true }
            }
    }
}

#Preview {
    NudgeButton()
        .padding(60)
        .background(Theme.background)
}
