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

            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 12) {
                        OnboardingProgress(step: 4)

                        VStack(spacing: 12) {
                            Text("Stay close, even\nwhen it’s \(Text("closed.").italic().foregroundStyle(Theme.accent))")
                                .font(Theme.displayFont)
                                .foregroundColor(Theme.textPrimary)

                            Text("So \(appState.partnerName ?? "your partner") still sees your distance when Hongyeon isn’t open.")
                                .font(Theme.bodyFont)
                                .foregroundColor(Theme.textSecondary)
                        }
                        .multilineTextAlignment(.center)
                        .padding(.top, 12)

                        PermissionPromptCopy(eyebrow: "Next, you’ll see", title: nil,
                                             choices: ["Keep Only While Using", "Change to Always Allow"],
                                             highlighted: "Change to Always Allow")
                            .padding(.top, 12)

                        VStack(alignment: .leading, spacing: 14) {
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

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.captionFont.weight(.semibold))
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
