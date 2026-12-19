import Testing
import Foundation
@testable import Blockey

/// The New block page's start and length limits (docs/ui-spec-new-block.md, 4.2, with the owner's
/// Q1: a manual add may go anywhere in the calendar day, same as drag, so there is no "not before
/// now" and no planning window here). Calendars keep the machine's identifier (Buddhist here) and
/// pin only the zone.
@Suite("New block range")
struct NewBlockRangeTests {

    private let cal = TestDates.calendar(timeZone: TimeZone(identifier: "UTC"))
    private var day: Date { TestDates.ordinaryDay(in: cal) }
    private let presets = ComposerDraft.presetDurations

    private func at(_ h: Int, _ m: Int = 0) -> Date {
        cal.date(byAdding: .minute, value: h * 60 + m, to: cal.startOfDay(for: day)) ?? day
    }
    private func span(_ h1: Int, _ m1: Int, _ h2: Int, _ m2: Int) -> TimeRange {
        TimeRange(start: at(h1, m1), end: at(h2, m2))
    }

    // MARK: Limits

    @Test("The legal starts are the whole calendar day")
    func earliest() {
        #expect(NewBlockRange.earliestStart(day: at(14, 41), calendar: cal) == at(0))
    }

    @Test("Latest start leaves room for the length and sits on the 5 grid")
    func latest() {
        #expect(NewBlockRange.latestStart(minutes: 480, day: day, calendar: cal) == at(16))
        #expect(NewBlockRange.latestStart(minutes: 60, day: day, calendar: cal) == at(23))
        #expect(NewBlockRange.latestStart(minutes: 45, day: day, calendar: cal) == at(23, 15))
        #expect(NewBlockRange.latestStart(minutes: 5, day: day, calendar: cal) == at(23, 55))
        // Off the grid length: round the start down so the block still ends by midnight.
        #expect(NewBlockRange.latestStart(minutes: 47, day: day, calendar: cal) == at(23, 10))
    }

