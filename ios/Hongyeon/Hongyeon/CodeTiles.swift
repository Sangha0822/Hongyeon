//
//  CodeTiles.swift
//  Hongyeon
//

import SwiftUI

// Versions on trial during the design pass (#142), switched in the dev menu.
// The version I drop gets deleted, along with its key here.
enum DesignTrial {
    static let enterCodeKey = "trialEnterCode"   // "E2" code boxes, "E3" picture of the message
    static let connectedKey = "trialConnected"   // "C2" initials and knot, "C3" heart and petals
}

// "HY-" and one paper tile per code character: Invite shows the whole code, Enter code fills
// the tiles as they're typed.
struct CodeTiles: View {
    let code: String              // up to six characters, without "HY-"
    var activeIndex: Int? = nil   // where the next typed character goes
    var isError = false
    var isCrossedOut = false      // an expired invitation
    var popsIn = false            // tiles pop in one by one on first appearance

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        HStack(spacing: 6) {
            Text("HY-")
                .foregroundColor(Theme.textSecondary)
                .padding(.trailing, 2)

            ForEach(0..<6, id: \.self) { index in
                tile(at: index)
            }
        }
        .font(.system(size: 22, weight: .semibold))
        // Six tiles fill the width; larger text would push them off the screen.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("HY-" + code).speechSpellsOutCharacters())
        .onAppear { shown = true }
    }

    private func tile(at index: Int) -> some View {
        let character = index < code.count ? String(Array(code)[index]) : ""
        let isActive = index == activeIndex

        return ZStack {
            RoundedRectangle(cornerRadius: 9)
                .fill(Theme.cardBackground)
            RoundedRectangle(cornerRadius: 9)
                .strokeBorder(borderColor(filled: !character.isEmpty, active: isActive), lineWidth: isActive ? 2 : 1)

            if !character.isEmpty {
                Text(character)
                    .foregroundColor(isCrossedOut ? Theme.textSecondary : Theme.textPrimary)
                    .strikethrough(isCrossedOut)
                    .transition(.scale(scale: 0.5).combined(with: .opacity))
            } else if isActive {
                BlinkingCaret()
            }
        }
        .frame(width: 38, height: 50)
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.6), value: character)
        .scaleEffect(popsIn && !shown ? 0.4 : 1)
        .opacity(popsIn && !shown ? 0 : 1)
        .animation(reduceMotion ? nil : .spring(response: 0.4, dampingFraction: 0.6).delay(Double(index) * 0.06), value: shown)
    }

    private func borderColor(filled: Bool, active: Bool) -> Color {
        if isError { return Theme.accent }
        if active { return Theme.accent }
        return filled ? Theme.blush : Theme.line
    }
}

private struct BlinkingCaret: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = true

    var body: some View {
        Rectangle()
            .fill(Theme.accent)
            .frame(width: 2, height: 26)
            .opacity(visible ? 1 : 0)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true)) {
                    visible = false
                }
            }
    }
}

// Shakes side to side; each whole step of `shakes` is one short shake that ends at rest.
struct ShakeEffect: GeometryEffect {
    var shakes: CGFloat

    var animatableData: CGFloat {
        get { shakes }
        set { shakes = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 7 * sin(shakes * .pi * 4), y: 0))
    }
}

#Preview {
    VStack(spacing: 24) {
        CodeTiles(code: "K7MQ2X", popsIn: true)
        CodeTiles(code: "K7", activeIndex: 2)
        CodeTiles(code: "K7MQ2X", isCrossedOut: true)
    }
    .padding()
    .background(Theme.background)
}
