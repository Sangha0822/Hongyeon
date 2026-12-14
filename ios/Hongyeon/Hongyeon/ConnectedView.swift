//
//  ConnectedView.swift
//  Hongyeon
//

import SwiftUI

// A short celebration shown once to both partners right after pairing.
struct ConnectedView: View {
    @ObservedObject private var appState = AppState.shared
    @AppStorage(DesignTrial.connectedKey) private var trial = "C2"

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 12) {
                    OnboardingProgress(step: 3)

                    if trial == "C3" {
                        heartAndPetals
                    } else {
                        initialsAndKnot
                    }
                }
                .padding(.top, 8)
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                appState.justConnected = false
            } label: {
                HStack(spacing: 10) {
                    Text(trial == "C3" ? "Go to Home" : "Continue")
                    Image(systemName: "arrow.right")
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.horizontal, 32)
            .padding(.bottom, 16)
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                NavWordmark()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private var headline: some View {
        Text("You’re \(Text("connected.").italic().foregroundStyle(Theme.accent))")
            .font(Theme.heroHeadlineFont)
            .foregroundColor(Theme.textPrimary)
            .multilineTextAlignment(.center)
    }

    // C2: our initials at the two ends; the threads travel in and knot into a heart.
    private var initialsAndKnot: some View {
        VStack(spacing: 14) {
            ZStack {
                PairingThreadArt()
                HStack {
                    initialCircle(appState.displayName)
                    Spacer()
                    initialCircle(appState.partnerName)
                }
                .padding(.horizontal, 20)
            }
            .padding(.vertical, 24)

            headline

            Text(namesLine)
                .font(Theme.namesFont)
                .foregroundColor(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.horizontal, 32)
    }

    // C3: the thread heart with petals falling, and the Day N that Home will open on.
    private var heartAndPetals: some View {
        VStack(spacing: 12) {
            ZStack {
                PetalFall()
                ThreadHeartArt()
                    .frame(width: 220)
            }
            .frame(height: 200)

            headline

            Text("Two ends. One beginning.")
                .font(Theme.bodyFont)
                .foregroundColor(Theme.textSecondary)

            if let anniversary = appState.anniversary, let day = dayNumber(since: anniversary, today: Date()) {
                HStack {
                    Text("Your Home starts at")
                        .font(Theme.captionFont)
                        .foregroundColor(Theme.textSecondary)
                    Spacer()
                    Text("Day \(day)")
                        .font(Theme.taglineFont)
                        .foregroundColor(Theme.textPrimary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1))
                .padding(.top, 12)
            }
        }
        .padding(.horizontal, 32)
    }

    private var namesLine: String {
        "\(appState.displayName ?? "You") & \(appState.partnerName ?? "your partner")"
    }

    private func initialCircle(_ name: String?) -> some View {
        Text(name?.first.map { String($0).uppercased() } ?? "♡")
            .font(Theme.namesFont)
            .foregroundColor(Theme.threadDeep)
            .frame(width: 52, height: 52)
            .background(Theme.blossom, in: Circle())
            .overlay(Circle().stroke(Theme.cardBackground, lineWidth: 3))
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .accessibilityHidden(true)
    }
}

// A few petals drifting down behind the heart. With Reduce Motion they rest where they are.
private struct PetalFall: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // x position (0...1), start offset in the fall (0...1), size, fall speed
    private let petals: [(x: CGFloat, phase: Double, size: CGFloat, speed: Double)] = [
        (0.12, 0.0, 12, 0.16), (0.3, 0.55, 9, 0.12), (0.5, 0.25, 11, 0.14),
        (0.68, 0.75, 10, 0.13), (0.86, 0.4, 13, 0.15), (0.22, 0.85, 8, 0.11),
    ]

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            GeometryReader { geometry in
                let time = context.date.timeIntervalSinceReferenceDate
                ForEach(petals.indices, id: \.self) { index in
                    let petal = petals[index]
                    let fall = (time * petal.speed + petal.phase).truncatingRemainder(dividingBy: 1)
                    Ellipse()
                        .fill(index.isMultiple(of: 2) ? Theme.blossom : Theme.blossomDeep)
                        .frame(width: petal.size, height: petal.size * 1.3)
                        .rotationEffect(.degrees(fall * 360 + Double(index) * 40))
                        .position(x: geometry.size.width * petal.x + CGFloat(sin(fall * .pi * 2)) * 10,
                                  y: geometry.size.height * fall)
                        .opacity(fall < 0.85 ? 1 : (1 - fall) / 0.15) // fade out near the bottom
                }
            }
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    NavigationStack {
        ConnectedView()
    }
}
