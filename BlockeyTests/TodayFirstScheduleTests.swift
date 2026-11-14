import Testing
import Foundation
@testable import Blockey

/// The pure layer under the Today-first UI (docs/ui-spec-today-first.md, sections 1.2, 1.3, 4):
/// the plannable window, resolving a tap against free gaps, and fitting a length. Dates are
/// built with `Calendar.current` through `TestDates`, pinned to UTC so the grid is the same
/// on every machine.
private let cal: Calendar = TestDates.calendar(timeZone: TimeZone(identifier: "UTC")!)
private let day = TestDates.ordinaryDay(in: cal)

private func at(_ hour: Int, _ minute: Int = 0, on date: Date? = nil) -> Date {
    let base = cal.startOfDay(for: date ?? day)
    return cal.date(byAdding: .minute, value: hour * 60 + minute, to: base) ?? base
}

private func span(_ h1: Int, _ m1: Int, _ h2: Int, _ m2: Int) -> TimeRange {
    TimeRange(start: at(h1, m1), end: at(h2, m2))
}

private let workday = span(7, 0, 22, 0)

private func dayOffset(_ n: Int) -> Date {
    cal.date(byAdding: .day, value: n, to: day) ?? day
}

private func window(on date: Date) -> TimeRange {
    TimeRange(start: at(7, on: date), end: at(22, on: date))
}

// MARK: - plannableWindow

@Suite("plannableWindow")
struct PlannableWindowTests {

    private func plannable(_ selected: Date, now: Date) -> TimeRange {
        DaySchedule.plannableWindow(window: window(on: selected), selectedDate: selected, now: now, calendar: cal)
    }

    @Test("Today starts at now, and ends where the window ends")
    func todayNeverBeforeNow() {
        let result = plannable(day, now: at(10, 15))
        #expect(result == TimeRange(start: at(10, 15), end: at(22)))
    }

    @Test("Today before the window opens keeps the whole window")
    func todayBeforeWindow() {
        #expect(plannable(day, now: at(5)) == workday)
    }

    @Test("Today after the window closes is empty, never backwards")
    func todayAfterWindow() {
        let result = plannable(day, now: at(23))
        #expect(result.isEmpty)
        #expect(result.end >= result.start)
    }

    @Test("A future day is the whole window, whatever time it is now")
    func futureUnchanged() {
        let tomorrow = dayOffset(1)
        #expect(plannable(tomorrow, now: at(10)) == window(on: tomorrow))
        #expect(plannable(dayOffset(30), now: at(23, 59)) == window(on: dayOffset(30)))
    }

    @Test("A day that has passed is empty, at any time of the current day")
    func pastIsEmpty() {
        let yesterday = dayOffset(-1)
        for now in [at(0, 0), at(10), at(23, 59)] {
            #expect(plannable(yesterday, now: now).isEmpty)
        }
        #expect(plannable(dayOffset(-40), now: at(10)).isEmpty)
    }

    @Test("A past day yields no gaps, so stamping tools that read the window plan nothing")
    func pastDayHasNoGaps() {
        let yesterday = dayOffset(-1)
        let gaps = DaySchedule.gaps(busy: [], within: plannable(yesterday, now: at(10)))
        #expect(gaps.isEmpty)
        #expect(DaySchedule.firstFit(duration: 15 * 60, in: gaps) == nil)
    }

    @Test("The first instant of today counts as today, the last instant of yesterday does not")
    func midnightBoundary() {
        let justBeforeMidnight = at(23, 59)
        #expect(plannable(day, now: justBeforeMidnight).isEmpty)  // today, window closed
        let tomorrowMidnight = at(0, 0, on: dayOffset(1))
        #expect(plannable(day, now: tomorrowMidnight).isEmpty)    // now yesterday's view: passed
        #expect(plannable(dayOffset(1), now: tomorrowMidnight) == window(on: dayOffset(1)))
    }
}

// MARK: - resolveTap

@Suite("Resolving a tap on free time")
struct ResolveTapTests {

    private func resolve(_ tapped: Date, busy: [TimeRange] = [], plannable: TimeRange? = nil,
                         snap: Int = 15) -> DaySchedule.TapResolution {
        DaySchedule.resolveTap(at: tapped, busy: busy, window: workday,
                               plannableWindow: plannable ?? workday,
                               snapMinutes: snap, calendar: cal)
    }

