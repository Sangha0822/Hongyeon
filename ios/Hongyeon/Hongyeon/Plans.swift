//
//  Plans.swift
//  Hongyeon
//

import Foundation

nonisolated enum PlanKind: String, CaseIterable {
    case meetup, call, other
    case specialDay = "special_day"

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
nonisolated struct Plan: Identifiable, Equatable {
    let id: String
    var title: String
    var kind: PlanKind
    var start: String // "yyyy-MM-dd"
    var end: String? = nil // last day of a multi-day plan
    var place: String? = nil
    var note: String? = nil
    var isTentative = false // "not sure yet"
    var createdBy: String? = nil // the user id of whoever added it
    var tentativeBy: String? = nil // who marked it "not sure yet"; the other one confirms

    var isMeetup: Bool { kind == .meetup }
}

nonisolated enum PlanTiming: Equatable {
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

// The range calendar's rule, like flight apps: the first tap picks the first day, a later second
// tap ends the range, and any other tap starts again.
func rangeAfterTap(start: String?, end: String?, tapped: String) -> (start: String?, end: String?) {
    if let start, end == nil, tapped > start { return (start, tapped) }
    return (tapped, nil)
}

// "Mina's idea" on a plan my partner marked as a maybe, so I know it's mine to confirm.
func partnersIdea(_ plan: Plan, myID: String?, partnerName: String?) -> String? {
    guard plan.isTentative, let markedBy = plan.tentativeBy, markedBy != myID, let partnerName else { return nil }
    return "\(partnerName)’s idea"
}

// MARK: - Server

private let plansURL = "https://hongyeon-api.onrender.com/plans"

private func decodePlan(_ json: [String: Any]) -> Plan? {
    guard let id = json["id"] as? String, let title = json["title"] as? String,
          let kind = (json["kind"] as? String).flatMap(PlanKind.init(rawValue:)),
          let start = json["start"] as? String else { return nil }
    return Plan(id: id, title: title, kind: kind, start: start, end: json["end"] as? String,
                place: json["place"] as? String, note: json["note"] as? String,
                isTentative: json["tentative"] as? Bool ?? false, createdBy: json["created_by"] as? String,
                tentativeBy: json["tentative_by"] as? String)
}

private func authorizedRequest(_ url: String, method: String) -> URLRequest? {
    guard let token = SessionStore.load(), let url = URL(string: url) else { return nil }
    var request = URLRequest(url: url)
    request.httpMethod = method
    request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    return request
}

// The couple's plans, or nil if the request failed (so the app keeps what it has).
func fetchPlans() async -> [Plan]? {
    guard let request = authorizedRequest(plansURL, method: "GET") else { return nil }
    do {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = json["plans"] as? [[String: Any]] else { return nil }
        return list.compactMap(decodePlan)
    } catch {
        print("Loading plans failed: \(error.localizedDescription)")
        return nil
    }
}

// Adds a new plan or saves changes to one; returns the plan as the server stored it.
func sendPlan(_ plan: Plan, isNew: Bool) async -> Plan? {
    guard var request = authorizedRequest(isNew ? plansURL : "\(plansURL)/\(plan.id)", method: isNew ? "POST" : "PUT")
    else { return nil }
    let body: [String: Any] = [
        "title": plan.title, "kind": plan.kind.rawValue, "start": plan.start,
        "end": plan.end ?? NSNull(), "place": plan.place ?? NSNull(), "note": plan.note ?? NSNull(),
        "tentative": plan.isTentative,
    ]
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = try? JSONSerialization.data(withJSONObject: body)
    do {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        return decodePlan(json)
    } catch {
        print("Saving a plan failed: \(error.localizedDescription)")
        return nil
    }
}

func removePlan(id: String) async -> Bool {
    guard let request = authorizedRequest("\(plansURL)/\(id)", method: "DELETE") else { return false }
    do {
        let (_, response) = try await URLSession.shared.data(for: request)
        return (response as? HTTPURLResponse)?.statusCode == 200
    } catch {
        print("Deleting a plan failed: \(error.localizedDescription)")
        return false
    }
}
