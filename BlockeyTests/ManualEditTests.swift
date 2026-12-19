import Testing
import Foundation
@testable import Blockey

/// E5a (#15): the one gate for drag, resize and the sheet. Pure, so every boundary is a test.
///
/// Two kinds of calendar on purpose. Daylight-saving cases use an explicit Gregorian calendar with
/// a fixed zone, because the only way to test "the 23 hour day" is to name it. Everything else
/// uses `Calendar.current` (Buddhist on the owner's Mac) through `TestDates`, which is what the
/// app sees.
@Suite("ManualEdit")
struct ManualEditTests {

    private func newYork() -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York") ?? .gmt
        return c
    }

    private func london() -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/London") ?? .gmt
        return c
    }

    private func date(_ c: Calendar, _ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        c.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min)) ?? .distantPast
    }

    /// An ordinary day in the machine's calendar and a time on it.
    private let cal = Calendar.current
    private func day() -> Date { TestDates.ordinaryDay(in: cal) }
    private func at(_ hour: Int, _ minute: Int = 0, on day: Date? = nil) -> Date {
        let base = day ?? self.day()
        return cal.date(bySettingHour: hour, minute: minute, second: 0, of: base) ?? base
    }
    private func range(_ h1: Int, _ h2: Int) -> TimeRange {
        TimeRange(start: at(h1), end: at(h2))
    }
    private func range(_ h1: Int, _ m1: Int, _ h2: Int, _ m2: Int) -> TimeRange {
        TimeRange(start: at(h1, m1), end: at(h2, m2))
    }
    private func fullDay() -> TimeRange {
        let start = cal.startOfDay(for: day())
        return TimeRange(start: start, end: cal.date(byAdding: .day, value: 1, to: start) ?? start)
    }

    // MARK: roomToMidnight and maxMinutes

    @Test func roomToMidnightIsElapsedTimeOnTheTwoDstDays() {
        let ny = newYork()
        #expect(ManualEdit.roomToMidnight(start: date(ny, 2027, 3, 14), calendar: ny) == 1380)
        #expect(ManualEdit.roomToMidnight(start: date(ny, 2027, 11, 7), calendar: ny) == 1500)
        let ldn = london()
        #expect(ManualEdit.roomToMidnight(start: date(ldn, 2027, 3, 28), calendar: ldn) == 1380)
        #expect(ManualEdit.roomToMidnight(start: date(ldn, 2027, 10, 31), calendar: ldn) == 1500)
        // An ordinary day is 1440 from its start.
        #expect(ManualEdit.roomToMidnight(start: date(ny, 2027, 6, 1), calendar: ny) == 1440)
    }

    @Test func roomToMidnightOnTheMachinesOwnCalendar() {
        #expect(ManualEdit.roomToMidnight(start: at(22), calendar: cal) == 120)
        #expect(ManualEdit.roomToMidnight(start: at(23, 58), calendar: cal) == 2)
    }

    @Test func maxMinutesIsCappedAt480AndRoundedDownToFive() {
        #expect(ManualEdit.maxMinutes(start: at(22), calendar: cal) == 120)
        #expect(ManualEdit.maxMinutes(start: at(16), calendar: cal) == 480)
        #expect(ManualEdit.maxMinutes(start: at(16, 3), calendar: cal) == 475)
        #expect(ManualEdit.maxMinutes(start: at(23, 58), calendar: cal) == 0)
        #expect(ManualEdit.maxMinutes(start: at(23), calendar: cal) == 60)
        #expect(ManualEdit.sheetCeilingMinutes == CustomLength.inboxMaximum)
    }

    @Test func theCapDoesNotHideTheDstDifferenceFromMidnightToTheCap() {
        // From 00:00 both days are far above 480, so the capped function says 480 on each: the DST
        // difference is only visible in the uncapped one, which is why the two are separate.
        let ny = newYork()
        #expect(ManualEdit.maxMinutes(start: date(ny, 2027, 3, 14), calendar: ny) == 480)
        // Late on the fall-back day the room is real elapsed time: 22:00 has two hours left.
        #expect(ManualEdit.maxMinutes(start: date(ny, 2027, 11, 7, 22), calendar: ny) == 120)
    }

    @Test func theStepperRangeNeverTraps() {
        #expect(ManualEdit.stepperRange(maxMinutes: 0) == 5...5)
        #expect(ManualEdit.stepperRange(maxMinutes: 4) == 5...5)
        #expect(ManualEdit.stepperRange(maxMinutes: 60) == 5...60)
        #expect(ManualEdit.stepperRange(maxMinutes: 480) == 5...480)
    }

    // MARK: Inside the day, crossing by edit

    @Test func twentyThreeHundredForSixtyMinutesIsInsideTheDayAndDoesNotCross() {
        let original = range(9, 10)
        let late = TimeRange(start: at(23), duration: 3600)
        #expect(late.end == fullDay().end)
        #expect(ManualEdit.isInsideDay(late, day: day(), calendar: cal))
        #expect(!ManualEdit.crossesMidnightByEdit(original: original, proposed: late, calendar: cal))
        #expect(ManualEdit.maxMinutes(start: late.start, calendar: cal) == 60)
    }

    @Test func aRangeRunningPastMidnightIsNotInsideAndIsACrossingEdit() {
        let original = range(9, 10)
        let crossing = TimeRange(start: at(23), duration: 5400)
        #expect(!ManualEdit.isInsideDay(crossing, day: day(), calendar: cal))
        #expect(ManualEdit.crossesMidnightByEdit(original: original, proposed: crossing, calendar: cal))
    }

    @Test func aRangeStartingBeforeTheDayIsNotInside() {
        let early = TimeRange(start: at(0).addingTimeInterval(-1800), duration: 3600)
        #expect(!ManualEdit.isInsideDay(early, day: day(), calendar: cal))
    }

    @Test func anUnchangedRangeAlwaysSavesEvenWhenItAlreadyCrosses() {
        let crossing = TimeRange(start: at(22), duration: 4 * 3600)
        #expect(!ManualEdit.crossesMidnightByEdit(original: crossing, proposed: crossing, calendar: cal))
        // The same block with a different range is an edit, and it still crosses.
        let longer = TimeRange(start: at(22), duration: 5 * 3600)
        #expect(ManualEdit.crossesMidnightByEdit(original: crossing, proposed: longer, calendar: cal))
        // An edit that fixes the crossing is allowed.
        let fixed = TimeRange(start: at(22), duration: 3600)
        #expect(!ManualEdit.crossesMidnightByEdit(original: crossing, proposed: fixed, calendar: cal))
    }

    @Test func midnightIsRealElapsedTimeOnTheDstDays() {
        let ny = newYork()
        let original = TimeRange(start: date(ny, 2027, 3, 14, 9), duration: 3600)
        // 23:00 for 60 minutes ends at the next start of day on the 23 hour day: inside.
        let late = TimeRange(start: date(ny, 2027, 3, 14, 23), duration: 3600)
        #expect(ManualEdit.isInsideDay(late, day: date(ny, 2027, 3, 14), calendar: ny))
        #expect(!ManualEdit.crossesMidnightByEdit(original: original, proposed: late, calendar: ny))
        // Fall back: 23:00 for 60 minutes on the 25 hour day is also exactly the end.
        let fall = TimeRange(start: date(ny, 2027, 11, 7, 23), duration: 3600)
        #expect(ManualEdit.isInsideDay(fall, day: date(ny, 2027, 11, 7), calendar: ny))
        // One minute more crosses.
        let over = TimeRange(start: date(ny, 2027, 11, 7, 23), duration: 3660)
        #expect(ManualEdit.crossesMidnightByEdit(original: fall, proposed: over, calendar: ny))
    }

    // MARK: dayBounds

    @Test func dayBoundsIntersectTheDayWithWhatIsVisible() {
        let visible = range(8, 20)
        let bounds = ManualEdit.dayBounds(day: day(), visible: visible, calendar: cal)
        #expect(bounds == visible)
    }

    @Test func dayBoundsStopAtMidnightWhenAnOvernightEventStretchesVisible() {
        // visible starts the evening before: a hard drag up must not reach yesterday.
        let stretched = TimeRange(start: at(22).addingTimeInterval(-86_400), end: at(20))
        let bounds = ManualEdit.dayBounds(day: day(), visible: stretched, calendar: cal)
        #expect(bounds?.start == fullDay().start)
        #expect(bounds?.end == at(20))
    }

    @Test func dayBoundsAreNilWhenTheyDoNotMeet() {
        let yesterday = TimeRange(start: at(8).addingTimeInterval(-86_400), end: at(20).addingTimeInterval(-86_400))
        #expect(ManualEdit.dayBounds(day: day(), visible: yesterday, calendar: cal) == nil)
    }

    // MARK: snappedMove

    @Test(arguments: [5, 10, 15, 30])
    func moveSnapsToTheGrid(snap: Int) {
        let original = range(10, 11)
        let bounds = range(8, 20)
        let moved = ManualEdit.snappedMove(original: original, translation: 37 * 60 + 20,
                                           snapMinutes: snap, bounds: bounds, calendar: cal)
        let minutes = Int(moved.start.timeIntervalSince(cal.startOfDay(for: moved.start)) / 60)
        #expect(minutes % snap == 0)
        #expect(moved.duration == original.duration)
    }

    @Test func moveClampsAtBothEndsAndKeepsDuration() {
        let original = range(10, 11)
        let bounds = range(8, 20)
        let up = ManualEdit.snappedMove(original: original, translation: -10 * 3600, snapMinutes: 15,
                                        bounds: bounds, calendar: cal)
        #expect(up.start == at(8)); #expect(up.duration == 3600)
        let down = ManualEdit.snappedMove(original: original, translation: 10 * 3600, snapMinutes: 15,
                                          bounds: bounds, calendar: cal)
        #expect(down.end == at(20)); #expect(down.duration == 3600)
    }

    @Test func aBlockCannotEnterThePreviousDayEvenWhenVisibleStartsBeforeMidnight() {
        let stretched = TimeRange(start: at(22).addingTimeInterval(-86_400), end: at(20))
        let bounds = ManualEdit.dayBounds(day: day(), visible: stretched, calendar: cal)
        let original = range(1, 2)
        let moved = ManualEdit.snappedMove(original: original, translation: -6 * 3600, snapMinutes: 15,
                                           bounds: bounds ?? stretched, calendar: cal)
        #expect(moved.start == fullDay().start)
    }

    @Test func aBlockLongerThanTheBoundsPinsToTheStartWithoutTrapping() {
        let original = TimeRange(start: at(8), duration: 12 * 3600)
        let moved = ManualEdit.snappedMove(original: original, translation: 3600, snapMinutes: 15,
                                           bounds: range(9, 11), calendar: cal)
        #expect(moved.start == at(9))
    }

    // MARK: snappedResize

    @Test func resizeSnapsTheEnd() {
        let original = range(10, 11)
        let r = ManualEdit.snappedResize(original: original, translation: 22 * 60, snapMinutes: 15,
                                         bounds: range(8, 20), calendar: cal)
        #expect(r.start == original.start)
        #expect(r.end == at(11, 15))
    }

    @Test func resizeFloorIsTheLargerOfSnapAndFifteen() {
        let original = range(10, 11)
        let bounds = range(8, 20)
        let small = ManualEdit.snappedResize(original: original, translation: -3600, snapMinutes: 5,
                                             bounds: bounds, calendar: cal)
        #expect(small.duration == 15 * 60)
        let ten = ManualEdit.snappedResize(original: original, translation: -3600, snapMinutes: 10,
                                           bounds: bounds, calendar: cal)
        #expect(ten.duration == 15 * 60)
        let thirty = ManualEdit.snappedResize(original: original, translation: -3600, snapMinutes: 30,
                                              bounds: bounds, calendar: cal)
        #expect(thirty.duration == 30 * 60)
    }

    @Test func resizeClampsAtTheBoundsEndAndIsNotCappedAt480() {
        let original = range(9, 10)
        let r = ManualEdit.snappedResize(original: original, translation: 30 * 3600, snapMinutes: 15,
                                         bounds: fullDay(), calendar: cal)
        #expect(r.end == fullDay().end)
        // 9:00 to midnight is 15 hours: the 480 minute cap belongs to the sheet, not to a drag.
        #expect(r.duration == 15 * 3600)
    }

    // MARK: canResize

    @Test func canResizeFromThirtyMinutes() {
        #expect(!ManualEdit.canResize(duration: 29 * 60))
        #expect(ManualEdit.canResize(duration: 30 * 60))
        #expect(ManualEdit.canResize(duration: 90 * 60))
    }

    // MARK: conflicts

    private struct Item { let name: String; let span: TimeRange }

    @Test func touchingRangesDoNotOverlap() {
        let meeting = Item(name: "A", span: range(11, 12))
        let before = ManualEdit.conflicts(range(10, 11), with: [meeting], range: \.span)
        let after = ManualEdit.conflicts(range(12, 13), with: [meeting], range: \.span)
        #expect(before.isEmpty); #expect(after.isEmpty)
    }

    @Test func nestedPartialAndSpanningRangesOverlap() {
        let meeting = Item(name: "A", span: range(11, 12))
        #expect(ManualEdit.conflicts(range(11, 30, 11, 45), with: [meeting], range: \.span).count == 1)   // nested
        #expect(ManualEdit.conflicts(range(10, 30, 11, 30), with: [meeting], range: \.span).count == 1)   // partial
        #expect(ManualEdit.conflicts(range(10, 13), with: [meeting], range: \.span).count == 1)           // spanning
    }

    @Test func conflictsComeBackInStartOrder() {
        let later = Item(name: "later", span: range(12, 13))
        let earlier = Item(name: "earlier", span: range(10, 11))
        let found = ManualEdit.conflicts(range(10, 13), with: [later, earlier], range: \.span)
        #expect(found.map(\.name) == ["earlier", "later"])
    }

    @Test func noMeetingsMeansNoConflicts() {
        #expect(ManualEdit.conflicts(range(10, 11), with: [Item](), range: \.span).isEmpty)
    }

    @Test func aZeroLengthProposalConflictsWithNothingEvenInsideAMeeting() {
        let meeting = Item(name: "A", span: range(11, 12))
        let point = TimeRange(start: at(11, 30), duration: 0)
        #expect(ManualEdit.conflicts(point, with: [meeting], range: \.span).isEmpty)
    }

    @Test func aMultiDayMeetingConflictsWithEveryBlockOnTheDay() {
        // Known gap 3 made visible: until A1 lands a multi-day timed event is a blocking fixed event.
        let span = TimeRange(start: at(0).addingTimeInterval(-86_400), end: at(0).addingTimeInterval(2 * 86_400))
        let multiDay = Item(name: "Conference", span: span)
        #expect(ManualEdit.conflicts(range(9, 10), with: [multiDay], range: \.span).count == 1)
    }

    @Test func aBlockStartingTheDayBeforeIsNotInsideAndItsRoomIsMeasuredFromItsOwnDay() {
        let yesterdayLate = TimeRange(start: at(22).addingTimeInterval(-86_400), duration: 3 * 3600)
        #expect(!ManualEdit.isInsideDay(yesterdayLate, day: day(), calendar: cal))
        #expect(ManualEdit.roomToMidnight(start: yesterdayLate.start, calendar: cal) == 120)
        // Unchanged still saves, so it can be renamed.
        #expect(!ManualEdit.crossesMidnightByEdit(original: yesterdayLate, proposed: yesterdayLate, calendar: cal))
    }

    // MARK: The A1 seam

    @Test func blockingFixedIsTheDrawnFixedListUntilA1AndBusyIsBuiltFromIt() {
        let meeting = Block(title: "Review", range: range(11, 12), kind: .fixed)
        let own = Block(title: "Write", range: range(9, 10), kind: .block(nil))
        var contents = DayContents()
        contents.fixed = [meeting]
        contents.blocks = [own]
        #expect(contents.blockingFixed == contents.fixed)
        #expect(contents.busy == [range(9, 10), range(11, 12)])
    }

    @Test func strayCalendarSecondsStillCountAsUnchanged() {
        let cal = Calendar.current
        let day = cal.startOfDay(for: TestDates.ordinaryDay())
        let start = cal.date(byAdding: .hour, value: 22, to: day) ?? day
        let original = TimeRange(start: start, end: start.addingTimeInterval(150 * 60 + 30))
        let held = TimeRange(start: start, duration: 150 * 60)
        #expect(ManualEdit.isUnchanged(original: original, proposed: held))
        #expect(!ManualEdit.crossesMidnightByEdit(original: original, proposed: held, calendar: cal))
        #expect(ManualEdit.rangeToSave(original: original, proposed: held) == original)
        let longer = TimeRange(start: start, duration: 155 * 60)
        #expect(!ManualEdit.isUnchanged(original: original, proposed: longer))
        #expect(ManualEdit.rangeToSave(original: original, proposed: longer) == longer)
    }

    // MARK: issue #31, findings 3, 4, 5 and 7

    @Test func aZeroDurationMeetingNeverConflictsWithAProposal() {
        let point = Item(name: "Reminder", span: TimeRange(start: at(10, 15), duration: 0))
        // Inside, and exactly on an edge: neither is time taken.
        #expect(ManualEdit.conflicts(range(10, 11), with: [point], range: \.span).isEmpty)
        let onStart = Item(name: "Edge", span: TimeRange(start: at(10), duration: 0))
        #expect(ManualEdit.conflicts(range(10, 11), with: [onStart], range: \.span).isEmpty)
        // A real meeting beside it is still found.
        let real = Item(name: "Real", span: range(10, 30, 11, 0))
        #expect(ManualEdit.conflicts(range(10, 11), with: [point, real], range: \.span).map(\.name) == ["Real"])
    }

    @Test func effectiveRangeKeepsTheExactDurationUntilTheLengthChanges() {
        let original = TimeRange(start: at(10), end: at(10, 30).addingTimeInterval(30))   // 10:00 to 10:30:30
        // Untouched length: 30 minutes shown, 30 minutes 30 seconds kept.
        let same = ManualEdit.effectiveRange(original: original, start: original.start, minutes: 30)
        #expect(same == original)
        // A start-only edit keeps the seconds.
        let moved = ManualEdit.effectiveRange(original: original, start: at(11), minutes: 30)
        #expect(moved.start == at(11))
        #expect(moved.duration == 30 * 60 + 30)
        // A length change is whole minutes.
        let longer = ManualEdit.effectiveRange(original: original, start: original.start, minutes: 45)
        #expect(longer.duration == 45 * 60)
    }

    @Test func theSheetSeesTheOverlapThatTheSecondsCreate() {
        let original = TimeRange(start: at(10), end: at(10, 30).addingTimeInterval(30))
        let meeting = Item(name: "10:30", span: range(10, 30, 11, 0))
        let effective = ManualEdit.effectiveRange(original: original, start: original.start, minutes: 30)
        #expect(ManualEdit.conflicts(effective, with: [meeting], range: \.span).count == 1)
        // The truncated range the sheet used to build would have missed it.
        let truncated = TimeRange(start: original.start, duration: 30 * 60)
        #expect(ManualEdit.conflicts(truncated, with: [meeting], range: \.span).isEmpty)
    }

    @Test func aThirtySecondBlockIsNeverTurnedIntoAZeroDurationProposal() {
        let tiny = TimeRange(start: at(10), duration: 30)
        let kept = ManualEdit.effectiveRange(original: tiny, start: tiny.start, minutes: 0)
        #expect(kept.duration == 30)
        #expect(ManualEdit.isUnchanged(original: tiny, proposed: kept))
        #expect(ManualEdit.rangeToSave(original: tiny, proposed: kept) == tiny)
        // A start-only edit keeps the 30 seconds and never saves an empty range.
        let moved = ManualEdit.effectiveRange(original: tiny, start: at(11), minutes: 0)
        #expect(moved.duration == 30)
        #expect(!moved.isEmpty)
        #expect(!ManualEdit.isUnchanged(original: tiny, proposed: moved))
    }

    @Test func daysCoveredListsEveryDayARangeTouches() {
        let overnight = TimeRange(start: at(22), end: at(1, on: cal.date(byAdding: .day, value: 1, to: day())))
        let days = ManualEdit.daysCovered(by: overnight, calendar: cal)
        #expect(days == [cal.startOfDay(for: day()),
                         cal.startOfDay(for: cal.date(byAdding: .day, value: 1, to: day()) ?? day())])
        // One day, including a range that ends exactly at the next midnight (half-open).
        let toMidnight = TimeRange(start: at(23), duration: 3600)
        #expect(ManualEdit.daysCovered(by: toMidnight, calendar: cal) == [cal.startOfDay(for: day())])
        // An empty range still belongs to its own day.
        let point = TimeRange(start: at(9), duration: 0)
        #expect(ManualEdit.daysCovered(by: point, calendar: cal) == [cal.startOfDay(for: day())])
    }

    @Test func aRangeThatSpansThreeDaysListsThreeDaysAcrossTheDstChange() {
        let ny = newYork()
        let range = TimeRange(start: date(ny, 2027, 3, 13, 22), end: date(ny, 2027, 3, 15, 1))
        let days = ManualEdit.daysCovered(by: range, calendar: ny)
        #expect(days == [date(ny, 2027, 3, 13), date(ny, 2027, 3, 14), date(ny, 2027, 3, 15)])
    }

    @Test func daysCoveredKeepsTheDayWhoseMidnightDoesNotExist() {
        // Sao Paulo skipped 2018-11-04 00:00 (clocks went 00:00 to 01:00), so that day starts at 01:00.
        var sp = Calendar(identifier: .gregorian)
        sp.timeZone = TimeZone(identifier: "America/Sao_Paulo") ?? .gmt
        let start = sp.date(from: DateComponents(year: 2018, month: 11, day: 3, hour: 22)) ?? .distantPast
        let end = sp.date(from: DateComponents(year: 2018, month: 11, day: 5, hour: 1)) ?? .distantPast
        let days = ManualEdit.daysCovered(by: TimeRange(start: start, end: end), calendar: sp)
        let nov3 = sp.startOfDay(for: start)
        let nov4 = sp.date(from: DateComponents(year: 2018, month: 11, day: 4, hour: 1)) ?? .distantPast
        let nov5 = sp.startOfDay(for: end)
        #expect(sp.startOfDay(for: nov4) == nov4)   // the premise: that day really starts at 01:00
        #expect(days == [nov3, nov4, nov5])
        // A range that starts on the odd day itself still lists it once, then the next.
        let fromOdd = ManualEdit.daysCovered(by: TimeRange(start: nov4.addingTimeInterval(3600), end: end), calendar: sp)
        #expect(fromOdd == [nov4, nov5])
    }

    @Test func daysCoveredIsNotCappedAtAMonth() {
        let range = TimeRange(start: at(9), end: cal.date(byAdding: .day, value: 40, to: at(10)) ?? at(10))
        #expect(ManualEdit.daysCovered(by: range, calendar: cal).count == 41)
    }

    // MARK: Post-save overlap uses the sheet's event set

    private struct Meeting: Equatable { let id: String; let range: TimeRange }

    @Test func blockingEventsReadsEveryCoveredDayOnceAndKeepsTheViewedDaysOwn() {
        let d1 = cal.startOfDay(for: day())
        let d2 = cal.date(byAdding: .day, value: 1, to: d1) ?? d1
        let evening = Meeting(id: "a", range: TimeRange(start: at(22, on: d1), duration: 1800))
        let spanning = Meeting(id: "b", range: TimeRange(start: at(23, on: d1), end: at(1, on: d2)))
        var asked: [Date] = []
        let found = ManualEdit.blockingEvents(
            covering: TimeRange(start: at(22, on: d1), end: at(2, on: d2)), viewedDay: d2,
            viewedEvents: [spanning], calendar: cal,
            eventsOn: { asked.append($0); return [evening, spanning] },
            range: \.range, sameEvent: { $0.id == $1.id && $0.range == $1.range })
        #expect(asked == [d1])                       // the viewed day is not fetched again
        #expect(found == [spanning, evening])        // viewed first, no duplicate of the spanning event
    }

    @Test func savingAnOvernightRepairWarnsForAMeetingOnlyTheFirstDayHolds() {
        let d1 = cal.startOfDay(for: day())
        let d2 = cal.date(byAdding: .day, value: 1, to: d1) ?? d1
        let original = TimeRange(start: at(22, on: d1), end: at(1, on: d2))
        let repaired = TimeRange(start: at(21, on: d1), duration: 3600)          // inside day one
        let meeting = Meeting(id: "m", range: TimeRange(start: at(21, 30, on: d1), duration: 1800))
        // Viewed day is day two, whose own contents are empty; day one holds the meeting.
        let warns = ManualEdit.savedOverlapWarning(
            original: original, proposed: repaired, viewedDay: d2, viewedEvents: [], calendar: cal,
            eventsOn: { $0 == d1 ? [meeting] : [] },
            range: \.range, sameEvent: { $0.id == $1.id && $0.range == $1.range })
        #expect(warns)
        // No warning when nothing changed, or when nothing overlaps.
        let unchanged = ManualEdit.savedOverlapWarning(
            original: repaired, proposed: repaired, viewedDay: d1, viewedEvents: [meeting], calendar: cal,
            eventsOn: { _ in [meeting] }, range: \.range, sameEvent: { $0.id == $1.id })
        let clear = ManualEdit.savedOverlapWarning(
            original: original, proposed: TimeRange(start: at(18, on: d1), duration: 3600),
            viewedDay: d2, viewedEvents: [], calendar: cal,
            eventsOn: { $0 == d1 ? [meeting] : [] }, range: \.range, sameEvent: { $0.id == $1.id })
        #expect(!unchanged)
        #expect(!clear)
    }

    @Test func resizeNeedsVerticalIntent() {
        #expect(!ManualEdit.hasVerticalIntent(dx: 12, dy: 0))      // a sideways swipe
        #expect(!ManualEdit.hasVerticalIntent(dx: 10, dy: 3))      // mostly sideways
        #expect(ManualEdit.hasVerticalIntent(dx: 0, dy: 9))        // straight down
        #expect(ManualEdit.hasVerticalIntent(dx: 4, dy: -9))       // up, a little diagonal
        #expect(ManualEdit.hasVerticalIntent(dx: 8, dy: 8))        // exactly diagonal counts: not harder
        #expect(!ManualEdit.hasVerticalIntent(dx: 0, dy: 0))
    }
}
