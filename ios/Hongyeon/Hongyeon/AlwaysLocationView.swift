//
//  AlwaysLocationView.swift
//  Hongyeon
//

import SwiftUI

// Shown once after "While Using" is granted, including for existing installs, before iOS's
// "Change to Always Allow" popup. One "Continue" and no "Not now", like the location screen:
// the popup itself is where the person decides.
struct AlwaysLocationView: View {
    @ObservedObject private var locationManager = LocationManager.shared
    @ObservedObject private var appState = AppState.shared

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            CornerThreadDecoration()

            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 12) {
                        OnboardingProgress(step: 4)

                        LocationPinsArt(partnerName: appState.partnerName ?? "them")
                            .frame(width: 250)
                            .padding(.vertical, 8)

                        VStack(spacing: 12) {
                            Text("EVEN WHEN IT’S CLOSED")
                                .font(Theme.captionFont.weight(.semibold))
                                .tracking(2)
                                .foregroundColor(Theme.textSecondary)

                            Text("Stay close in\nthe background.")
                                .font(Theme.displayFont)
                                .foregroundColor(Theme.textPrimary)

                            Text("Choose “Change to Always Allow” next, so \(appState.partnerName ?? "your partner") sees your distance even when Hongyeon isn’t open.")
                                .font(Theme.bodyFont)
                                .foregroundColor(Theme.textSecondary)
                        }
                        .multilineTextAlignment(.center)

                        VStack(alignment: .leading, spacing: 20) {
                            promiseRow(icon: "battery.75percent",
                                       title: "Light on battery.",
                                       detail: "It updates only after you’ve moved a good distance, not constantly.")
                            promiseRow(icon: "lock",
                                       title: "Only your latest location.",
                                       detail: "Each update replaces the last. Never a history.")
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 16)
                    }
                    .padding(.horizontal, 32)
                    .padding(.top, 8)
                }

                Button {
                    locationManager.requestAlwaysPermission()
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
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                NavWordmark()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func promiseRow(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Image(systemName: icon)
                .foregroundColor(Theme.accent)
                .frame(width: 22)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(Theme.bodyFont)
                    .foregroundColor(Theme.textPrimary)
                Text(detail)
                    .font(Theme.captionFont)
                    .foregroundColor(Theme.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        AlwaysLocationView()
    }
}