    @Test("Mid-gap: snaps to the grid and reports room to the end of the gap")
    func midGap() {
        #expect(resolve(at(10, 7), busy: [span(9, 0, 9, 30), span(12, 0, 13, 0)])
                == .slot(start: at(10, 0), room: 2 * 3600))
        #expect(resolve(at(10, 8), busy: [span(12, 0, 13, 0)])
                == .slot(start: at(10, 15), room: 105 * 60))
    }

    @Test("Snap first, then clamp: a gap starting at 10:50 never snaps back into the meeting")
    func snapThenClampAtStart() {
        let busy = [span(9, 0, 10, 50), span(12, 0, 13, 0)]
        // 10:52 snaps to 10:45 on a 15 minute grid, which is inside the meeting; the clamp
        // moves it to the gap start.
        #expect(resolve(at(10, 52), busy: busy) == .slot(start: at(10, 50), room: 70 * 60))
    }

    @Test("Snap first, then clamp: a tap near the end keeps 15 minutes inside the gap")
    func clampAtEnd() {
        let busy = [span(9, 0, 10, 0), span(11, 0, 12, 0)]
        // 10:58 snaps to 11:00, which is the meeting. Latest start is 10:45.
        #expect(resolve(at(10, 58), busy: busy) == .slot(start: at(10, 45), room: 15 * 60))
    }

    @Test("A gap exactly 15 minutes long is usable")
    func exactlyMinimum() {
        let busy = [span(9, 0, 10, 0), span(10, 15, 11, 0)]
        #expect(resolve(at(10, 5), busy: busy) == .slot(start: at(10, 0), room: 15 * 60))
    }

    @Test("A tap inside a meeting or a block is busy")
    func busy() {
        #expect(resolve(at(9, 30), busy: [span(9, 0, 10, 0)]) == .rejected(.busy))
        // The start of a busy range is busy; its end is free (half-open).
        #expect(resolve(at(9, 0), busy: [span(9, 0, 10, 0)]) == .rejected(.busy))
        #expect(resolve(at(10, 0), busy: [span(9, 0, 10, 0)]) == .slot(start: at(10, 0), room: 12 * 3600))
    }

    @Test("A gap under 15 minutes is too short")
    func tooShort() {
        let busy = [span(9, 0, 10, 0), span(10, 10, 11, 0)]
        #expect(resolve(at(10, 3), busy: busy) == .rejected(.tooShort))
    }

    @Test("Before now on today is passed")
    func passed() {
        let plannable = TimeRange(start: at(10, 30), end: at(22))
        #expect(resolve(at(8), plannable: plannable) == .rejected(.passed))
        #expect(resolve(at(10, 29), plannable: plannable) == .rejected(.passed))
        // At now exactly is allowed, and cannot start before now.
        #expect(resolve(at(10, 30), plannable: plannable) == .slot(start: at(10, 30), room: 11.5 * 3600))
    }

    @Test("A snap that would round back before now is clamped to now")
    func snapNeverBeforeNow() {
        let plannable = TimeRange(start: at(10, 50), end: at(22))
        #expect(resolve(at(10, 52), plannable: plannable) == .slot(start: at(10, 50), room: 670 * 60))
    }

    @Test("A past day is passed everywhere inside the window")
    func pastDay() {
        let empty = TimeRange(start: at(7), end: at(7))
        #expect(resolve(at(12), plannable: empty) == .rejected(.passed))
    }

    @Test("Outside the planning window is outsideHours, before the open and from the close")
    func outsideHours() {
        #expect(resolve(at(6, 59)) == .rejected(.outsideHours))
        #expect(resolve(at(22, 0)) == .rejected(.outsideHours))
        #expect(resolve(at(23)) == .rejected(.outsideHours))
        // Outside hours wins over passed: after the window on today.
        #expect(resolve(at(23), plannable: TimeRange(start: at(23, 30), end: at(23, 30))) == .rejected(.outsideHours))
    }

    @Test("Every snap size gives a start inside the gap with the minimum block fitting")
    func snapSizes() {
        let busy = [span(9, 0, 10, 50), span(11, 20, 13, 0)]
        for snap in [5, 10, 15, 30, 0] {
            for minute in stride(from: 0, to: 30, by: 1) {
                let tapped = at(10, 50 + minute)
                guard case .slot(let start, let room) = resolve(tapped, busy: busy, snap: snap) else {
                    Issue.record("snap \(snap) minute \(minute) was rejected")
                    continue
                }
                #expect(start >= at(10, 50))
                #expect(start.addingTimeInterval(15 * 60) <= at(11, 20))
                #expect(room >= 15 * 60)
                #expect(start.addingTimeInterval(room) == at(11, 20))
            }
        }
    }

    @Test("Snap grids of 5, 10, 15 and 30 minutes land where the grid says")
    func snapGrid() {
        let expected: [(snap: Int, start: Date)] = [(5, at(10, 5)), (10, at(10, 10)), (15, at(10, 0)), (30, at(10, 0))]
        for (snap, start) in expected {
            #expect(resolve(at(10, 7), snap: snap) == .slot(start: start, room: at(22).timeIntervalSince(start)))
        }
    }

    @Test("Never returns a range overlapping busy, over many layouts")
    func neverOverlapsBusy() {
        var rng = SplitMix(seed: 42)
        for _ in 0..<300 {
            let busy = (0..<Int(rng.next(in: 0...6))).map { _ -> TimeRange in
                let start = Int(rng.next(in: 6...21)) * 60 + Int(rng.next(in: 0...3)) * 15
                let length = Int(rng.next(in: 1...8)) * 15
                return TimeRange(start: at(0).addingTimeInterval(TimeInterval(start * 60)),
                                 end: at(0).addingTimeInterval(TimeInterval((start + length) * 60)))
            }
            let nowMinute = Int(rng.next(in: 6...22)) * 60
            let plannable = TimeRange(start: at(0).addingTimeInterval(TimeInterval(nowMinute * 60)), end: at(22))
            let tapMinute = Int(rng.next(in: 0...1439))
            let snap = [5, 10, 15, 30][Int(rng.next(in: 0...3))]
            let tapped = at(0).addingTimeInterval(TimeInterval(tapMinute * 60))
            if case .slot(let start, let room) = resolve(tapped, busy: busy, plannable: plannable, snap: snap) {
                let block = TimeRange(start: start, duration: 15 * 60)
                #expect(!busy.contains { $0.overlaps(block) })
                #expect(start >= plannable.start)
                let full = TimeRange(start: start, duration: room)
                #expect(!busy.contains { $0.overlaps(full) })
                #expect(workday.contains(full))
            }
        }
    }
}