    @Test("Short and long days use elapsed minutes")
    func dstDays() throws {
        var ny = TestDates.calendar(timeZone: TimeZone(identifier: "America/New_York"))
        ny.timeZone = try #require(TimeZone(identifier: "America/New_York"))
        var probe = ny.startOfDay(for: .now)
        var seen: [TimeInterval: Date] = [:]
        // The next two zone transitions are one spring and one fall, in either order.
        for _ in 0..<2 {
            let t = try #require(ny.timeZone.nextDaylightSavingTimeTransition(after: probe))
            let transitionDay = ny.startOfDay(for: t)
            seen[TestDates.dayLength(transitionDay, in: ny)] = transitionDay
            probe = t
        }
        let short = try #require(seen[23 * 3600])
        let long = try #require(seen[25 * 3600])
        #expect(ManualEdit.roomToMidnight(start: short, calendar: ny) == 1380)
        #expect(ManualEdit.roomToMidnight(start: long, calendar: ny) == 1500)
        // One hour before the next midnight is 23:00 on the wall, on every kind of day.
        for d in [short, long] {
            let latest = NewBlockRange.latestStart(minutes: 60, day: d, calendar: ny)
            #expect(ny.component(.hour, from: latest) == 23)
            #expect(ny.component(.minute, from: latest) == 0)
            let range = TimeRange(start: latest, duration: 3600)
            #expect(ManualEdit.daysCovered(by: range, calendar: ny).count == 1)
            #expect(NewBlockRange.validate(range, day: d, calendar: ny) == .ok)
        }
        // 480 minutes before midnight on the short day starts at 16:00 elapsed, 1380 - 480 = 900.
        #expect(NewBlockRange.latestStart(minutes: 480, day: short, calendar: ny)
                == ny.startOfDay(for: short).addingTimeInterval(900 * 60))
    }

    @Test("maxMinutes is the existing manual edit ceiling")
    func maxMinutes() {
        #expect(NewBlockRange.maxMinutes(start: at(9), calendar: cal) == 480)
        #expect(NewBlockRange.maxMinutes(start: at(22), calendar: cal) == 120)
        #expect(NewBlockRange.maxMinutes(start: at(23, 58), calendar: cal) == 0)
        for start in [at(0), at(9), at(22), at(23, 30)] {
            #expect(NewBlockRange.maxMinutes(start: start, calendar: cal)
                    == ManualEdit.maxMinutes(start: start, calendar: cal))
        }
    }

    @Test("A length is clamped to the room, and never below 5")
    func clampMinutes() {
        #expect(NewBlockRange.clampMinutes(480, start: at(22), calendar: cal) == 120)
        #expect(NewBlockRange.clampMinutes(5, start: at(22), calendar: cal) == 5)
        #expect(NewBlockRange.clampMinutes(60, start: at(9), calendar: cal) == 60)
        // No room at all: the floor, so a range `5...0` is never built. validate refuses it.
        #expect(NewBlockRange.clampMinutes(60, start: at(23, 58), calendar: cal) == 5)
    }

    @Test("A start is moved to the nearest legal 5 minute time for the length")
    func clampStart() {
        #expect(NewBlockRange.clampStart(at(23, 30), minutes: 60, day: day, calendar: cal) == at(23))
        #expect(NewBlockRange.clampStart(at(23, 30), minutes: 30, day: day, calendar: cal) == at(23, 30))
        #expect(NewBlockRange.clampStart(at(10, 7), minutes: 30, day: day, calendar: cal) == at(10, 5))
        #expect(NewBlockRange.clampStart(at(10, 8), minutes: 30, day: day, calendar: cal) == at(10, 10))
        // A start before the day (a stale value from yesterday) comes back to midnight.
        let yesterday = cal.date(byAdding: .day, value: -1, to: at(9)) ?? at(9)
        #expect(NewBlockRange.clampStart(yesterday, minutes: 30, day: day, calendar: cal) == at(0))
    }

    @Test("The wheel offers every 5 minute start the length allows, and minutes in fives")
    func wheelValues() {
        let all = NewBlockRange.startOptions(minutes: 60, day: day, calendar: cal)
        #expect(all.first == at(0))
        #expect(all.last == at(23))
        #expect(all.count == 23 * 12 + 1)
        #expect(all == all.sorted())
        #expect(NewBlockRange.minuteValues == Array(stride(from: 0, through: 55, by: 5)))
        // Every option, with that length, is a legal range.
        for start in all {
            #expect(NewBlockRange.validate(TimeRange(start: start, duration: 3600), day: day, calendar: cal) == .ok)
        }
    }

    // MARK: Opening

    @Test("The default start rounds up to the next 5 and the room shrinks with it")
    func opening() {
        // 13:52 with 15 minutes of room: 13:55, 12 minutes left, so a 10 minute block.
        let a = NewBlockRange.opening(requestStart: at(13, 52), requestRoom: 15 * 60, presets: presets, calendar: cal)
        #expect(a.start == at(13, 55))
        #expect(a.minutes == 10)
        // On the grid with plenty of room: 30.
        let b = NewBlockRange.opening(requestStart: at(10), requestRoom: 3 * 3600, presets: presets, calendar: cal)
        #expect(b.start == at(10))
        #expect(b.minutes == 30)
        // Room for 20: the longest preset that fits.
        let c = NewBlockRange.opening(requestStart: at(14), requestRoom: 20 * 60, presets: presets, calendar: cal)
        #expect(c.start == at(14))
        #expect(c.minutes == 15)
        let d = NewBlockRange.opening(requestStart: at(10, 3), requestRoom: 15 * 60, presets: presets, calendar: cal)
        #expect(d.start == at(10, 5))
        #expect(d.minutes == 10)
    }

    @Test("The default never runs past the room it was given")
    func openingStaysInRoom() {
        for startMinute in stride(from: 0, to: 60, by: 1) {
            for roomMinutes in [15, 16, 19, 20, 29, 30, 44, 45, 61, 200] {
                let start = at(10, startMinute)
                let room = TimeInterval(roomMinutes * 60)
                let opened = NewBlockRange.opening(requestStart: start, requestRoom: room, presets: presets, calendar: cal)
                #expect(opened.start >= start)
                #expect(opened.start.addingTimeInterval(TimeInterval(opened.minutes * 60))
                        <= start.addingTimeInterval(room),
                        "start \(startMinute) room \(roomMinutes)")
            }
        }
    }

    // MARK: Validation

    @Test("Inside the day and 1 to the ceiling is fine, ending exactly at midnight too")
    func validOk() {
        #expect(NewBlockRange.validate(span(9, 0, 9, 30), day: day, calendar: cal) == .ok)
        #expect(NewBlockRange.validate(span(23, 0, 24, 0), day: day, calendar: cal) == .ok)
        #expect(NewBlockRange.validate(span(0, 0, 8, 0), day: day, calendar: cal) == .ok)
        // Before now and outside the planning hours are not limits (owner Q1).
        #expect(NewBlockRange.validate(span(2, 0, 3, 0), day: day, calendar: cal) == .ok)
    }

    @Test("Leaving the day is refused, whichever end")
    func leavesDay() {
        #expect(NewBlockRange.validate(span(23, 30, 24, 30), day: day, calendar: cal) == .leavesDay)
        let before = TimeRange(start: at(0).addingTimeInterval(-1800), end: at(0, 30))
        #expect(NewBlockRange.validate(before, day: day, calendar: cal) == .leavesDay)
    }

    @Test("Length outside 1 minute to the ceiling is refused with the ceiling named")
    func lengthOut() {
        #expect(NewBlockRange.validate(span(9, 0, 17, 1), day: day, calendar: cal) == .lengthOutOfRange(maxMinutes: 480))
        #expect(NewBlockRange.validate(TimeRange(start: at(9), duration: 0), day: day, calendar: cal)
                == .lengthOutOfRange(maxMinutes: 480))
        #expect(NewBlockRange.validate(TimeRange(start: at(9), duration: 30), day: day, calendar: cal)
                == .lengthOutOfRange(maxMinutes: 480))
        #expect(NewBlockRange.validate(TimeRange(start: at(9), duration: 60), day: day, calendar: cal) == .ok)
    }

    @Test("Documented choice: from 23:56 on, maxMinutes floors to 5, so even a 3 minute block fits no ceiling")
    func lateNight() {
        #expect(NewBlockRange.validate(TimeRange(start: at(23, 57), duration: 180), day: day, calendar: cal)
                == .lengthOutOfRange(maxMinutes: 0))
        #expect(NewBlockRange.validate(TimeRange(start: at(23, 55), duration: 300), day: day, calendar: cal) == .ok)
    }

    @Test("The midnight trap: crossesMidnightByEdit calls a new range unchanged, so it cannot be the gate")
    func midnightTrap() {
        let r = span(23, 30, 24, 30)
        #expect(!ManualEdit.crossesMidnightByEdit(original: r, proposed: r, calendar: cal))
        #expect(NewBlockRange.validate(r, day: day, calendar: cal) == .leavesDay)
    }

    @Test("Every legal start and length touches exactly one day")
    func singleDay() {
        for minutes in [5, 15, 45, 60, 125, 480] {
            for start in stride(from: 0, through: 24 * 60, by: 35) {
                let candidate = at(0, start)
                guard candidate < at(24) else { continue }
                let range = TimeRange(start: candidate, duration: TimeInterval(minutes * 60))
                guard NewBlockRange.validate(range, day: day, calendar: cal) == .ok else { continue }
                #expect(ManualEdit.daysCovered(by: range, calendar: cal).count == 1,
                        "\(minutes) from \(start)")
            }
        }
    }
}
