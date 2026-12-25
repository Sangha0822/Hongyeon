//
//  HongyeonTests.swift
//  HongyeonTests
//
//  Created by Sangha Jeon on 12/13/26.
//

import CoreGraphics
import CoreLocation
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
    private let size = CGSize(width: 390, height: 130)

    private func lengths(_ points: [CGPoint]) -> [CGFloat] {
        zip(points, points.dropFirst()).map { (a: CGPoint, b: CGPoint) -> CGFloat in hypot(b.x - a.x, b.y - a.y) }
    }

    private func settled(_ side: Rope.Side) -> Rope {
        let rope = Rope(side: side)
        rope.step(now: Date(), size: size, still: true)
        return rope
    }

    @Test(arguments: [Rope.Side.left, .right])
    func threadIsTiedAtItsCornerAndRestsNearTheMiddle(side: Rope.Side) {
        let rope = settled(side)
        #expect(rope.points.first == rope.anchor(in: size))
        let tip = rope.points.last!, rest = rope.rest(in: size)
        #expect(hypot(tip.x - rest.x, tip.y - rest.y) < 12)
        // It keeps its spacing: no segment stretched or bunched up.
        let spread = lengths(rope.points)
        #expect(spread.max()! - spread.min()! < 1)
    }

    @Test func looseEndsAlmostMeetWithoutCrossing() {
        let left = settled(.left).points.last!, right = settled(.right).points.last!
        #expect(left.x < right.x)
        #expect(right.x - left.x < size.width * 0.2)
    }

    @Test func tipFollowsTheFingerThenSpringsBack() {
        let rope = Rope(side: .left)
        var now = Date()
        rope.step(now: now, size: size, still: false)
        rope.grabTip(at: CGPoint(x: 60, y: 125))
        rope.grabPoint = CGPoint(x: 60, y: 125)
        for _ in 0..<60 {
            now += 1.0 / 60
            rope.step(now: now, size: size, still: false)
        }
        // While held, the tip has glided over to the finger.
        let held = rope.points.last!
        #expect(hypot(held.x - 60, held.y - 125) < 8)
        rope.grabbed = nil
        for _ in 0..<600 {
            now += 1.0 / 60
            rope.step(now: now, size: size, still: false)
        }
        #expect(rope.points.allSatisfy { $0.x.isFinite && $0.y.isFinite })
        let tip = rope.points.last!, rest = rope.rest(in: size)
        #expect(hypot(tip.x - rest.x, tip.y - rest.y) < 40) // back near its resting spot, give or take the breeze
    }

    @Test func reachingBringsTheEndsCloser() {
        #expect(Rope.reach(at: 0) == 0)
        #expect(abs(Rope.reach(at: .pi / 1.2) - 1) < 0.0001)
        let left = Rope(side: .left), right = Rope(side: .right)
        let apart = right.rest(in: size).x - left.rest(in: size).x
        let leaning = right.rest(in: size, reach: 1).x - left.rest(in: size, reach: 1).x
        #expect(leaning > 0)                 // still not touching
        #expect(leaning < apart * 0.3)       // but much closer
    }
}

struct GhostTouchTests {
    private let size = CGSize(width: 390, height: 130)

    @Test func pullsThenLetsGoThenHides() {
        let rope = Rope(side: .left)
        let start = Date()
        rope.step(now: start, size: size, still: true)
        let ghost = GhostTouch()

        #expect(ghost.update(now: start, rope: rope, size: size) == nil)                      // waits 1.5 s
        #expect(ghost.update(now: start + 2.4, rope: rope, size: size) != nil)                // mid-pull
        #expect(rope.grabbed == rope.points.count - 1)                                        // holding the tip
        #expect(ghost.update(now: start + 3.7, rope: rope, size: size) == nil)                // let go, hidden
        #expect(rope.grabbed == nil)
        #expect(ghost.update(now: start + 10.4, rope: rope, size: size) != nil)               // again 8 s later
    }

    @Test func cancellingKeepsTheUsersHold() {
        let rope = Rope(side: .left)
        let start = Date()
        rope.step(now: start, size: size, still: true)
        let ghost = GhostTouch()
        _ = ghost.update(now: start, rope: rope, size: size)
        _ = ghost.update(now: start + 2.4, rope: rope, size: size)   // the ghost is pulling
        ghost.cancel()
        rope.grabTip(at: CGPoint(x: 100, y: 100))                    // the user's finger takes over
        _ = ghost.update(now: start + 3.7, rope: rope, size: size)   // a later frame must not let go
        #expect(rope.grabbed == rope.points.count - 1)
    }
}

struct KnotSceneTests {
    private let size = CGSize(width: 390, height: 180)

