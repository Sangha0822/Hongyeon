//
//  LaunchView.swift
//  Hongyeon
//

import SwiftUI

// Shown while the app asks the server who the user is, or when it couldn't reach the server.
// The thread heart and the wordmark sit in the centre, like most apps' launch screens. A
// spinner appears only if the answer is slow (e.g. the server waking up).
struct LaunchView: View {
    let isUnreachable: Bool
    @State private var isRetrying = false
    @State private var isSlow = false

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                ThreadHeartArt()
                    .frame(width: 150)

                Text("Hongyeon")
                    .font(Theme.heroWordmarkFont)
                    .foregroundColor(Theme.textPrimary)
                    .padding(.top, 4)

                // Fixed height, so the logo never moves when the spinner or the message appears.
                ZStack(alignment: .top) {
                    if isUnreachable && !isRetrying {
                        Text("We couldn't reach Hongyeon. Check your connection and try again.")
                            .font(Theme.bodyFont)
                            .foregroundColor(Theme.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    } else if isSlow {
                        ProgressView()
                            .tint(Theme.accent)
                            .transition(.opacity)
                    }
                }
                .frame(height: 90, alignment: .top)
                .padding(.top, 20)

                Spacer()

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
                .frame(height: 56)
                .padding(.horizontal, 32)
                .padding(.bottom, 24)
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(1.5))
            withAnimation(.easeIn(duration: 0.3)) { isSlow = true }
        }
    }
}

#Preview("Checking") {
    LaunchView(isUnreachable: false)
}

#Preview("Unreachable") {
    LaunchView(isUnreachable: true)
}
