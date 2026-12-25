//
//  PlanSheet.swift
//  Hongyeon
//

import SwiftUI

// Adds a plan one question at a time, or edits one with the same questions on one page.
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
    @State private var step = 0 // one question at a time
    @State private var goingBack = false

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

            // Adding asks one question per screen; editing shows the same questions on one page,
            // so a quick fix doesn't take four screens.
            if plan == nil {
                stepsLayout
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Button("Cancel") { dismiss() }
                            .font(Theme.bodyFont)
                            .foregroundColor(Theme.textSecondary)
                            .frame(minHeight: 44)

                        if let plan, let idea = partnersIdea(plan, myID: appState.myID, partnerName: appState.partnerName) {
                            confirmCard(idea, plan: plan)
                        }

                        editLayout

                        errorAndDelete
                    }
                    .padding(.horizontal, 28)
                    .padding(.top, 16)
                    .padding(.bottom, 24)
                }
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .safeAreaInset(edge: .bottom) {
            if plan != nil {
                saveButton
                    .padding(.horizontal, 28)
                    .padding(.bottom, 8)
                    .background(Theme.background)
            }
        }
    }

    private var canSave: Bool { !cleaned(title, max: 40).isEmpty && start != nil && !isSaving }

    private var saveButton: some View {
        Button(isSaving ? "Saving…" : "Save") { save() }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(!canSave)
    }

    // MARK: Editing

    // The four questions on one page, in the same style as adding.
    private var editLayout: some View {
        VStack(alignment: .leading, spacing: 28) {
            section("What are we planning?") { kindChips }
            section("What should we call it?") {
                ruled { TextField(titleExample, text: $title) }
            }
            section("When?") {
                Text(rangeSummary)
                    .font(Theme.handwrittenFont)
                    .foregroundColor(Theme.accent)
                RangeCalendar(start: $start, end: $end)
            }
            section("Anything else?") { details }
        }
    }

    private func section(_ question: String, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(question)
                .font(Theme.taglineFont)
                .foregroundColor(Theme.textPrimary)
            content()
        }
    }

    // A field written on a notebook line instead of in a box.
    private func ruled(@ViewBuilder _ field: () -> some View) -> some View {
        VStack(spacing: 8) {
            field()
                .font(Theme.handwrittenFont)
                .foregroundColor(Theme.textPrimary)
            Rectangle().fill(Theme.accent.opacity(0.3)).frame(height: 1)
        }
    }

    // MARK: One question at a time

    private let stepNames = ["Kind", "Name", "Days", "Details"]

    private var stepsLayout: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack {
                Button(step == 0 ? "Cancel" : "Back") {
                    if step == 0 {
                        dismiss()
                    } else {
                        go(to: step - 1)
                    }
                }
                .font(Theme.bodyFont)
                .foregroundColor(Theme.textSecondary)
                .frame(minHeight: 44)
                Spacer()
            }

            OnboardingProgress(step: step + 1, stages: stepNames)
                .frame(maxWidth: .infinity)

            Group {
                switch step {
                case 0: kindStep
                case 1: nameStep
                case 2: daysStep
                default: detailsStep
                }
            }
            .transition(.asymmetric(insertion: .move(edge: goingBack ? .leading : .trailing).combined(with: .opacity),
                                    removal: .move(edge: goingBack ? .trailing : .leading).combined(with: .opacity)))
            .id(step)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 28)
        .padding(.top, 16)
        .safeAreaInset(edge: .bottom) {
            Group {
                if step == 3 {
                    VStack(spacing: 8) {
                        if showsError {
                            Text("Couldn’t reach Hongyeon. Please try again.")
                                .font(Theme.captionFont)
                                .foregroundColor(Theme.accent)
                        }
                        saveButton
                    }
                } else if step > 0 {
                    Button("Next") { go(to: step + 1) }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(step == 1 ? cleaned(title, max: 40).isEmpty : start == nil)
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 8)
        }
    }

    // Back slides the other way from Next. The direction is set first and the step changes a
    // moment later, so the screen that's leaving already carries the right slide: a view leaves
    // with the transition it had on its last update, which is why Back sometimes slid forward.
    private func go(to newStep: Int) {
        goingBack = newStep < step
        Task { @MainActor in
            withAnimation(.snappy) { step = newStep }
        }
    }

    private func question(_ text: String) -> some View {
        Text(text)
            .font(Theme.displayFont)
            .foregroundColor(Theme.textPrimary)
    }

    private var kindStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            question("What are we\nplanning?")
            ForEach(PlanKind.allCases, id: \.self) { option in
                Button {
                    kind = option
                    go(to: 1)
                } label: {
                    HStack(spacing: 16) {
                        Image(systemName: option.icon)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(Theme.accent)
                            .frame(width: 44, height: 44)
                            .background(Theme.blossom, in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text(option.label)
                                .font(Theme.taglineFont)
                                .foregroundColor(Theme.textPrimary)
                            Text(kindHint(option))
                                .font(Theme.captionFont)
                                .foregroundColor(Theme.textSecondary)
                        }
                        Spacer()
                    }
                    .padding(14)
                    .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16)
                        .stroke(option == kind ? Theme.accent : Theme.line, lineWidth: option == kind ? 1.5 : 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func kindHint(_ option: PlanKind) -> String {
        switch option {
        case .meetup: "A visit, a trip, the airport"
        case .call: "A call, a movie night, a game"
        case .specialDay: "A birthday, an exam, an anniversary"
        case .other: "Anything else, big or small"
        }
    }

    private var nameStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            question("What should we\ncall it?")
            ruled {
                TextField(titleExample, text: $title)
                    .font(Theme.nameEntryFont)
            }
        }
    }

    private var daysStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            question("When?")
            Text(rangeSummary)
                .font(Theme.handwrittenFont)
                .foregroundColor(start == nil ? Theme.textSecondary : Theme.accent)
            RangeCalendar(start: $start, end: $end)
        }
    }

    private var detailsStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            question("Anything\nelse?")
            details
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 20) {
            ruled { TextField("Place (optional)", text: $place) }
            ruled {
                TextField("A note (optional)", text: $note, axis: .vertical)
                    .lineLimit(1...5)
            }
            Toggle("Not sure yet", isOn: $isTentative)
                .font(Theme.bodyFont)
                .foregroundColor(Theme.textPrimary)
                .tint(Theme.accent)
        }
    }

    // MARK: Shared

    // The four kinds as icon chips; the chosen one shows its name.
    private var kindChips: some View {
        HStack(spacing: 8) {
            ForEach(PlanKind.allCases, id: \.self) { option in
                let selected = option == kind
                Button {
                    withAnimation(.snappy) { kind = option }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: option.icon)
                        if selected {
                            Text(option.label)
                        }
                    }
                    .font(Theme.captionFont.weight(.semibold))
                    .foregroundColor(selected ? .white : Theme.accent)
                    .padding(.horizontal, selected ? 14 : 0)
                    .frame(minWidth: 44, minHeight: 40)
                    .background(selected ? Theme.accent : Theme.blossom.opacity(0.6), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(option.label)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    @ViewBuilder
    private var errorAndDelete: some View {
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
