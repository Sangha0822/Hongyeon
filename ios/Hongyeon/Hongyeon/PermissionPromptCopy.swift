//
//  PermissionPromptCopy.swift
//  Hongyeon
//

import SwiftUI

// A small paper copy of the iOS permission popup that comes next, with the choice to tap
// highlighted and a soft ring pulsing around it, so people know what to pick before it appears.
struct PermissionPromptCopy: View {
    let eyebrow: String?
    let title: String?
    let choices: [String]
    let highlighted: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulsing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let eyebrow {
                Text(eyebrow)
                    .textCase(.uppercase)
                    .font(Theme.captionFont.weight(.semibold))
                    .tracking(1.5)
                    .foregroundColor(Theme.textSecondary)
            }
            if let title {
                Text(title)
                    .font(Theme.captionFont.weight(.semibold))
                    .foregroundColor(Theme.textPrimary)
                    .padding(.bottom, 2)
            }
            ForEach(choices, id: \.self) { choice in
                choiceRow(choice)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("On the next screen, choose \(highlighted).")
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                pulsing = true
            }
        }
    }

    private func choiceRow(_ choice: String) -> some View {
        let isPick = choice == highlighted
        return HStack {
            Text(choice)
                .font(Theme.captionFont.weight(isPick ? .semibold : .regular))
                .foregroundColor(isPick ? Theme.accent : Theme.textSecondary)
            Spacer()
            if isPick {
                Image(systemName: "checkmark")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(Theme.accent)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(isPick ? Theme.blossom : Theme.background, in: RoundedRectangle(cornerRadius: 9))
        .overlay {
            if isPick {
                RoundedRectangle(cornerRadius: 9).stroke(Theme.accent, lineWidth: 1.2)
                // The hint ring: grows a little and fades, over and over.
                RoundedRectangle(cornerRadius: 11)
                    .stroke(Theme.accent.opacity(pulsing ? 0 : 0.35), lineWidth: 2)
                    .padding(pulsing ? -6 : -1)
            }
        }
    }
}

#Preview {
    VStack(spacing: 24) {
        PermissionPromptCopy(eyebrow: nil, title: "Allow “Hongyeon” to use your location?",
                             choices: ["Allow Once", "Allow While Using App", "Don’t Allow"],
                             highlighted: "Allow While Using App")
        PermissionPromptCopy(eyebrow: "Next, you’ll see", title: nil,
                             choices: ["Keep Only While Using", "Change to Always Allow"],
                             highlighted: "Change to Always Allow")
    }
    .padding(32)
    .background(Theme.background)
}
