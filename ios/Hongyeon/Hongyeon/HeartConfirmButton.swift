//
//  HeartConfirmButton.swift
//  Hongyeon
//

import SwiftUI

// The little heart on a maybe plan my partner is waiting on me to confirm: one tap fills it,
// pops it, and the plan is no longer a maybe for either of us.
struct HeartConfirmButton: View {
    let plan: Plan
    var onConfirmed: () -> Void = {}

    @State private var filled = false

    var body: some View {
        Button(action: confirm) {
            Image(systemName: filled ? "heart.fill" : "heart")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(Theme.accent)
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: filled)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Theme.blossom.opacity(filled ? 1 : 0.55)))
                .overlay(Circle().stroke(Theme.accent.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(filled)
        .sensoryFeedback(.success, trigger: filled) { _, isFilled in isFilled }
        .accessibilityLabel("Sounds good")
        .accessibilityHint("Confirms \(plan.title)")
    }

    private func confirm() {
        withAnimation(.snappy) { filled = true }
        Task {
            var confirmed = plan
            confirmed.isTentative = false
            if await AppState.shared.savePlan(confirmed, isNew: false) {
                onConfirmed()
            } else {
                withAnimation(.snappy) { filled = false } // didn't save: let them try again
            }
        }
    }
}
