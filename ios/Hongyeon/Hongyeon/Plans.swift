//
//  Plans.swift
//  Hongyeon
//

import Foundation

enum PlanKind: String, CaseIterable {
    case meetup, call, specialDay, other

    var label: String {
        switch self {
        case .meetup: "We meet"
        case .call: "Video date"
        case .specialDay: "Special day"
        case .other: "Other"
        }
    }

    var icon: String {
        switch self {
        case .meetup: "airplane"
        case .call: "phone.fill"
        case .specialDay: "gift.fill"
        case .other: "sparkle"
        }
    }
}

// Something the two of us have planned, on a calendar day with an optional last day. Days, not
// times, so both phones agree whatever the time zones.
struct Plan: Identifiable, Equatable {
    let id: String
    var title: String
    var kind: PlanKind
    var start: String // "yyyy-MM-dd"
    var end: String? = nil // last day of a multi-day plan
    var place: String? = nil
    var note: String? = nil
    var isTentative = false // "not sure yet"

    var isMeetup: Bool { kind == .meetup }
}

enum PlanTiming: Equatable {
    case upcoming(daysAway: Int)
    case today                   // the first day
    case ongoing(day: Int, of: Int)
    case past
}

func planTiming(start: String, end: String?, today: Date) -> PlanTiming? {
    guard let startDate = anniversaryFormatter.date(from: start) else { return nil }
    let calendar = phoneCalendar()
    let todayStart = calendar.startOfDay(for: today)
    let daysAway = calendar.dateComponents([.day], from: todayStart, to: calendar.startOfDay(for: startDate)).day ?? 0

    if daysAway > 0 { return .upcoming(daysAway: daysAway) }
    if daysAway == 0 { return .today }
    if let end, let endDate = anniversaryFormatter.date(from: end) {
        let length = (calendar.dateComponents([.day], from: calendar.startOfDay(for: startDate),
                                              to: calendar.startOfDay(for: endDate)).day ?? 0) + 1
        if -daysAway < length { return .ongoing(day: -daysAway + 1, of: length) }
    }
    return .past
}

func planTiming(_ plan: Plan, today: Date) -> PlanTiming? {
    planTiming(start: plan.start, end: plan.end, today: today)
}

// The meetup for Home's countdown: the soonest one that hasn't ended.
func nextMeetup(in plans: [Plan], today: Date) -> Plan? {
    plans
        .filter { $0.isMeetup && planTiming($0, today: today).map { $0 != .past } == true }
        .min { $0.start < $1.start } // "yyyy-MM-dd" sorts like the dates
}

func pastPlans(in plans: [Plan], today: Date) -> [Plan] {
    plans
        .filter { planTiming($0, today: today) == .past }
        .sorted { $0.start > $1.start }
}

// Plans that haven't ended, soonest first, leaving out the meetup shown on the ticket.
func upcomingPlans(in plans: [Plan], today: Date, skipping skippedID: String? = nil) -> [Plan] {
    plans
        .filter { $0.id != skippedID && planTiming($0, today: today).map { $0 != .past } == true }
        .sorted { $0.start < $1.start }
}

// Home's thread after today: the next few plans with the next milestone and yearly anniversary,
// soonest first. The rest of the plans are in the Plans tab.
func threadEntries(anniversary: String?, plans: [Plan], today: Date, planLimit: Int = 3) -> [ThreadEntry] {
    let dates = anniversary.map { upcomingThreadEntries(anniversary: $0, today: today) } ?? []
    let planEntries: [ThreadEntry] = upcomingPlans(in: plans, today: today).prefix(planLimit).compactMap { plan in
        guard let date = anniversaryFormatter.date(from: plan.start) else { return nil }
        let daysAway = if case .upcoming(let days)? = planTiming(plan, today: today) { days } else { 0 }
        return ThreadEntry(date: date, daysAway: daysAway, title: plan.title, isYearly: false, plan: plan)
    }
    // Plans before milestones on the same day, then by date.
    return (planEntries + dates).enumerated()
        .sorted { ($0.element.daysAway, $0.offset) < ($1.element.daysAway, $1.offset) }
        .map(\.element)
}

// "Dec 20", or "Dec 20 – 27" for a multi-day plan.
func planDateText(_ plan: Plan) -> String {
    guard let start = anniversaryFormatter.date(from: plan.start) else { return "" }
    let day = Date.FormatStyle().month(.abbreviated).day()
    guard let end = plan.end.flatMap({ anniversaryFormatter.date(from: $0) }), end > start else {
        return start.formatted(day)
    }
    return (start..<end).formatted(.interval.month(.abbreviated).day())
}

// The range calendar's rule, like flight apps: a later second tap ends the range; any other tap
// starts a new one.
func rangeAfterTap(start: String, end: String?, tapped: String) -> (start: String, end: String?) {
    if end == nil && tapped > start { return (start, tapped) }
    return (tapped, nil)
}

#if DEBUG
// For trying the layout before plans are stored on the server.
func samplePlans(today: Date = Date()) -> [Plan] {
    func day(_ offset: Int) -> String {
        anniversaryFormatter.string(from: Calendar.current.date(byAdding: .day, value: offset, to: today)!)
    }
    return [
        Plan(id: "sample-1", title: "Movie night call", kind: .call, start: day(4), note: "Pick the film before"),
        Plan(id: "sample-2", title: "Winter in Seoul", kind: .meetup, start: day(18), end: day(25), place: "Seoul"),
        Plan(id: "sample-3", title: "Mina's birthday", kind: .specialDay, start: day(40)),
        Plan(id: "sample-4", title: "Spring in Tokyo", kind: .meetup, start: day(95), end: day(100), place: "Tokyo",
             isTentative: true),
        Plan(id: "sample-5", title: "Busan weekend", kind: .meetup, start: day(-30), end: day(-28), place: "Busan"),
        Plan(id: "sample-6", title: "First video date", kind: .call, start: day(-90)),
    ]
}
#endif
