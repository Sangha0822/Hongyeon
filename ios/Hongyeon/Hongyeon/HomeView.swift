//
//  HomeView.swift
//  Hongyeon
//
//  Created by Sangha Jeon on 9/23/26.
//

import SwiftUI

struct HomeView: View {
    @ObservedObject private var appState = AppState.shared
    @ObservedObject private var locationManager = LocationManager.shared
    @ObservedObject private var notifications = NotificationPermission.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsAccountSheet = false
    @State private var showsAnniversarySheet = false
    @State private var addingPlan = false
    @State private var editingPlan: Plan?
    @State private var showsPastPlans = false
    @State private var unspooled = false // the thread draws once per launch, not on every tab switch

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    header

                    if locationManager.keptWhileUsing {
                        alwaysNote
                    }

                    if notifications.status == .notDetermined {
                        notificationsNote
                    }

                    // Re-drawn every minute, so the count turns over at midnight.
                    TimelineView(.everyMinute) { context in
                        thread(today: context.date)
                    }
                }
                .padding(.horizontal, 32)
                .padding(.top, 8)
                .padding(.bottom, 100) // room for the nudge button
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .refreshable {
                await appState.refresh()
            }
        }
        .overlay(alignment: .bottomTrailing) {
            NudgeButton()
                .padding(.trailing, 24)
                .padding(.bottom, 16)
        }
        .task {
            await notifications.refresh()
        }
        .sheet(isPresented: $showsAccountSheet) {
            AccountSheet()
        }
        .sheet(isPresented: $showsAnniversarySheet) {
            AnniversarySheet()
        }
        .sheet(isPresented: $addingPlan) {
            PlanSheet(plan: nil)
        }
        .sheet(item: $editingPlan) { plan in
            PlanSheet(plan: plan)
        }
        .sheet(isPresented: $showsPastPlans) {
            PastPlansSheet()
        }
        .onAppear {
            // Launch already re-reads the account; coming back from another tab picks up a date
            // the partner set in case their push didn't arrive.
            if unspooled {
                Task { await appState.refresh() }
            }
            unspooled = true
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            Text(namesText)
                .font(Theme.namesFont)
                .foregroundColor(Theme.textPrimary)

            Spacer()

            Button {
                showsAccountSheet = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.title3)
                    .foregroundColor(Theme.textSecondary)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Account")
        }
    }

    private var alwaysNote: some View {
        HStack(spacing: 10) {
            Image(systemName: "location")
                .foregroundColor(Theme.accent)
                .accessibilityHidden(true)
            Text("Updates only while Hongyeon is open")
                .font(Theme.captionFont)
                .foregroundColor(Theme.textPrimary)
            Spacer(minLength: 4)
            Button("Turn on Always") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .font(Theme.captionFont.weight(.semibold))
            .foregroundColor(Theme.accent)
            .frame(minHeight: 44)
        }
        .padding(.horizontal, 14)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1))
    }

    // Nudges only show up if this phone allows notifications, so ask before the first one arrives,
    // with a paper copy of what one looks like.
    private var notificationsNote: some View {
        let partner = appState.partnerName ?? "Your partner"
        return VStack(alignment: .leading, spacing: 12) {
            Text("Get a heart when \(appState.partnerName ?? "your partner") thinks of you")
                .font(Theme.captionFont.weight(.semibold))
                .foregroundColor(Theme.textPrimary)

            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "heart.fill")
                    .font(.caption)
                    .foregroundColor(.white)
                    .frame(width: 26, height: 26)
                    .background(Theme.accent, in: RoundedRectangle(cornerRadius: 6))
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text("HONGYEON")
                            .font(.caption2.weight(.semibold))
                            .tracking(1)
                        Spacer()
                        Text("now")
                            .font(.caption2)
                    }
                    .foregroundColor(Theme.textSecondary)
                    Text("\(partner) sent you 12 hearts ♡")
                        .font(Theme.captionFont)
                        .foregroundColor(Theme.textPrimary)
                }
            }
            .padding(10)
            .background(Theme.background, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Example notification: \(partner) sent you 12 hearts")

            HStack {
                Spacer()
                Button("Turn on") {
                    Task { await notifications.request() }
                }
                .buttonStyle(PillButtonStyle())
            }
        }
        .padding(14)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line, lineWidth: 1))
    }

    private var namesText: String {
        switch (appState.displayName, appState.partnerName) {
        case let (me?, partner?): return "\(me) & \(partner)"
        case let (nil, partner?): return partner
        default: return "Hongyeon"
        }
    }

    @ViewBuilder
    private func thread(today: Date) -> some View {
        let day = appState.anniversary.flatMap { dayNumber(since: $0, today: today) }
        let entries = threadEntries(anniversary: appState.anniversary, plans: appState.plans, today: today)

        VStack(alignment: .leading, spacing: 32) {
            if let meetup = nextMeetup(in: appState.plans, today: today) {
                meetupHero(meetup, today: today)
            }

            if day == nil {
                addDatePrompt
            }

            VStack(alignment: .leading, spacing: 36) {
                if let day {
                    todayStop(day: day)
                        .modifier(ThreadStop(index: 0, isToday: true, isMeetup: false, shown: unspooled, reduceMotion: reduceMotion))
                }

                ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                    upcomingStop(entry, today: today)
                        .modifier(ThreadStop(index: index + 1, isToday: false, isMeetup: entry.plan?.isMeetup == true,
                                             shown: unspooled, reduceMotion: reduceMotion))
                }

                planLinks(today: today)
                    .opacity(unspooled ? 1 : 0)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.5).delay(0.2 + Double(entries.count + 1) * 0.35), value: unspooled)
            }
            .padding(.leading, 30)
            .padding(.bottom, 24)
            .background(alignment: .leading) {
                ThreadLine()
                    .trim(from: 0, to: unspooled ? 1 : 0)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    .frame(width: 16)
                    .padding(.top, 10)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 1.4), value: unspooled)
                    .accessibilityHidden(true)
            }
        }
    }

    // The next time we meet, counted down in big type, from Polarsteps and Qantas.
    private func meetupHero(_ plan: Plan, today: Date) -> some View {
        let (big, line): (String, String) = switch planTiming(plan, today: today) {
        case .upcoming(let days)? where days == 1: ("Tomorrow", "we meet")
        case .upcoming(let days)?: ("\(days)", "days until we meet")
        case .ongoing(let day, let length)?: ("Day \(day)", "of \(length) together ♡")
        default: ("Today", "we meet ♡")
        }

        return Button {
            editingPlan = plan
        } label: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(big)
                        .font(Theme.bigNumberFont)
                        .foregroundColor(Theme.textPrimary)
                    Text(line)
                        .font(Theme.handwrittenFont)
                        .foregroundColor(Theme.accent)
                    Text("\(plan.title) · \(planDateText(plan))")
                        .font(Theme.captionFont)
                        .foregroundColor(Theme.textSecondary)
                        .padding(.top, 6)
                }
                Spacer(minLength: 0)
                ThreadHeartArt(drawsIn: false)
                    .frame(width: 84)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Theme.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Edit this plan")
    }

    private func planLinks(today: Date) -> some View {
        HStack(spacing: 24) {
            Button("+ Add a plan") { addingPlan = true }
            if !pastPlans(in: appState.plans, today: today).isEmpty {
                Button("Past plans") { showsPastPlans = true }
                    .foregroundColor(Theme.textSecondary)
            }
        }
        .font(Theme.bodyFont.weight(.semibold))
        .foregroundColor(Theme.accent)
        .frame(minHeight: 44)
    }

    private func todayStop(day: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            eyebrow("Today")
            Text("Day \(day)")
                .font(Theme.bigNumberFont)
                .foregroundColor(Theme.textPrimary)
            Text("together")
                .font(Theme.handwrittenFont)
                .foregroundColor(Theme.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func upcomingStop(_ entry: ThreadEntry, today: Date) -> some View {
        if let plan = entry.plan {
            Button {
                editingPlan = plan
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    eyebrow(planLabel(plan, today: today))
                    Text(entry.title)
                        .font(Theme.taglineFont)
                        .foregroundColor(Theme.textPrimary)
                    Text(plan.isMeetup ? "\(planDateText(plan)) · we meet" : planDateText(plan))
                        .font(Theme.captionFont)
                        .foregroundColor(Theme.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Edit this plan")
        } else {
            VStack(alignment: .leading, spacing: 2) {
                eyebrow(label(for: entry))
                Text(entry.title)
                    .font(Theme.taglineFont)
                    .foregroundColor(Theme.textPrimary)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func planLabel(_ plan: Plan, today: Date) -> String {
        switch planTiming(plan, today: today) {
        case .upcoming(let days)?: days == 1 ? "Tomorrow" : "In \(days) days"
        case .ongoing?: "Now"
        default: "Today"
        }
    }

    private func label(for entry: ThreadEntry) -> String {
        if entry.isYearly && entry.daysAway > 1 {
            return entry.date.formatted(.dateTime.month(.abbreviated).day())
        }
        switch entry.daysAway {
        case 0: return "Today"
        case 1: return "Tomorrow"
        default: return "In \(entry.daysAway) days"
        }
    }

    private func eyebrow(_ text: String) -> some View {
        Text(text)
            .textCase(.uppercase)
            .font(Theme.captionFont.weight(.semibold))
            .tracking(1.5)
            .foregroundColor(Theme.textSecondary)
    }

    private var addDatePrompt: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("When did your story begin?")
                .font(Theme.taglineFont)
                .foregroundColor(Theme.textPrimary)
            Button("Add your date") {
                showsAnniversarySheet = true
            }
            .font(Theme.bodyFont.weight(.semibold))
            .foregroundColor(Theme.accent)
            .frame(minHeight: 44)
        }
    }
}

// A stop on the thread: its dot, and a fade-in that follows the thread as it draws down.
private struct ThreadStop: ViewModifier {
    let index: Int
    let isToday: Bool
    let isMeetup: Bool // a heart instead of a dot
    let shown: Bool
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .topLeading) {
                if isMeetup {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.accent)
                        .background(Circle().fill(Theme.background).padding(-2))
                        .offset(x: -28, y: 2)
                        .accessibilityHidden(true)
                } else {
                    Circle()
                        .fill(isToday ? Theme.accent : Theme.cardBackground)
                        .overlay(Circle().stroke(Theme.accent, lineWidth: 1.5))
                        .frame(width: isToday ? 11 : 9, height: isToday ? 11 : 9)
                        .offset(x: isToday ? -27.5 : -26.5, y: 4)
                        .accessibilityHidden(true)
                }
            }
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 6)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.5).delay(0.2 + Double(index) * 0.35), value: shown)
    }
}

// A loose, hand-drawn thread running down the page.
private struct ThreadLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let x = rect.midX
        let segments = max(1, Int(rect.height / 90))
        let step = rect.height / CGFloat(segments)

        path.move(to: CGPoint(x: x, y: rect.minY))
        for segment in 0..<segments {
            let top = rect.minY + CGFloat(segment) * step
            let sway: CGFloat = segment.isMultiple(of: 2) ? 5 : -5
            path.addQuadCurve(to: CGPoint(x: x, y: top + step),
                              control: CGPoint(x: x + sway, y: top + step / 2))
        }
        return path
    }
}

#Preview("Large text") {
    HomeView()
        .environment(\.dynamicTypeSize, .accessibility3)
}
