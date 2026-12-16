//
//  Plans.swift
//  Hongyeon
//

import Foundation

// Something the two of us have planned: a visit ("we meet") or anything else, on a calendar day
// with an optional last day. Days, not times, so both phones agree whatever the time zones.
struct Plan: Identifiable, Equatable {
    let id: String
    var title: String
    var isMeetup: Bool
    var start: String // "yyyy-MM-dd"
    var end: String?  // last day of a multi-day plan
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

// Everything on Home's thread after today: our plans, the next milestone and the next yearly
// anniversary, soonest first. A plan in progress counts as today.
func threadEntries(anniversary: String?, plans: [Plan], today: Date) -> [ThreadEntry] {
    let dates = anniversary.map { upcomingThreadEntries(anniversary: $0, today: today) } ?? []
    let planEntries: [ThreadEntry] = plans.compactMap { plan in
        guard let timing = planTiming(plan, today: today), timing != .past,
              let date = anniversaryFormatter.date(from: plan.start) else { return nil }
        let daysAway = if case .upcoming(let days) = timing { days } else { 0 }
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

#if DEBUG
// For trying the layout before plans are stored on the server.
func samplePlans(today: Date = Date()) -> [Plan] {
    func day(_ offset: Int) -> String {
        anniversaryFormatter.string(from: Calendar.current.date(byAdding: .day, value: offset, to: today)!)
    }
    return [
        Plan(id: "sample-1", title: "Movie night call", isMeetup: false, start: day(4), end: nil),
        Plan(id: "sample-2", title: "Seoul", isMeetup: true, start: day(18), end: day(25)),
        Plan(id: "sample-3", title: "Mina's birthday", isMeetup: false, start: day(40), end: nil),
        Plan(id: "sample-4", title: "Busan weekend", isMeetup: true, start: day(-30), end: day(-28)),
        Plan(id: "sample-5", title: "First video date", isMeetup: false, start: day(-90), end: nil),
    ]
}
#endif
