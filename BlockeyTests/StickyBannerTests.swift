import Testing
import Foundation
import SwiftData
@testable import Blockey

/// ADR 009 decision 3: a warning that reports failed or lost work stays until dismissed; a
/// warning that reports no loss keeps its timer. Success timers are unchanged.
@Suite("Sticky banners")
@MainActor
struct StickyBannerTests {

    private let calendar = Calendar.current
    private let monday = TestDates.ordinaryDay(weekday: 2)

    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: monday) ?? monday
    }

    private struct Rig {
        let writer: FakeBlockWriter
        let context: ModelContext
        let planner: DayPlanner
    }

    private func makeRig(clock: Date? = nil) throws -> Rig {
        let container = try ModelContainer(
            for: TaskItem.self, DayTemplate.self, TemplateRow.self, TemplateAssignment.self,
            ActivityDay.self, CategoryDefinition.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        let writer = FakeBlockWriter()
        let planner = clock.map { c in DayPlanner(writer: writer, context: context, clock: { c }) }
            ?? DayPlanner(writer: writer, context: context)
        return Rig(writer: writer, context: context, planner: planner)
    }

    private func inputs(date: Date? = nil, now: Date? = nil) -> DayPlanInputs {
        let day = date ?? monday
        let window = DaySchedule.window(for: day, startMinute: 7 * 60, endMinute: 22 * 60, calendar: calendar)
        let n = now ?? at(6)
        return DayPlanInputs(date: day, now: n, isToday: calendar.isDate(day, inSameDayAs: n),
                             window: window,
                             plannableWindow: DaySchedule.plannableWindow(window: window, selectedDate: day,
                                                                          now: n, calendar: calendar),
                             alarmMinutesBefore: nil, calendar: calendar, hiddenCalendarIDs: [])
    }

    private func template(_ rows: [(String, Int)]) -> StampTemplate {
        let items = rows.map { TemplateStamper.Item(title: $0.0, startMinuteOfDay: $0.1, durationMinutes: 30) }
        return StampTemplate(items: items, slugs: Dictionary(uniqueKeysWithValues: items.map { ($0.id, "deep") }))
    }

    // MARK: The rule

    @Test("Sticky means a warning that is not advisory")
    func stickyRule() {
        #expect(PlanBanner(text: "x", isWarning: true).isSticky)
        #expect(!PlanBanner(text: "x", isWarning: true, isAdvisory: true).isSticky)
        #expect(!PlanBanner(text: "x").isSticky)
        // Advisory without a warning is just a success line.
        #expect(!PlanBanner(text: "x", isAdvisory: true).isSticky)
    }

    @Test("Sticky banners have no lifetime; every other lifetime is unchanged")
    func lifetimes() {
        #expect(PlanBanner(text: "x", isWarning: true).lifetime == nil)
        // A sticky warning stays sticky even when it carries Undo (the failed-Undo retry banner).
        #expect(PlanBanner(text: "x", isWarning: true, isAdvisory: true).lifetime == 7)
        #expect(PlanBanner(text: "x").lifetime == 2.6)
        #expect(PlanBanner(text: "x", afterUndo: true).lifetime == 4)
        #expect(PlanBanner.tapHint("x").lifetime == 7)
        #expect(PlanBanner.added(title: "A", start: at(9), dayPhrase: "today").lifetime == 2.6)
    }

    @Test("A banner with Undo keeps its 6 second timer")
    func undoLifetime() throws {
        let rig = try makeRig()
        let result = rig.planner.stamp(template([("A", 9 * 60)]), inputs: inputs(), openTasks: [])
        let banner = PlanBanner(result.message(day: "today"), undo: result.undo)
        #expect(!banner.isSticky)
        #expect(banner.lifetime == 6)
    }

    @Test("The failed-Undo retry banner is sticky even though it carries Undo")
    func failedUndoRetryIsSticky() throws {
        let rig = try makeRig()
        let result = rig.planner.stamp(template([("A", 9 * 60)]), inputs: inputs(), openTasks: [])
        let retry = PlanBanner(text: "Couldn\u{2019}t undo. Nothing was changed. Try again.",
                               isWarning: true, undo: result.undo)
        #expect(retry.isSticky)
        #expect(retry.lifetime == nil)
        // And an advisory hint yields to it, through the Undo rule as well as the sticky one.
        #expect(PlanBanner.keepingUndo(.tapHint("x"), over: retry).id == retry.id)
    }

    // MARK: Each source, through the one conversion TodayView uses

    @Test("Stamp results that lost or failed rows are sticky")
    func stampFailureIsSticky() throws {
        let rig = try makeRig()
        rig.writer.failCreateAtCalls = [0]
        let result = rig.planner.stamp(template([("A", 9 * 60), ("B", 11 * 60)]), inputs: inputs(), openTasks: [])
        let banner = PlanBanner(result.message(day: "today"), undo: result.undo)
        #expect(banner.isWarning)
        #expect(banner.isSticky)
        #expect(banner.lifetime == nil)
    }

    @Test("A clean stamp is not a warning and keeps a timer")
    func cleanStampIsTimed() throws {
        let rig = try makeRig()
        let result = rig.planner.stamp(template([("A", 9 * 60)]), inputs: inputs(), openTasks: [])
        let banner = PlanBanner(result.message(day: "today"))
        #expect(!banner.isSticky)
        #expect(banner.lifetime == 2.6)
    }

    @Test("Stamping a day that has passed is advisory, so it keeps a timer")
    func dayHasPassedIsAdvisory() throws {
        let nextWeek = calendar.date(byAdding: .day, value: 7, to: monday) ?? monday
        let rig = try makeRig(clock: at(10))
        // Planning last week's Monday, as seen from the Monday a week later.
        let result = rig.planner.stamp(template([("A", 9 * 60)]),
                                       inputs: inputs(date: monday, now: calendar.date(bySettingHour: 10, minute: 0, second: 0, of: nextWeek) ?? nextWeek),
                                       openTasks: [])
        #expect(result.dayHasPassed)
        let message = result.message(day: "Monday")
        #expect(message.isWarning && message.isAdvisory)
        let banner = PlanBanner(message, undo: result.undo)
        #expect(!banner.isSticky)
        #expect(banner.lifetime == 7)
    }

    @Test("Fill day: a failed write is sticky, nothing fitting is advisory, a clean fill is timed")
    func fillDayBanners() throws {
        let rig = try makeRig()
        rig.writer.failCreateAtCalls = [0]
        let a = TaskItem(title: "A", estimatedMinutes: 30, sortIndex: 0)
        let b = TaskItem(title: "B", estimatedMinutes: 30, sortIndex: 1)
        [a, b].forEach(rig.context.insert)
        let failed = rig.planner.fillDay(inputs: inputs(), openTasks: [a, b])
        #expect(PlanBanner(failed.message, undo: failed.undo).isSticky)

        let busy = try makeRig()
        let big = TaskItem(title: "Big", estimatedMinutes: 60, sortIndex: 0)
        busy.context.insert(big)
        busy.writer.addFixed("All day busy", TimeRange(start: at(7), end: at(22)))
        let none = busy.planner.fillDay(inputs: inputs(), openTasks: [big])
        let hint = PlanBanner(none.message, undo: none.undo)
        #expect(none.message.isWarning && none.message.isAdvisory)
        #expect(!hint.isSticky)
        #expect(hint.lifetime == 7)

        let clean = try makeRig()
        let one = TaskItem(title: "One", estimatedMinutes: 30, sortIndex: 0)
        clean.context.insert(one)
        let ok = clean.planner.fillDay(inputs: inputs(), openTasks: [one])
        #expect(!PlanBanner(ok.message, undo: ok.undo).isSticky)
    }

    @Test("Clear day: lost or unreturned blocks are sticky, a clean clear is not")
    func clearDayBanners() throws {
        let rig = try makeRig()
        rig.writer.seedBlock("Untagged", TimeRange(start: at(9), end: at(10)), tokenless: true)
        let lost = try rig.planner.clear(inputs: inputs(), openTasks: [])
        #expect(lost.message.isWarning)
        #expect(PlanBanner(lost.message).isSticky)

        let clean = try makeRig()
        let none = try clean.planner.clear(inputs: inputs(), openTasks: [])
        #expect(!PlanBanner(none.message).isSticky)
    }

    @Test("Undo outcomes that are warnings are sticky")
    func undoOutcomeIsSticky() throws {
        let rig = try makeRig()
        let result = rig.planner.stamp(template([("A", 9 * 60), ("B", 11 * 60)]), inputs: inputs(), openTasks: [])
        rig.writer.stripToken(of: result.created[0])
        let outcome = try rig.planner.undo(result.undo)
        #expect(outcome.message.isWarning)
        let banner = PlanBanner(outcome.message, afterUndo: true)
        #expect(banner.isSticky)
        #expect(banner.lifetime == nil)
    }

    @Test("PlanBanner(message) carries isAdvisory through, so the flag cannot be dropped")
    func conversionKeepsAdvisory() {
        let advisory = PlanMessage(text: "x", isWarning: true, isAdvisory: true)
        #expect(PlanBanner(advisory).isAdvisory)
        #expect(!PlanBanner(PlanMessage(text: "x", isWarning: true)).isAdvisory)
    }
}
