//
//  PlanSheet.swift
//  Hongyeon
//

import SwiftUI

// Adds a plan, or edits or deletes one, from Home.
struct PlanSheet: View {
    let plan: Plan? // nil when adding

    @Environment(\.dismiss) private var dismiss
    @State private var kind: PlanKind
    @State private var title: String
    @State private var place: String
    @State private var start: String
    @State private var end: String?
    @State private var isTentative: Bool
    @State private var note: String

    init(plan: Plan?) {
        self.plan = plan
        _kind = State(initialValue: plan?.kind ?? .meetup)
        _title = State(initialValue: plan?.title ?? "")
        _place = State(initialValue: plan?.place ?? "")
        _start = State(initialValue: plan?.start ?? anniversaryFormatter.string(from: Date()))
        _end = State(initialValue: plan?.end)
        _isTentative = State(initialValue: plan?.isTentative ?? false)
        _note = State(initialValue: plan?.note ?? "")
    }

    private func cleaned(_ text: String, max: Int) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(max))
    }

    private var titleExample: String {
        switch kind {
        case .meetup: "e.g. Winter in Seoul"
        case .call: "e.g. Movie night call"
        case .specialDay: "e.g. Mina’s birthday"
        case .other: "e.g. Send the letter"
        }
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

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(PlanKind.allCases, id: \.self) { option in
                            kindPill(option)
                        }
                    }

                    field("Name it, \(titleExample)", text: $title)
                    field("Place (optional)", text: $place)

                    Text(rangeSummary)
                        .font(Theme.captionFont.weight(.semibold))
                        .foregroundColor(Theme.textSecondary)
                        .padding(.top, 4)
                    RangeCalendar(start: $start, end: $end)

                    Toggle("Not sure yet", isOn: $isTentative)
                        .font(Theme.bodyFont)
                        .foregroundColor(Theme.textPrimary)
                        .tint(Theme.accent)

                    TextField("Note (optional)", text: $note, axis: .vertical)
                        .lineLimit(2...5)
                        .font(Theme.bodyFont)
                        .padding(14)
                        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1))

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
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom) {
            Button("Save", action: save)
                .buttonStyle(PrimaryButtonStyle())
                .disabled(cleaned(title, max: 40).isEmpty)
                .padding(.horizontal, 32)
                .padding(.bottom, 8)
                .background(Theme.background)
        }
    }

    // "Dec 20 → Dec 27 · 8 days", or a hint while only one day is picked.
    private var rangeSummary: String {
        guard let end, let first = anniversaryFormatter.date(from: start),
              let last = anniversaryFormatter.date(from: end) else {
            let oneDay = Plan(id: "", title: "", kind: kind, start: start)
            return "\(planDateText(oneDay)) · tap another day if it lasts longer"
        }
        let days = (phoneCalendar().dateComponents([.day], from: first, to: last).day ?? 0) + 1
        let short = Date.FormatStyle().month(.abbreviated).day()
        return "\(first.formatted(short)) → \(last.formatted(short)) · \(days) days"
    }

    private func field(_ placeholder: String, text: Binding<String>) -> some View {
        TextField(placeholder, text: text)
            .font(Theme.bodyFont)
            .padding(14)
            .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1))
    }

    private func kindPill(_ option: PlanKind) -> some View {
        let selected = option == kind
        return Button {
            kind = option
        } label: {
            Label(option.label, systemImage: option.icon)
                .font(Theme.captionFont.weight(.semibold))
                .foregroundColor(selected ? .white : Theme.textPrimary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(selected ? Theme.accent : Theme.cardBackground, in: Capsule())
                .overlay(Capsule().stroke(selected ? Theme.accent : Theme.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func save() {
        let place = cleaned(place, max: 40)
        let note = cleaned(note, max: 200)
        AppState.shared.savePlan(Plan(id: plan?.id ?? UUID().uuidString, title: cleaned(title, max: 40), kind: kind,
                                      start: start, end: end, place: place.isEmpty ? nil : place,
                                      note: note.isEmpty ? nil : note, isTentative: isTentative))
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
                        HStack(alignment: .firstTextBaseline, spacing: 12) {
                            Image(systemName: plan.kind.icon)
                                .font(.footnote)
                                .foregroundColor(Theme.accent)
                                .frame(width: 18)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(plan.title)
                                    .font(Theme.taglineFont)
                                    .foregroundColor(Theme.textPrimary)
                                Text(([plan.place].compactMap { $0 } + [planDateText(plan)]).joined(separator: " · "))
                                    .font(Theme.captionFont)
                                    .foregroundColor(Theme.textSecondary)
                            }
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
