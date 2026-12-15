import Testing
import Foundation
import SwiftData
@testable import Blockey

/// Stamping, and Start over, on a day that has already ended must write nothing.
///
/// The only guard used to be hiding the button in `TodayView`. A Plan sheet opened at 23:58 and
/// confirmed after midnight reached `stamp` with yesterday's date and wrote into it. The rule
/// now lives in the planner, built on `DaySchedule.isPastDay`, the same test `plannableWindow`
/// uses.
@Suite("Stamping refuses a day that has passed")
@MainActor
struct StampRefusesPastDayTests {

    private let calendar = Calendar.current
    /// A future day, so the real clock never decides these tests. Everything is built from it.
    private let anchor = TestDates.ordinaryDay(weekday: 2)

    private func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: anchor) ?? anchor
    }

    private func at(_ offset: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day(offset)) ?? day(offset)
    }

    private struct Rig {
        let writer: FakeBlockWriter
        let context: ModelContext
        let planner: DayPlanner
    }

    /// `clock` is the real moment, as the planner reads it.
    private func makeRig(clock: Date) throws -> Rig {
        let container = try ModelContainer(
            for: TaskItem.self, DayTemplate.self, TemplateRow.self, TemplateAssignment.self,
            ActivityDay.self, CategoryDefinition.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        let writer = FakeBlockWriter()
        return Rig(writer: writer, context: context,
                   planner: DayPlanner(writer: writer, context: context, clock: { clock }))
    }

    /// Inputs for planning `date`, with the view's `now`. `isToday` follows `now`'s day, as the
    /// view's does outside the demo.
    private func inputs(date: Date, now: Date) -> DayPlanInputs {
        let window = DaySchedule.window(for: date, startMinute: 7 * 60, endMinute: 22 * 60, calendar: calendar)
        return DayPlanInputs(date: date, now: now,
                             isToday: calendar.isDate(date, inSameDayAs: now),
                             window: window,
                             plannableWindow: DaySchedule.plannableWindow(window: window, selectedDate: date,
                                                                          now: now, calendar: calendar),
                             alarmMinutesBefore: nil, calendar: calendar, hiddenCalendarIDs: [])
    }

    private func template(_ rows: [(String, Int)] = [("Deep work", 9 * 60), ("Reading", 20 * 60)]) -> StampTemplate {
        let items = rows.map { TemplateStamper.Item(title: $0.0, startMinuteOfDay: $0.1, durationMinutes: 60) }
        return StampTemplate(items: items, slugs: Dictionary(uniqueKeysWithValues: items.map { ($0.id, "deep") }))
    }

    private func streakDays(_ rig: Rig) throws -> Int {
        try rig.context.fetch(FetchDescriptor<ActivityDay>()).count
    }

    private func inboxCount(_ rig: Rig) throws -> Int {
        try rig.context.fetch(FetchDescriptor<TaskItem>()).count
    }

    // MARK: The rule itself

    @Test("isPastDay is a calendar-day comparison, not an hours one")
    func isPastDayRule() {
        #expect(DaySchedule.isPastDay(day(-1), now: at(0, 0, 1), calendar: calendar))
        #expect(!DaySchedule.isPastDay(day(0), now: at(0, 23, 59), calendar: calendar))
        #expect(!DaySchedule.isPastDay(day(1), now: at(0, 12), calendar: calendar))
        // A day with its window over is still today, and still open for stamping (to the inbox).
        #expect(!DaySchedule.isPastDay(day(0), now: at(0, 23), calendar: calendar))
    }

    @Test("plannableWindow is empty exactly where isPastDay is true")
    func plannableWindowAgrees() {
        let now = at(0, 10)
        for offset in [-3, -1, 0, 1, 5] {
            let date = day(offset)
            let window = DaySchedule.window(for: date, startMinute: 7 * 60, endMinute: 22 * 60, calendar: calendar)
            let plannable = DaySchedule.plannableWindow(window: window, selectedDate: date, now: now, calendar: calendar)
            #expect(plannable.isEmpty == DaySchedule.isPastDay(date, now: now, calendar: calendar),
                    "offset \(offset)")
        }
    }

    // MARK: A past day writes nothing

    @Test("stamp on a past day writes no blocks, no inbox tasks and no streak day")
    func plainStampOnPastDay() throws {
        let rig = try makeRig(clock: at(0, 10))
        let result = rig.planner.stamp(template(), inputs: inputs(date: day(-1), now: at(0, 10)), openTasks: [])

        #expect(result.dayHasPassed)
        #expect(result.created.isEmpty)
        #expect(result.unplaced.isEmpty && result.failures.isEmpty && result.insertedTaskIDs.isEmpty)
        #expect(!result.undo.hasEffect)
        #expect(result.message(day: "yesterday") == PlanMessage(text: PlanCopy.planDayHasPassed, isWarning: true,
                                                                  isAdvisory: true))
        #expect(rig.writer.createCalls == 0)
        #expect(try inboxCount(rig) == 0)
        #expect(try streakDays(rig) == 0)
    }

    @Test("Confirming a Keep plan for a past day throws and writes nothing")
    func confirmKeepOnPastDay() throws {
        let rig = try makeRig(clock: at(0, 10))
        let stamp = template()
        let input = inputs(date: day(-1), now: at(0, 10))
        let shown = rig.planner.preview(stamp, inputs: input, mode: .keep)

        #expect(throws: StampRefusal.dayHasPassed) {
            try rig.planner.stamp(stamp, expecting: shown, mode: .keep, inputs: input, openTasks: [])
        }
        #expect(rig.writer.createCalls == 0)
        #expect(try inboxCount(rig) == 0)
        #expect(try streakDays(rig) == 0)
    }

    @Test("Start over on a past day throws before deleting anything")
    func startOverOnPastDayKeepsTheDay() throws {
        let rig = try makeRig(clock: at(0, 10))
        let yesterday = day(-1)
        rig.writer.seedBlock("Yesterday's focus", TimeRange(start: at(-1, 13), end: at(-1, 14)))
        let stamp = template()
        let input = inputs(date: yesterday, now: at(0, 10))
        let shown = rig.planner.preview(stamp, inputs: input, mode: .startOver)

        #expect(throws: StampRefusal.dayHasPassed) {
            try rig.planner.stamp(stamp, expecting: shown, mode: .startOver, inputs: input, openTasks: [])
        }
        #expect(throws: StampRefusal.dayHasPassed) {
            try rig.planner.replace(with: stamp, inputs: input, openTasks: [])
        }
        #expect(rig.writer.blocks.map(\.title) == ["Yesterday's focus"])
        #expect(rig.writer.createCalls == 0)
        #expect(try inboxCount(rig) == 0)
        #expect(try streakDays(rig) == 0)
    }

    // MARK: Today and the future are unchanged

    @Test("stamp today still writes the rows still ahead, around a fixed event, and counts the day")
    func todayStillWrites() throws {
        let rig = try makeRig(clock: at(0, 10))
        // A meeting on the 20:00 row: fixed events win, so Reading must move off it.
        rig.writer.addFixed("Board", TimeRange(start: at(0, 20), end: at(0, 21)))
        let result = rig.planner.stamp(template(), inputs: inputs(date: day(0), now: at(0, 10)), openTasks: [])

        #expect(!result.dayHasPassed)
        // 9:00 has gone (it is 10:00), so it moves forward; 20:00 is taken, so it moves too.
        #expect(result.created.count == 2)
        for block in result.created {
            #expect(block.range.start >= at(0, 10), "\(block.title) was placed in the past")
            #expect(!block.range.overlaps(TimeRange(start: at(0, 20), end: at(0, 21))),
                    "\(block.title) overlaps the meeting")
        }
        #expect(try streakDays(rig) == 1)
    }

    @Test("Confirming Keep and Start over today still writes")
    func todayConfirmsStillWrite() throws {
        let rig = try makeRig(clock: at(0, 10))
        let stamp = template()
        let input = inputs(date: day(0), now: at(0, 10))

        let keepShown = rig.planner.preview(stamp, inputs: input, mode: .keep)
        guard case .written(let kept) = try rig.planner.stamp(stamp, expecting: keepShown, mode: .keep,
                                                              inputs: input, openTasks: []) else {
            Issue.record("expected .written for Keep today")
            return
        }
        #expect(kept.created.count == 2)

        let overShown = rig.planner.preview(stamp, inputs: input, mode: .startOver)
        guard case .written(let over) = try rig.planner.stamp(stamp, expecting: overShown, mode: .startOver,
                                                              inputs: input, openTasks: []) else {
            Issue.record("expected .written for Start over today")
            return
        }
        #expect(over.cleared?.removed.count == 2)
        #expect(over.created.count == 2)
    }

    @Test("A future day is stamped in full at the rows' own times")
    func futureDayStillWrites() throws {
        let rig = try makeRig(clock: at(0, 10))
        let result = rig.planner.stamp(template(), inputs: inputs(date: day(2), now: at(0, 10)), openTasks: [])

        #expect(!result.dayHasPassed)
        #expect(result.created.map(\.range.start) == [at(2, 9), at(2, 20)])
        #expect(try streakDays(rig) == 1)
    }

    @Test("A day whose window is over but which is still today is not refused")
    func lateTodayIsNotPast() throws {
        let rig = try makeRig(clock: at(0, 23))
        let result = rig.planner.stamp(template(), inputs: inputs(date: day(0), now: at(0, 23)), openTasks: [])
        #expect(!result.dayHasPassed)
        // Nothing fits after 22:00, so both rows go to the inbox rather than vanish.
        #expect(result.created.isEmpty)
        #expect(result.unplaced.count == 2)
    }

    // MARK: Midnight

    @Test("A plan previewed at 23:58 and confirmed after midnight writes nothing")
    func midnightRollover() throws {
        let stamp = template()
        // The sheet's inputs still say 23:58 on `day(0)`. The real clock is now 00:01 on day(1).
        let sheetInputs = inputs(date: day(0), now: at(0, 23, 58))

        let late = try makeRig(clock: at(1, 0, 1))
        late.writer.seedBlock("Evening", TimeRange(start: at(0, 21), end: at(0, 22)))
        let shown = late.planner.preview(stamp, inputs: sheetInputs, mode: .startOver)
        #expect(throws: StampRefusal.dayHasPassed) {
            try late.planner.stamp(stamp, expecting: shown, mode: .startOver, inputs: sheetInputs, openTasks: [])
        }
        #expect(late.writer.blocks.map(\.title) == ["Evening"], "Start over must not delete after midnight")
        #expect(late.writer.createCalls == 0)
        #expect(try streakDays(late) == 0)

        // Same inputs one minute earlier: still today, so it goes through.
        let early = try makeRig(clock: at(0, 23, 59))
        let earlyShown = early.planner.preview(stamp, inputs: sheetInputs, mode: .keep)
        guard case .written = try early.planner.stamp(stamp, expecting: earlyShown, mode: .keep,
                                                      inputs: sheetInputs, openTasks: []) else {
            Issue.record("expected .written before midnight")
            return
        }
    }

    @Test("The error says what happened in plain words")
    func refusalWording() {
        #expect(StampRefusal.dayHasPassed.localizedDescription == "This day has passed, so nothing was added or changed.")
        #expect(!PlanCopy.planDayHasPassed.contains("\u{2014}"))
    }
}
