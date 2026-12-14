//
//  ConnectedView.swift
//  Hongyeon
//

import SwiftUI

// A short celebration shown once to both partners right after pairing: the two loose ends
// from Partner choice and Invite meet and tie.
struct ConnectedView: View {
    @ObservedObject private var appState = AppState.shared

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 12) {
                    OnboardingProgress(step: 3)

                    TiedThreadArt(leftName: appState.displayName ?? "You",
                                  rightName: appState.partnerName ?? "Your partner")
                        .padding(.vertical, 12)

                    Text("Two ends,\nnow \(Text("one thread.").italic().foregroundStyle(Theme.accent))")
                        .font(Theme.heroHeadlineFont)
                        .foregroundColor(Theme.textPrimary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)

                    Text("Connected on \(Date().formatted(.dateTime.month(.wide).day().year()))")
                        .font(Theme.bodyFont)
                        .foregroundColor(Theme.textSecondary)
                }
                .padding(.top, 8)
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                appState.justConnected = false
            } label: {
                HStack(spacing: 10) {
                    Text("Continue")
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
}

#Preview {
    NavigationStack {
        ConnectedView()
    }
}
