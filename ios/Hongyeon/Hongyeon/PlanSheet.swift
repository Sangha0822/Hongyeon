//
//  PlanSheet.swift
//  Hongyeon
//

import SwiftUI

// Candidates for the add/edit plan form, switched in the dev menu while I compare them (#199).
enum PlanFormStyle: String, CaseIterable {
    case card, bigDate, steps
}

let planFormStyleKey = "planFormStyle"

// Adds a plan, or edits or deletes one.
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
    @State private var showsCalendar: Bool
    @State private var step = 0 // one question at a time
    @AppStorage(planFormStyleKey) private var style: PlanFormStyle = .card

    init(plan: Plan?) {
        self.plan = plan
        _kind = State(initialValue: plan?.kind ?? .meetup)
        _title = State(initialValue: plan?.title ?? "")
        _place = State(initialValue: plan?.place ?? "")
        _start = State(initialValue: plan?.start)
        _end = State(initialValue: plan?.end)
        _isTentative = State(initialValue: plan?.isTentative ?? false)
        _note = State(initialValue: plan?.note ?? "")
        _showsCalendar = State(initialValue: plan == nil) // a new plan needs days first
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

            // Step by step is only for adding; editing an existing plan uses the card.
            if style == .steps && plan == nil {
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

                        if style == .bigDate {
                            bigDateLayout
                        } else {
                            cardLayout
                        }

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
            if !(style == .steps && plan == nil) {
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

    // MARK: Invitation card

    // Like Apple Invites: the plan's own paper card on top, written as you go, then quiet rows.
    private var cardLayout: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 12) {
                    TextField("Name it", text: $title, axis: .vertical)
                        .lineLimit(1...3)
                        .font(Theme.displayFont)
                        .foregroundColor(Theme.textPrimary)
                    Spacer(minLength: 0)
                    Image(systemName: kind.icon)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(Theme.accent)
                        .frame(width: 48, height: 48)
                        .overlay(Circle().stroke(Theme.accent, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])))
                        .rotationEffect(.degrees(-10))
                        .accessibilityHidden(true)
                }
                Text(start == nil ? titleExample : rangeSummary)
                    .font(Theme.handwrittenFont)
                    .foregroundColor(start == nil ? Theme.textSecondary : Theme.accent)
                if !cleaned(place, max: 40).isEmpty {
                    Text(cleaned(place, max: 40).uppercased())
                        .font(.caption.weight(.semibold))
                        .tracking(1.5)
                        .foregroundColor(Theme.textSecondary)
                }
                if isTentative {
                    Text("MAYBE")
                        .font(.caption2.weight(.bold))
                        .tracking(1.5)
                        .foregroundColor(Theme.accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.accent, lineWidth: 1))
                        .rotationEffect(.degrees(-6))
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Theme.line, lineWidth: 1))
            .shadow(color: .black.opacity(0.06), radius: 10, y: 6)

            kindChips

            VStack(spacing: 0) {
                Button {
                    withAnimation(.snappy) { showsCalendar.toggle() }
                } label: {
                    row(icon: "calendar", label: "Dates") {
                        Text(start == nil ? "Pick" : shortRange)
                            .foregroundColor(start == nil ? Theme.accent : Theme.textSecondary)
                        Image(systemName: "chevron.down")
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(Theme.textSecondary)
                            .rotationEffect(.degrees(showsCalendar ? 180 : 0))
                    }
                }
                .buttonStyle(.plain)

                if showsCalendar {
                    RangeCalendar(start: $start, end: $end)
                        .padding(.vertical, 8)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                divider
                row(icon: "mappin", label: "Place") {
                    TextField("Optional", text: $place)
                        .multilineTextAlignment(.trailing)
                }
                divider
                row(icon: "questionmark.circle", label: "Not sure yet") {
                    Toggle("", isOn: $isTentative)
                        .labelsHidden()
                        .tint(Theme.accent)
                }
                divider
                HStack(alignment: .firstTextBaseline, spacing: 14) {
                    Image(systemName: "pencil")
                        .foregroundColor(Theme.accent)
                        .frame(width: 22)
                    TextField("Add a note…", text: $note, axis: .vertical)
                        .lineLimit(1...5)
                }
                .font(Theme.bodyFont)
                .padding(.vertical, 14)
            }
        }
    }

    private func row(icon: String, label: String, @ViewBuilder trailing: () -> some View) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .foregroundColor(Theme.accent)
                .frame(width: 22)
            Text(label)
                .foregroundColor(Theme.textPrimary)
            Spacer(minLength: 12)
            trailing()
        }
        .font(Theme.bodyFont)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }

    private var divider: some View {
        Rectangle().fill(Theme.line).frame(height: 1)
    }

    // MARK: Big date header

    // Like Canopi and Partiful: the days in big serif at the top, the rest on notebook lines.
    private var bigDateLayout: some View {
        VStack(alignment: .leading, spacing: 20) {
            dateHeader

            TextField("Name it, \(titleExample)", text: $title, axis: .vertical)
                .lineLimit(1...3)
                .font(Theme.displayFont)
                .foregroundColor(Theme.textPrimary)

            kindChips

            RangeCalendar(start: $start, end: $end)

            ruled {
                TextField("Place (optional)", text: $place)
            }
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

    // "20 → 27" in big serif, "DECEMBER · 8 days" under it.
    private var dateHeader: some View {
        let first = start.flatMap { anniversaryFormatter.date(from: $0) }
        let last = end.flatMap { anniversaryFormatter.date(from: $0) }

        return VStack(alignment: .leading, spacing: 2) {
            if let first {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(first.formatted(.dateTime.day()))
                    if let last {
                        Text("→")
                            .font(.custom("CormorantGaramond-Medium", size: 36))
                            .foregroundColor(Theme.accent)
                        Text(last.formatted(.dateTime.day()))
                    }
                }
                .font(.custom("CormorantGaramond-Medium", size: 64))
                .foregroundColor(Theme.textPrimary)

                Text(monthLine(first, last))
                    .font(Theme.captionFont.weight(.semibold))
                    .tracking(2)
                    .foregroundColor(Theme.accent)
            } else {
                Text("When?")
                    .font(.custom("CormorantGaramond-Medium", size: 64))
                    .foregroundColor(Theme.textSecondary.opacity(0.5))
                Text("TAP THE FIRST DAY BELOW")
                    .font(Theme.captionFont.weight(.semibold))
                    .tracking(2)
                    .foregroundColor(Theme.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func monthLine(_ first: Date, _ last: Date?) -> String {
        let month = first.formatted(.dateTime.month(.wide)).uppercased()
        guard let last else { return month }
        let lastMonth = last.formatted(.dateTime.month(.wide)).uppercased()
        let days = (phoneCalendar().dateComponents([.day], from: first, to: last).day ?? 0) + 1
        return (lastMonth == month ? month : "\(month) → \(lastMonth)") + " · \(days) DAYS"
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
                        withAnimation(.snappy) { step -= 1 }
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
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .move(edge: .leading).combined(with: .opacity)))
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
                    Button("Next") { withAnimation(.snappy) { step += 1 } }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(step == 1 ? cleaned(title, max: 40).isEmpty : start == nil)
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 8)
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
                    withAnimation(.snappy) { step = 1 }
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

    // "Dec 20 – 27", for the Dates row.
    private var shortRange: String {
        guard let start else { return "" }
        return planDateText(Plan(id: "", title: "", kind: kind, start: start, end: end))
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
