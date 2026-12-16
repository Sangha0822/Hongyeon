    //
//  AnniversarySheet.swift
//  Hongyeon
//

import SwiftUI

// Sets or changes the couple's date after onboarding (from Home or the Account sheet).
// The server writes it to both partners' accounts.
struct AnniversarySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    // Opens on the date we already have, or today for a first pick.
    @State private var date = AppState.shared.anniversary.flatMap { anniversaryFormatter.date(from: $0) } ?? Date()
    @State private var isSaving = false
    @State private var showsError = false

    private var dayCount: Int? {
        dayNumber(since: anniversaryFormatter.string(from: date), today: Date())
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Button("Cancel") { dismiss() }
                        .font(Theme.bodyFont)
                        .foregroundColor(Theme.textSecondary)
                        .frame(minHeight: 44)

                    Text("When did your\nstory begin?")
                        .font(Theme.displayFont)
                        .foregroundColor(Theme.textPrimary)

                    Text("You’ll both see the days you’ve been together.")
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

                    if showsError {
                        Text("Couldn’t save your date. Please try again.")
                            .font(Theme.captionFont)
                            .foregroundColor(Theme.accent)
                    }
                }
                .padding(.horizontal, 32)
                .padding(.top, 16)
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button(isSaving ? "Saving…" : "Save", action: save)
                .buttonStyle(PrimaryButtonStyle())
                .disabled(isSaving)
                .padding(.horizontal, 32)
                .padding(.bottom, 8)
                .background(Theme.background)
        }
    }

    private func save() {
        isSaving = true
        showsError = false
        Task {
            if await saveAnniversary(anniversaryFormatter.string(from: date)) {
                await AppState.shared.refresh()
                dismiss()
            } else {
                showsError = true
            }
            isSaving = false
        }
    }
}

#Preview {
    AnniversarySheet()
}
