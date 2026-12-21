//
//  PlanSheet.swift
//  Hongyeon
//

import SwiftUI

// Adds a plan, or edits or deletes one, from Home.
struct PlanSheet: View {
    let plan: Plan? // nil when adding

    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var appState = AppState.shared
    @State private var isSaving = false
    @State private var showsError = false
    @State private var kind: PlanKind
    @State private var title: String
    @State private var place: String
    @State private var start: String? // nil until the first day is tapped
    @State private var confirmsDelete = false
    @State private var end: String?
    @State private var isTentative: Bool
    @State private var note: String

    init(plan: Plan?) {
        self.plan = plan
        _kind = State(initialValue: plan?.kind ?? .meetup)
        _title = State(initialValue: plan?.title ?? "")
        _place = State(initialValue: plan?.place ?? "")
        _start = State(initialValue: plan?.start)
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

                    if let plan, let idea = partnersIdea(plan, myID: appState.myID, partnerName: appState.partnerName) {
                        confirmCard(idea, plan: plan)
                    }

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

                    if showsError {
                        Text("Couldn’t reach Hongyeon. Please try again.")
                            .font(Theme.captionFont)
                            .foregroundColor(Theme.accent)
                    }

                    if let plan {
                        Button("Delete plan", role: .destructive) {
                            confirmsDelete = true
                        }
                        .disabled(isSaving)
                        .confirmationDialog("Delete this plan?", isPresented: $confirmsDelete, titleVisibility: .visible) {
                            Button("Delete plan", role: .destructive) {
                                run { await appState.deletePlan(plan) }
                            }
                        } message: {
                            Text("It’ll be gone for both of you.")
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
            Button(isSaving ? "Saving…" : "Save") { save() }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(cleaned(title, max: 40).isEmpty || start == nil || isSaving)
                .padding(.horizontal, 32)
                .padding(.bottom, 8)
                .background(Theme.background)
        }
    }

    // "Dec 20 → Dec 27 · 8 days", or a hint while only one day is picked.
    private var rangeSummary: String {
        guard let start else { return "Tap the first day" }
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

    // My partner suggested this as a maybe: one tap says yes.
    private func confirmCard(_ idea: String, plan: Plan) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(idea)
                    .font(Theme.bodyFont.weight(.semibold))
                    .foregroundColor(Theme.textPrimary)
                Text("Not sure yet · tap the heart to say yes")
                    .font(Theme.captionFont)
                    .foregroundColor(Theme.textSecondary)
            }
            Spacer(minLength: 8)
            HeartConfirmButton(plan: plan) { dismiss() }
        }
        .padding(14)
        .background(Theme.blossom.opacity(0.5), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.accent.opacity(0.3), lineWidth: 1))
    }

    private func save() {
        guard let start else { return }
        let place = cleaned(place, max: 40)
        let note = cleaned(note, max: 200)
        let edited = Plan(id: plan?.id ?? "", title: cleaned(title, max: 40), kind: kind, start: start, end: end,
                          place: place.isEmpty ? nil : place, note: note.isEmpty ? nil : note,
                          isTentative: isTentative, createdBy: plan?.createdBy, tentativeBy: plan?.tentativeBy)
        run { await appState.savePlan(edited, isNew: plan == nil) }
    }

    // Saves or deletes on the server; closes on success, otherwise says so and stays open.
    private func run(_ action: @escaping () async -> Bool) {
        isSaving = true
        showsError = false
        Task {
            if await action() {
                dismiss()
            } else {
                showsError = true
            }
            isSaving = false
        }
    }
}

#Preview {
    PlanSheet(plan: nil)
}