// MARK: - first-fit never overlaps a fixed event

@Suite("First fit never overlaps a fixed event")
struct FirstFitSafetyTests {

    @Test("No gap, no start: firstFit is nil, never a fallback time")
    func noGap() {
        let busy = [span(7, 0, 22, 0)]
        let gaps = DaySchedule.gaps(busy: busy, within: workday, minimumDuration: 15 * 60)
        #expect(gaps.isEmpty)
        #expect(DaySchedule.firstFit(duration: 15 * 60, in: gaps) == nil)
        #expect(DaySchedule.firstFreeSlot(busy: busy, plannableWindow: workday, snapMinutes: 15, calendar: cal) == nil)
    }

    @Test("Only slivers left: nothing, even though gaps exist")
    func onlySlivers() {
        let busy = [span(7, 0, 9, 55), span(10, 0, 21, 50), span(21, 55, 22, 0)]
        #expect(DaySchedule.firstFreeSlot(busy: busy, plannableWindow: workday, snapMinutes: 15, calendar: cal) == nil)
    }

    @Test("A gap starting off the grid is not snapped back into the meeting")
    func offGridGapStart() throws {
        let busy = [span(9, 0, 10, 50)]
        let slot = try #require(DaySchedule.firstFreeSlot(busy: busy, plannableWindow: span(9, 0, 22, 0),
                                                         snapMinutes: 15, calendar: cal))
        // Rounded to nearest, 10:50 would be 10:45 and overlap. Up gives 11:00.
        #expect(slot.start == at(11, 0))
        #expect(!busy.contains { $0.overlaps(TimeRange(start: slot.start, duration: 15 * 60)) })
    }

    @Test("A tight gap clamps back to the gap start rather than spilling into the next meeting")
    func tightGap() throws {
        let busy = [span(9, 0, 10, 50), span(11, 5, 12, 0)]
        let slot = try #require(DaySchedule.firstFreeSlot(busy: busy, plannableWindow: span(9, 0, 22, 0),
                                                         snapMinutes: 15, calendar: cal))
        #expect(slot.start == at(10, 50))
        #expect(slot.room == 15 * 60)
    }

    @Test("Today: the slot is never before now")
    func notBeforeNow() throws {
        let plannable = TimeRange(start: at(10, 20), end: at(22))
        let slot = try #require(DaySchedule.firstFreeSlot(busy: [], plannableWindow: plannable,
                                                         snapMinutes: 15, calendar: cal))
        #expect(slot.start >= at(10, 20))
    }

    @Test("Over many layouts the start and the room never overlap busy time")
    func property() {
        var rng = SplitMix(seed: 7)
        for _ in 0..<300 {
            let busy = (0..<Int(rng.next(in: 0...8))).map { _ -> TimeRange in
                let start = Int(rng.next(in: 6...21)) * 60 + Int(rng.next(in: 0...11)) * 5
                let length = Int(rng.next(in: 1...24)) * 5
                return TimeRange(start: at(0).addingTimeInterval(TimeInterval(start * 60)),
                                 end: at(0).addingTimeInterval(TimeInterval((start + length) * 60)))
            }
            let fromMinute = Int(rng.next(in: 7...21)) * 60 + Int(rng.next(in: 0...59))
            let plannable = TimeRange(start: at(0).addingTimeInterval(TimeInterval(fromMinute * 60)), end: at(22))
            let snap = [5, 10, 15, 30][Int(rng.next(in: 0...3))]
            let slot = DaySchedule.firstFreeSlot(busy: busy, plannableWindow: plannable, snapMinutes: snap, calendar: cal)
            let reference = DaySchedule.firstFit(duration: 15 * 60,
                                                 in: DaySchedule.gaps(busy: busy, within: plannable, minimumDuration: 15 * 60))
            #expect((slot == nil) == (reference == nil), "a slot exists exactly when a 15 minute gap does")
            if let slot {
                let room = TimeRange(start: slot.start, duration: slot.room)
                #expect(!busy.contains { $0.overlaps(room) })
                #expect(slot.room >= 15 * 60)
                #expect(plannable.contains(room))
            }
            if let reference {
                #expect(!busy.contains { $0.overlaps(reference) })
            }
        }
    }
}