    // Runs the opening: the tips swing in over `approachFrames`, then tie and hang for `tiedFrames`.
    private func play(_ scene: KnotScene, approachFrames: Int = 110, tiedFrames: Int = 400) {
        var now = Date()
        for frame in 0..<approachFrames {
            now += 1.0 / 60
            scene.update(now: now, size: size, approach: CGFloat(frame) / CGFloat(approachFrames - 1), knotted: false, still: false)
        }
        for _ in 0..<tiedFrames {
            now += 1.0 / 60
            scene.update(now: now, size: size, approach: 1, knotted: true, still: false)
        }
    }

    @Test func tiedEndsStayTogetherAndHangInTheMiddle() {
        let scene = KnotScene()
        play(scene)
        let a = scene.left.points.last!, b = scene.right.points.last!
        #expect(a == b)
        let knot = scene.knot!
        #expect(abs(knot.x - size.width / 2) < size.width * 0.1)
        #expect(knot.y > scene.left.points.first!.y + 40)       // hangs well below the corners
        #expect(knot.y < size.height)                            // but stays on the art
        #expect(scene.left.points.allSatisfy { $0.x.isFinite && $0.y.isFinite })
    }

    @Test func aHeldTipLeadsTheOther() {
        let scene = KnotScene()
        play(scene, tiedFrames: 60)
        scene.left.grabTip(at: CGPoint(x: 120, y: 60))
        var now = Date() + 100
        for _ in 0..<90 {
            now += 1.0 / 60
            scene.update(now: now, size: size, approach: 1, knotted: true, still: false)
        }
        #expect(scene.right.points.last! == scene.left.points.last!)
        #expect(hypot(scene.knot!.x - 120, scene.knot!.y - 60) < 10)
    }

    @Test func reduceMotionSettlesStraightIntoTheKnot() {
        let scene = KnotScene()
        scene.update(now: Date(), size: size, approach: 1, knotted: true, still: true)
        #expect(scene.left.points.last! == scene.right.points.last!)
        #expect(scene.knot!.y > scene.left.points.first!.y + 40)
    }
}


struct PlanTimingTests {
    @Test func upcomingCountsWholeDays() {
        #expect(planTiming(start: "2026-12-20", end: nil, today: noon("2026-12-02")) == .upcoming(daysAway: 18))
        #expect(planTiming(start: "2026-12-20", end: nil, today: noon("2026-12-19")) == .upcoming(daysAway: 1))
    }

    @Test func firstDayIsToday() {
        #expect(planTiming(start: "2026-12-20", end: nil, today: noon("2026-12-20")) == .today)
        #expect(planTiming(start: "2026-12-20", end: "2026-12-27", today: noon("2026-12-20")) == .today)
    }

    @Test func laterDaysOfAVisitAreOngoing() {
        #expect(planTiming(start: "2026-12-20", end: "2026-12-27", today: noon("2026-12-22")) == .ongoing(day: 3, of: 8))
        #expect(planTiming(start: "2026-12-20", end: "2026-12-27", today: noon("2026-12-27")) == .ongoing(day: 8, of: 8))
    }

    @Test func dayAfterTheEndIsPast() {
        #expect(planTiming(start: "2026-12-20", end: "2026-12-27", today: noon("2026-12-28")) == .past)
        #expect(planTiming(start: "2026-12-20", end: nil, today: noon("2026-12-21")) == .past)
    }

    @Test func unreadableDateGivesNothing() {
        #expect(planTiming(start: "soon", end: nil, today: noon("2026-12-02")) == nil)
    }
}

struct PlanListTests {
    private let today = noon("2026-12-02")
    private let call = Plan(id: "1", title: "Movie night call", kind: .call, start: "2026-12-06")
    private let seoul = Plan(id: "2", title: "Winter in Seoul", kind: .meetup, start: "2026-12-20", end: "2026-12-27")
    private let tokyo = Plan(id: "3", title: "Tokyo", kind: .meetup, start: "2027-02-10", end: "2027-02-14")
    private let busan = Plan(id: "4", title: "Busan", kind: .meetup, start: "2026-11-01", end: "2026-11-03")

    @Test func heroIsTheSoonestMeetupThatHasntEnded() {
        #expect(nextMeetup(in: [tokyo, call, busan, seoul], today: today) == seoul)
    }

    @Test func aVisitInProgressStaysTheHero() {
        #expect(nextMeetup(in: [tokyo, seoul], today: noon("2026-12-23")) == seoul)
    }

    @Test func onlyMeetupsCanBeTheHero() {
        let birthday = Plan(id: "6", title: "Birthday", kind: .specialDay, start: "2026-12-04")
        #expect(nextMeetup(in: [call, birthday, busan], today: today) == nil)
    }

    @Test func pastPlansNewestFirst() {
        let older = Plan(id: "5", title: "First video date", kind: .call, start: "2026-10-01")
        #expect(pastPlans(in: [older, seoul, busan], today: today) == [busan, older])
    }

    @Test func upcomingPlansSoonestFirstWithoutTheHero() {
        let birthday = Plan(id: "6", title: "Birthday", kind: .specialDay, start: "2026-12-10")
        let upcoming = upcomingPlans(in: [tokyo, birthday, busan, seoul, call], today: today, skipping: seoul.id)
        #expect(upcoming == [call, birthday, tokyo])
    }

