//
//  HongyeonTests.swift
//  HongyeonTests
//
//  Created by Sangha Jeon on 12/13/26.
//

import CoreGraphics
import Foundation
import Testing
@testable import Hongyeon

// Noon on a "yyyy-MM-dd" day in the phone's time zone, clear of midnight and daylight-saving edges.
private func noon(_ day: String) -> Date {
    anniversaryFormatter.date(from: day)!.addingTimeInterval(12 * 60 * 60)
}

struct DayCountTests {
    @Test func anniversaryItselfIsDayOne() {
        #expect(dayNumber(since: "2025-03-14", today: noon("2025-03-14")) == 1)
        #expect(dayNumber(since: "2025-03-14", today: noon("2025-03-15")) == 2)
    }

    @Test func dateStillAheadOnThisPhoneCountsAsDayOne() {
        #expect(dayNumber(since: "2025-03-15", today: noon("2025-03-14")) == 1)
    }
}

struct MilestoneTests {
    @Test(arguments: [(1, 100), (99, 100), (100, 200), (275, 300), (999, 1000)])
    func nextMilestone(day: Int, expected: Int) {
        #expect(nextMilestoneDay(after: day) == expected)
    }
}

struct ThreadEntryTests {
    @Test func milestoneThenFirstYear() {
        // Dec 8, 2025 is Day 270: Day 300 is 30 days away, one year is Mar 14 (96 days).
        let entries = upcomingThreadEntries(anniversary: "2025-03-14", today: noon("2025-12-08"))
        #expect(entries.map(\.title) == ["Day 300", "One year"])
        #expect(entries.map(\.daysAway) == [30, 96])
    }

    @Test func soonerAnniversaryComesFirst() {
        // Dec 20, 2025 is Day 354: one year is 12 days away, Day 400 is 46.
        let entries = upcomingThreadEntries(anniversary: "2025-01-01", today: noon("2025-12-20"))
        #expect(entries.map(\.title) == ["One year", "Day 400"])
        #expect(entries.map(\.daysAway) == [12, 46])
    }

    @Test func anniversaryDayShowsToday() {
        let yearly = upcomingThreadEntries(anniversary: "2025-03-14", today: noon("2026-03-14")).first { $0.isYearly }
        #expect(yearly?.title == "One year")
        #expect(yearly?.daysAway == 0)
    }

    @Test func dayAfterMovesToNextYear() {
        let yearly = upcomingThreadEntries(anniversary: "2025-03-14", today: noon("2026-03-15")).first { $0.isYearly }
        #expect(yearly?.title == "Two years")
        #expect(yearly?.daysAway == 364)
    }

    @Test func leapDayFallsOnFebruary28() {
        let yearly = nextYearlyAnniversary(of: "2024-02-29", today: noon("2025-01-01"))
        #expect(yearly.map { anniversaryFormatter.string(from: $0.date) } == "2025-02-28")
        #expect(yearly?.years == 1)
    }

    @Test func unreadableDateGivesNoEntries() {
        #expect(upcomingThreadEntries(anniversary: "not a date", today: noon("2025-12-08")).isEmpty)
    }

    @Test(arguments: [(1, "One year"), (2, "Two years"), (21, "Twenty-one years")])
    func yearsAreSpelledOut(years: Int, expected: String) {
        #expect(yearsTitle(years) == expected)
    }
}

struct CompassTests {
    @Test(arguments: [(350.0, 10.0, 20.0), (10.0, 350.0, -20.0), (720.0, 30.0, 30.0), (90.0, 90.0, 0.0)])
    func needleTakesTheShorterWay(from: Double, to: Double, turn: Double) {
        #expect(shortestTurn(from: from, to: to) == turn)
    }

    @Test func locationGoesStaleAfterThreeHours() {
        let now = noon("2025-12-08")
        #expect(!isLocationStale(updatedAt: now.addingTimeInterval(-(3 * 3600 - 60)), now: now))
        #expect(isLocationStale(updatedAt: now.addingTimeInterval(-(3 * 3600 + 60)), now: now))
    }
}

struct RopeTests {
    private let size = CGSize(width: 390, height: 120)

    private func lengths(_ points: [CGPoint]) -> [CGFloat] {
        zip(points, points.dropFirst()).map { (a: CGPoint, b: CGPoint) -> CGFloat in hypot(b.x - a.x, b.y - a.y) }
    }

    @Test func settledThreadHangsBetweenItsEnds() {
        let rope = Rope()
        rope.step(now: Date(), size: size, looseEnd: false, still: true)
        #expect(rope.points.first == CGPoint(x: size.width * 0.09, y: size.height * 0.26))
        #expect(rope.points.last == CGPoint(x: size.width * 0.91, y: size.height * 0.22))
        // It sags: the middle hangs below both ends.
        let middle = rope.points[rope.points.count / 2]
        #expect(middle.y > rope.points.first!.y + 10)
        // Every segment keeps roughly the same length (no stretching apart).
        let spread = lengths(rope.points)
        #expect(spread.max()! - spread.min()! < 1)
    }

    @Test func tugAndReleaseStaysFinite() {
        let rope = Rope()
        var now = Date()
        rope.step(now: now, size: size, looseEnd: false, still: false)
        #expect(rope.grab(near: rope.points[13]))
        rope.grabPoint = CGPoint(x: 200, y: 115)
        for _ in 0..<60 {
            now += 1.0 / 60
            rope.step(now: now, size: size, looseEnd: false, still: false)
        }
        rope.grabbed = nil
        for _ in 0..<300 {
            now += 1.0 / 60
            rope.step(now: now, size: size, looseEnd: false, still: false)
        }
        #expect(rope.points.allSatisfy { $0.x.isFinite && $0.y.isFinite })
        #expect(rope.points.allSatisfy { abs($0.x) < size.width * 2 && abs($0.y) < size.height * 4 })
    }

    @Test func looseEndHangsFromMyEnd() {
        let rope = Rope()
        rope.step(now: Date(), size: size, looseEnd: true, still: true)
        #expect(rope.points.first == CGPoint(x: size.width * 0.3, y: size.height * 0.14))
        #expect(rope.points.last!.y > rope.points.first!.y + 50)
    }
}
