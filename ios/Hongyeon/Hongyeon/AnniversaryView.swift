//
//  AnniversaryView.swift
//  Hongyeon
//

import SwiftUI

// The optional "when did your story begin?" step, between the name and sign-in.
struct AnniversaryView: View {
    // Saved on the phone, like the draft name: AppState sends it once sign-in finishes.
    @AppStorage(draftAnniversaryKey) private var draftAnniversary: String?
    // Starts from a day picked on an earlier visit (back to Name, then forward again).
    @State private var date: Date = UserDefaults.standard.string(forKey: draftAnniversaryKey)
        .flatMap { anniversaryFormatter.date(from: $0) } ?? Date()
    @State private var goToSignIn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var dayCount: Int? {
        dayNumber(since: anniversaryFormatter.string(from: date), today: Date())
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    OnboardingProgress(step: 1)
                        .frame(maxWidth: .infinity) // centred even on left-aligned pages
                        .padding(.bottom, 8)

                    Text("When did your\nstory begin?")
                        .font(Theme.displayFont)
                        .foregroundColor(Theme.textPrimary)

                    Text("A day worth keeping close. You can add it later.")
                        .font(Theme.bodyFont)
                        .foregroundColor(Theme.textSecondary)

                    // Only days up to today, so the count can't start in the future.
                    DatePicker("Your first day", selection: $date, in: ...Date(), displayedComponents: .date)
                        .datePickerStyle(.wheel)
                        .labelsHidden()
                        .frame(maxWidth: .infinity)
                        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 16))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16)
                                .stroke(Theme.line, lineWidth: 1)
                        )
                        .padding(.top, 16)

                    if let dayCount {
                        Text("That’s Day \(dayCount) together")
                            .font(Theme.handwrittenFont)
                            .foregroundColor(Theme.accent)
                            .contentTransition(.numericText(value: Double(dayCount)))
                            .animation(reduceMotion ? nil : .snappy, value: dayCount)
                            .padding(.top, 4)
                    }
                }
                .padding(.horizontal, 32)
                .padding(.top, 8)
                .padding(.bottom, 8)
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                draftAnniversary = anniversaryFormatter.string(from: date)
                goToSignIn = true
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
        // Pushed from the Name screen while its keyboard is still up; without this the
        // content squeezes above the keyboard, then slides down as it goes away.
        .ignoresSafeArea(.keyboard)
        .toolbar {
            ToolbarItem(placement: .principal) {
                NavWordmark()
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Skip") {
                    draftAnniversary = nil
                    goToSignIn = true
                }
                .foregroundColor(Theme.textSecondary)
            }
        }
        .navigationDestination(isPresented: $goToSignIn) {
            SignInView(isReturning: false)
        }
    }
}

#Preview {
    NavigationStack {
        AnniversaryView()
    }
}

#Preview("Large text") {
    NavigationStack {
        AnniversaryView()
    }
    .environment(\.dynamicTypeSize, .accessibility3)
}
