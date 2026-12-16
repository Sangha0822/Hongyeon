//
//  PlanSheet.swift
//  Hongyeon
//

import SwiftUI

// Adds a plan, or edits or deletes one, from Home.
struct PlanSheet: View {
    let plan: Plan? // nil when adding

    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var isMeetup: Bool
    @State private var start: Date
    @State private var hasEnd: Bool
    @State private var end: Date

    init(plan: Plan?) {
        self.plan = plan
        let start = plan.flatMap { anniversaryFormatter.date(from: $0.start) } ?? Date()
        _title = State(initialValue: plan?.title ?? "")
        _isMeetup = State(initialValue: plan?.isMeetup ?? true)
        _start = State(initialValue: start)
        _hasEnd = State(initialValue: plan?.end != nil)
        _end = State(initialValue: plan?.end.flatMap { anniversaryFormatter.date(from: $0) } ?? start)
    }

    private var trimmedTitle: String {
        String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Button("Cancel") { dismiss() }
                        .font(Theme.bodyFont)
                        .foregroundColor(Theme.textSecondary)
                        .frame(minHeight: 44)

                    Text(plan == nil ? "Add a plan" : "Edit plan")
                        .font(Theme.displayFont)
                        .foregroundColor(Theme.textPrimary)

                    HStack(spacing: 10) {
                        kindPill("We meet ♡", selected: isMeetup) { isMeetup = true }
                        kindPill("Something else", selected: !isMeetup) { isMeetup = false }
                    }

                    TextField(isMeetup ? "Where? e.g. Seoul" : "What? e.g. Movie night call", text: $title)
                        .font(Theme.bodyFont)
                        .padding(14)
                        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1))

                    DatePicker(hasEnd ? "First day" : "Day", selection: $start, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .tint(Theme.accent)
                        .padding(8)
                        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line, lineWidth: 1))
                        .onChange(of: start) { _, newStart in
                            if end < newStart { end = newStart }
                        }

                    Toggle("Lasts more than one day", isOn: $hasEnd)
                        .font(Theme.bodyFont)
                        .foregroundColor(Theme.textPrimary)
                        .tint(Theme.accent)

                    if hasEnd {
                        DatePicker("Last day", selection: $end, in: start..., displayedComponents: .date)
                            .font(Theme.bodyFont)
                            .foregroundColor(Theme.textPrimary)
                            .tint(Theme.accent)
                    }

                    if let plan {
                        Button("Delete plan", role: .destructive) {
                            AppState.shared.deletePlan(plan)
                            dismiss()
                        }
                        .font(Theme.bodyFont.weight(.semibold))
                        .foregroundColor(Theme.accent)
                        .frame(minHeight: 44)
                        .padding(.top, 8)
                    }
                }
                .padding(.horizontal, 32)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button("Save", action: save)
                .buttonStyle(PrimaryButtonStyle())
                .disabled(trimmedTitle.isEmpty)
                .padding(.horizontal, 32)
                .padding(.bottom, 8)
                .background(Theme.background)
        }
    }

    private func kindPill(_ label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(Theme.captionFont.weight(.semibold))
                .foregroundColor(selected ? .white : Theme.textPrimary)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(selected ? Theme.accent : Theme.cardBackground, in: Capsule())
                .overlay(Capsule().stroke(selected ? Theme.accent : Theme.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func save() {
        let lastDay = hasEnd && end > start ? anniversaryFormatter.string(from: end) : nil
        AppState.shared.savePlan(Plan(id: plan?.id ?? UUID().uuidString, title: trimmedTitle, isMeetup: isMeetup,
                                      start: anniversaryFormatter.string(from: start), end: lastDay))
        dismiss()
    }
}

// Plans that have passed, newest first.
struct PastPlansSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var appState = AppState.shared

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Button("Done") { dismiss() }
                        .font(Theme.bodyFont)
                        .foregroundColor(Theme.textSecondary)
                        .frame(minHeight: 44)

                    Text("Past plans")
                        .font(Theme.displayFont)
                        .foregroundColor(Theme.textPrimary)

                    ForEach(pastPlans(in: appState.plans, today: Date())) { plan in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(plan.title)
                                .font(Theme.taglineFont)
                                .foregroundColor(Theme.textPrimary)
                            Text(plan.isMeetup ? "\(planDateText(plan)) · we met ♡" : planDateText(plan))
                                .font(Theme.captionFont)
                                .foregroundColor(Theme.textSecondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.horizontal, 32)
                .padding(.top, 16)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

#Preview {
    PlanSheet(plan: nil)
}