    @Test func aVisitInProgressIsStillUpcoming() {
        #expect(upcomingPlans(in: [seoul, busan], today: noon("2026-12-23")) == [seoul])
    }

    @Test func theNextThreePlansJoinTheThreadInDateOrder() {
        // Dec 2, 2026 with a Mar 14, 2026 anniversary is Day 264: Day 300 is 36 days away.
        let birthday = Plan(id: "6", title: "Birthday", kind: .specialDay, start: "2026-12-10")
        let entries = threadEntries(anniversary: "2026-03-14", plans: [tokyo, seoul, busan, birthday, call], today: today)
        #expect(entries.map(\.title) == ["Movie night call", "Birthday", "Winter in Seoul", "Day 300", "One year"])
    }

    @Test func plansHangOnTheThreadWithoutAnAnniversary() {
        let entries = threadEntries(anniversary: nil, plans: [seoul, call], today: today)
        #expect(entries.map(\.title) == ["Movie night call", "Winter in Seoul"])
        #expect(entries.map(\.plan) == [call, seoul])
    }
}

struct RangeTapTests {
    @Test func firstTapWithNothingPickedSetsTheFirstDay() {
        #expect(rangeAfterTap(start: nil, end: nil, tapped: "2026-12-20") == ("2026-12-20", nil))
    }

    @Test func secondLaterTapEndsTheRange() {
        #expect(rangeAfterTap(start: "2026-12-20", end: nil, tapped: "2026-12-27") == ("2026-12-20", "2026-12-27"))
    }

    @Test func earlierTapMovesTheStart() {
        #expect(rangeAfterTap(start: "2026-12-20", end: nil, tapped: "2026-12-18") == ("2026-12-18", nil))
    }

    @Test func tappingAfterARangeStartsOver() {
        #expect(rangeAfterTap(start: "2026-12-20", end: "2026-12-27", tapped: "2026-12-22") == ("2026-12-22", nil))
    }

    @Test func tappingTheSameDayKeepsOneDay() {
        #expect(rangeAfterTap(start: "2026-12-20", end: nil, tapped: "2026-12-20") == ("2026-12-20", nil))
    }
}

// Made-up coordinates on the equator and the date line, not real places.
struct BearingTests {
    private func point(_ lat: Double, _ lng: Double) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: lat, longitude: lng)
    }

    @Test(arguments: [(1.0, 0.0, 0.0), (0.0, 1.0, 90.0), (-1.0, 0.0, 180.0), (0.0, -1.0, 270.0)])
    func pointsTheRightWay(lat: Double, lng: Double, expected: Double) {
        #expect(abs(bearing(from: point(0, 0), to: point(lat, lng)) - expected) < 0.01)
    }

    @Test func crossingTheDateLineStillGoesEast() {
        #expect(abs(bearing(from: point(0, 179), to: point(0, -179)) - 90) < 0.01)
    }

    @Test func alwaysBetweenZeroAnd360() {
        let degrees = bearing(from: point(10, 10), to: point(9, 9.5))
        #expect(degrees >= 0 && degrees < 360)
    }
}

struct DistanceTextTests {
    private let us = Locale(identifier: "en_US")

    @Test func milesForLongDistancesInTheUS() {
        #expect(distanceText(meters: 5_000, locale: us) == "3 mi")
    }

    @Test func feetUpCloseInTheUS() {
        #expect(distanceText(meters: 100, locale: us) == "328 ft")
    }

    // Not en_GB: the UK measures road distances in miles, and the formatter knows it.
    @Test func kilometresOnAMetricPhone() {
        let text = distanceText(meters: 5_000, locale: Locale(identifier: "de_DE"))
        #expect(text.hasPrefix("5") && text.hasSuffix("km"))
    }
}

struct AccountStatusTests {
    @Test func signedInWithANameGoesHomeOrToPairing() {
        #expect(nextStatus(after: .ok(paired: true, hasName: true), current: .checking) == .paired)
        #expect(nextStatus(after: .ok(paired: false, hasName: true), current: .checking) == .unpaired)
    }

    @Test func noNameYetAsksForOne() {
        #expect(nextStatus(after: .ok(paired: false, hasName: false), current: .checking) == .needsName)
    }

    @Test func aRejectedSessionSignsOut() {
        #expect(nextStatus(after: .signedOut, current: .paired) == .signedOut)
    }

    @Test func noConnectionAtLaunchShowsUnreachable() {
        #expect(nextStatus(after: .failed, current: .checking) == .unreachable)
    }

    @Test func noConnectionLaterKeepsWhereYouAre() {
        // A dropped connection must never sign anyone out or bounce them off Home.
        #expect(nextStatus(after: .failed, current: .paired) == .paired)
        #expect(nextStatus(after: .failed, current: .needsName) == .needsName)
    }
}