// MARK: - fitting a length

@Suite("Fitting a length to the free time")
struct FitLengthTests {

    @Test("A wanted length is cut to what is free, never raised")
    func clamp() {
        #expect(DaySchedule.fitMinutes(60, availableMinutes: 45) == 45)
        #expect(DaySchedule.fitMinutes(30, availableMinutes: 45) == 30)
        #expect(DaySchedule.fitMinutes(45, availableMinutes: 45) == 45)
        #expect(DaySchedule.fitMinutes(30, availableMinutes: 0) == 0)
        #expect(DaySchedule.fitMinutes(30, availableMinutes: -5) == 0)
        #expect(DaySchedule.fitMinutes(-10, availableMinutes: 45) == 0)
    }

    @Test("Room becomes whole minutes, rounded down")
    func roomMinutes() {
        #expect(DaySchedule.availableMinutes(room: 45 * 60) == 45)
        #expect(DaySchedule.availableMinutes(room: 45 * 60 + 59) == 45)
        #expect(DaySchedule.availableMinutes(room: -10) == 0)
    }

    @Test("A fresh sheet starts on 30m, or the longest preset that fits")
    func defaultLength() {
        let presets = ComposerDraft.presetDurations
        #expect(DaySchedule.defaultMinutes(presets: presets, availableMinutes: 120) == 30)
        #expect(DaySchedule.defaultMinutes(presets: presets, availableMinutes: 30) == 30)
        #expect(DaySchedule.defaultMinutes(presets: presets, availableMinutes: 29) == 15)
        #expect(DaySchedule.defaultMinutes(presets: presets, availableMinutes: 15) == 15)
        #expect(DaySchedule.defaultMinutes(presets: presets, availableMinutes: 14) == nil)
    }
}

/// A small seeded generator, so the property tests are reproducible.
private struct SplitMix {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next(in range: ClosedRange<Int>) -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        z ^= z >> 31
        let width = UInt64(range.upperBound - range.lowerBound + 1)
        return UInt64(range.lowerBound) + z % width
    }
}
