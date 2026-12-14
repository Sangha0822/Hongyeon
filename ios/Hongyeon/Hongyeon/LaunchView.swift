//
//  LaunchView.swift
//  Hongyeon
//

import SwiftUI

// Shown while the app asks the server who the user is, or when it couldn't reach the server.
struct LaunchView: View {
    let isUnreachable: Bool
    @State private var isRetrying = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            // Mirrors WelcomeView's layout, so the wordmark sits in the same place
            // when this screen fades into Welcome.
            VStack(spacing: 0) {
                Text("Hongyeon")
                    .font(Theme.wordmarkFont)
                    .foregroundColor(Theme.textPrimary)
                    .padding(.top, 8)

                Spacer()

                Group {
                    if isUnreachable && !isRetrying {
                        Text("We couldn't reach Hongyeon. Check your connection and try again.")
                            .font(Theme.bodyFont)
                            .foregroundColor(Theme.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    } else {
                        ProgressView()
                            .tint(Theme.accent)
                    }
                }

                Spacer()
                Spacer()

                // The space Welcome's two buttons take; Try again sits where Get started will.
                ZStack {
                    if isUnreachable && !isRetrying {
                        Button("Try again") {
                            Task {
                                isRetrying = true
                                await AppState.shared.refresh()
                                isRetrying = false
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    }
                }
                .frame(height: 118, alignment: .top)
                .padding(.horizontal, 32)
            }
            .padding(.bottom, 24)
        }
    }
}

#Preview("Checking") {
    LaunchView(isUnreachable: false)
}

#Preview("Unreachable") {
    LaunchView(isUnreachable: true)
}
