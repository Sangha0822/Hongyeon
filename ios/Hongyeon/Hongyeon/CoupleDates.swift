//
//  CoupleDates.swift
//  Hongyeon
//

import Foundation

// One upcoming date hanging on Home's thread.
struct ThreadEntry: Equatable {
    let date: Date
    let daysAway: Int
    let title: String     // "Day 300", "One year", or a plan's title
    let isYearly: Bool
    var plan: Plan? = nil // set when this stop is one of our plans
}

// Milestones fall every 100 days. On Day 300 itself, the next one is Day 400.
func nextMilestoneDay(after day: Int) -> Int {
    (day / 100 + 1) * 100
}

// The next yearly anniversary on or after today, and which one it is (1 = one year).
// A Feb 29 start falls on Feb 28 in other years.
func nextYearlyAnniversary(of anniversary: String, today: Date) -> (date: Date, years: Int)? {
    guard let start = anniversaryFormatter.date(from: anniversary) else { return nil }
    let calendar = phoneCalendar()
    let todayStart = calendar.startOfDay(for: today)
    var years = 1
    while let date = calendar.date(byAdding: .year, value: years, to: start) {
        if calendar.startOfDay(for: date) >= todayStart { return (date, years) }
        years += 1
    }
    return nil
}

// The next milestone and the next yearly anniversary, soonest first.
func upcomingThreadEntries(anniversary: String, today: Date) -> [ThreadEntry] {
    guard let day = dayNumber(since: anniversary, today: today) else { return [] }
    let calendar = phoneCalendar()
    var entries: [ThreadEntry] = []

    let milestone = nextMilestoneDay(after: day)
    if let date = calendar.date(byAdding: .day, value: milestone - day, to: calendar.startOfDay(for: today)) {
        entries.append(ThreadEntry(date: date, daysAway: milestone - day, title: "Day \(milestone)", isYearly: false))
    }

    if let yearly = nextYearlyAnniversary(of: anniversary, today: today) {
        let daysAway = calendar.dateComponents([.day], from: calendar.startOfDay(for: today),
                                               to: calendar.startOfDay(for: yearly.date)).day ?? 0
        entries.append(ThreadEntry(date: yearly.date, daysAway: daysAway, title: yearsTitle(yearly.years), isYearly: true))
    }

    return entries.sorted { $0.daysAway < $1.daysAway }
}

// "One year", "Two years", "Twenty-one years".
func yearsTitle(_ years: Int) -> String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .spellOut
    formatter.locale = Locale(identifier: "en_US")
    let spelled = formatter.string(from: NSNumber(value: years)) ?? "\(years)"
    let word = spelled.prefix(1).uppercased() + spelled.dropFirst()
    return years == 1 ? "\(word) year" : "\(word) years"
}

// Same calendar as dayNumber, so every count on Home agrees.
func phoneCalendar() -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .autoupdatingCurrent
    return calendar
}
