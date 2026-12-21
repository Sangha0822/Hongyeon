//
//  PlansView.swift
//  Hongyeon
//

import SwiftUI

// The Plans tab: the ticket for our next meetup, then everything else we've planned. Past plans
// are one switch away, like the trips tab in travel apps.
struct PlansView: View {
    @ObservedObject private var appState = AppState.shared
    @State private var showsPast = false
    @State private var addingPlan = false
    @State private var editingPlan: Plan?

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    HStack {
                        Text("Plans")
                            .font(Theme.displayFont)
                            .foregroundColor(Theme.textPrimary)
                        Spacer()
                        Button {
                            addingPlan = true
                        } label: {
                            Image(systemName: "plus")
                                .font(.title3.weight(.semibold))
                                .foregroundColor(Theme.accent)
                                .frame(width: 44, height: 44)
                        }
                        .accessibilityLabel("Add a plan")
                    }

                    Picker("Show", selection: $showsPast) {
                        Text("Next").tag(false)
                        Text("Past").tag(true)
                    }
                    .pickerStyle(.segmented)

                    // Re-drawn every minute, so the countdown turns over at midnight.
                    TimelineView(.everyMinute) { context in
                        if showsPast {
                            past(today: context.date)
                        } else {
                            next(today: context.date)
                        }
                    }
                }
                .padding(.horizontal, 32)
                .padding(.top, 8)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .refreshable {
                await appState.refresh()
            }
        }
        .sheet(isPresented: $addingPlan) {
            PlanSheet(plan: nil)
        }
        .sheet(item: $editingPlan) { plan in
            PlanSheet(plan: plan)
        }
    }

    @ViewBuilder
    private func next(today: Date) -> some View {
        let meetup = nextMeetup(in: appState.plans, today: today)
        let others = upcomingPlans(in: appState.plans, today: today, skipping: meetup?.id)

        VStack(alignment: .leading, spacing: 24) {
            if let meetup {
                Button {
                    editingPlan = meetup
                } label: {
                    MeetupHero(plan: meetup, today: today)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Edit this plan")
            }

            ForEach(others) { plan in
                row(plan, label: label(plan, today: today))
            }

            if meetup == nil && others.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Nothing planned yet")
                        .font(Theme.taglineFont)
                        .foregroundColor(Theme.textPrimary)
                    Text("Add when you’ll meet next, a video date, or a day that matters.")
                        .font(Theme.bodyFont)
                        .foregroundColor(Theme.textSecondary)
                    Button("Add a plan") { addingPlan = true }
                        .buttonStyle(PillButtonStyle())
                        .padding(.top, 8)
                }
            }
        }
    }

    @ViewBuilder
    private func past(today: Date) -> some View {
        let past = pastPlans(in: appState.plans, today: today)

        VStack(alignment: .leading, spacing: 24) {
            ForEach(past) { plan in
                row(plan, label: plan.start.prefix(4) == String(Calendar.current.component(.year, from: today))
                    ? nil : String(plan.start.prefix(4)))
            }
            if past.isEmpty {
                Text("Plans move here once they’ve passed.")
                    .font(Theme.bodyFont)
                    .foregroundColor(Theme.textSecondary)
            }
        }
    }

    // A plan with its kind's icon, when it is, its title, and its place and dates. My partner's
    // maybe plans get a heart to confirm them right here.
    private func row(_ plan: Plan, label: String?) -> some View {
        let idea = partnersIdea(plan, myID: appState.myID, partnerName: appState.partnerName)

        return HStack(alignment: .center, spacing: 10) {
            Button {
                editingPlan = plan
            } label: {
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: plan.kind.icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Theme.accent)
                        .frame(width: 36, height: 36)
                        .background(Theme.blossom, in: Circle())
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        if let label {
                            Text(label + (plan.isTentative ? " · maybe" : ""))
                                .textCase(.uppercase)
                                .font(Theme.captionFont.weight(.semibold))
                                .tracking(1.5)
                                .foregroundColor(Theme.textSecondary)
                        }
                        Text(plan.title)
                            .font(Theme.taglineFont)
                            .foregroundColor(Theme.textPrimary)
                        Text(([plan.place].compactMap { $0 } + [planDateText(plan)] + [idea].compactMap { $0 })
                            .joined(separator: " · "))
                            .font(Theme.captionFont)
                            .foregroundColor(Theme.textSecondary)
                    }
                    Spacer(minLength: 0)
                }
                .opacity(plan.isTentative ? 0.6 : 1)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Edit this plan")

            if idea != nil {
                HeartConfirmButton(plan: plan)
            }
        }
    }

    private func label(_ plan: Plan, today: Date) -> String {
        switch planTiming(plan, today: today) {
        case .upcoming(let days)?: days == 1 ? "Tomorrow" : "In \(days) days"
        case .ongoing?: "Now"
        default: "Today"
        }
    }
}

#Preview {
    PlansView()
}
