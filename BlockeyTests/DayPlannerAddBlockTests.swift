import Testing
import Foundation
import SwiftData
@testable import Blockey

/// `DayPlanner.addBlockIfFree`: the re-check before the New block sheet writes
/// (docs/ui-spec-today-first.md, 1.4 and 10). Fixed events always win, even when the tap that
/// chose the time was valid a minute ago.
@Suite("Adding a block re-checks the day")
@MainActor
struct DayPlannerAddBlockTests {

    private let calendar = Calendar.current
    private let monday = TestDates.ordinaryDay(weekday: 2)

    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: monday) ?? monday
    }

    private func range(_ h1: Int, _ m1: Int, _ h2: Int, _ m2: Int) -> TimeRange {
        TimeRange(start: at(h1, m1), end: at(h2, m2))
    }

    private struct Rig {
        let writer: FakeBlockWriter
        let context: ModelContext
        let planner: DayPlanner
    }

    private func makeRig() throws -> Rig {
        let container = try ModelContainer(
            for: TaskItem.self, DayTemplate.self, TemplateRow.self, TemplateAssignment.self, ActivityDay.self, CategoryDefinition.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        let writer = FakeBlockWriter()
        return Rig(writer: writer, context: context,
                   planner: DayPlanner(writer: writer, context: context, clock: { [now = at(10)] in now }))
    }

    private func inputs(now: Date? = nil) -> DayPlanInputs {
        let window = TimeRange(start: at(7), end: at(22))
        let n = now ?? at(10)
        return DayPlanInputs(date: monday, now: n, isToday: true, window: window,
                             plannableWindow: TimeRange(start: Swift.max(window.start, n), end: window.end),
                             alarmMinutesBefore: nil, calendar: calendar, hiddenCalendarIDs: [])
    }

    private func streakRows(_ context: ModelContext) throws -> Int {
        try context.fetch(FetchDescriptor<ActivityDay>()).count
    }

    @Test("A free range is written, counted for the streak, and returned")
    func writesWhenFree() throws {
        let rig = try makeRig()
        rig.writer.addFixed("Standup", range(9, 0, 9, 30))
        let outcome = try rig.planner.addBlockIfFree(title: "Gym", range: range(14, 30, 15, 0),
                                                     categorySlug: "move", inputs: inputs())
        guard case .written(let block) = outcome else {
            Issue.record("expected .written, got \(outcome)")
            return
        }
        #expect(block.title == "Gym")
        #expect(rig.writer.created.count == 1)
        #expect(rig.writer.created.first?.slug == "move")
        #expect(rig.writer.created.first?.source == nil)
        #expect(try streakRows(rig.context) == 1)
    }

    @Test("A meeting that arrived meanwhile: nothing written, no streak day, next fit offered")
    func conflictWritesNothing() throws {
        let rig = try makeRig()
        rig.writer.addFixed("New meeting", range(14, 0, 15, 0))
        let outcome = try rig.planner.addBlockIfFree(title: "Gym", range: range(14, 30, 15, 0),
                                                     categorySlug: "move", inputs: inputs())
        #expect(outcome == .conflict(nextFit: range(15, 0, 15, 30)))
        #expect(rig.writer.createCalls == 0)
        #expect(rig.writer.blocks.isEmpty)
        #expect(try streakRows(rig.context) == 0)
    }

    @Test("Partial overlap counts: a block starting free but running into a meeting is refused")
    func partialOverlap() throws {
        let rig = try makeRig()
        rig.writer.addFixed("Call", range(14, 15, 14, 45))
        let outcome = try rig.planner.addBlockIfFree(title: "Gym", range: range(14, 0, 14, 30),
                                                     categorySlug: nil, inputs: inputs())
        // Same length (30m), from the chosen start on: the first 30m gap after the call.
        #expect(outcome == .conflict(nextFit: range(14, 45, 15, 15)))
        #expect(rig.writer.createCalls == 0)
    }

    @Test("Touching a meeting is not an overlap")
    func touchingIsFine() throws {
        let rig = try makeRig()
        rig.writer.addFixed("Call", range(14, 0, 14, 30))
        let outcome = try rig.planner.addBlockIfFree(title: "Gym", range: range(14, 30, 15, 0),
                                                     categorySlug: nil, inputs: inputs())
        guard case .written = outcome else { Issue.record("expected .written, got \(outcome)"); return }
    }

    @Test("Overlapping one of your own blocks is also refused")
    func ownBlockCounts() throws {
        let rig = try makeRig()
        rig.writer.seedBlock("Mine", range(14, 0, 15, 0))
        let outcome = try rig.planner.addBlockIfFree(title: "Gym", range: range(14, 30, 15, 0),
                                                     categorySlug: nil, inputs: inputs())
        #expect(outcome == .conflict(nextFit: range(15, 0, 15, 30)))
        #expect(rig.writer.createCalls == 0)
    }

    @Test("Nothing else fits: the conflict has no next fit, still nothing written")
    func noLaterFit() throws {
        let rig = try makeRig()
        rig.writer.addFixed("All afternoon", range(14, 0, 22, 0))
        let outcome = try rig.planner.addBlockIfFree(title: "Gym", range: range(14, 30, 15, 0),
                                                     categorySlug: nil, inputs: inputs(now: at(14, 40)))
        #expect(outcome == .conflict(nextFit: nil))
        #expect(rig.writer.createCalls == 0)
    }

    @Test("The offered fit is later than the chosen start, never an earlier gap")
    func fitIsLater() throws {
        let rig = try makeRig()
        rig.writer.addFixed("Lost it", range(14, 0, 15, 0))
        // 10:00 to 14:00 is free and long enough, but the user chose 14:30.
        let outcome = try rig.planner.addBlockIfFree(title: "Gym", range: range(14, 30, 15, 0),
                                                     categorySlug: nil, inputs: inputs())
        guard case .conflict(let next?) = outcome else { Issue.record("expected a conflict with a fit"); return }
        #expect(next.start >= at(14, 30))
        #expect(!next.overlaps(range(14, 0, 15, 0)))
    }

    @Test("The offered fit stays inside the plannable window and clear of busy time")
    func fitRespectsWindowAndBusy() throws {
        let rig = try makeRig()
        rig.writer.addFixed("A", range(21, 0, 21, 45))
        rig.writer.addFixed("B", range(21, 45, 22, 0))
        // 21:15 conflicts with A; the window closes at 22:00 and B fills the end of it.
        let outcome = try rig.planner.addBlockIfFree(title: "Late", range: range(21, 15, 21, 45),
                                                     categorySlug: nil, inputs: inputs(now: at(21, 10)))
        #expect(outcome == .conflict(nextFit: nil))
    }

    @Test("A calendar refusal still throws, records no streak day, and writes nothing")
    func refusalThrows() throws {
        let rig = try makeRig()
        rig.writer.failCreateAtCalls = [0]
        #expect(throws: (any Error).self) {
            try rig.planner.addBlockIfFree(title: "Gym", range: range(14, 30, 15, 0), categorySlug: nil, inputs: inputs())
        }
        #expect(rig.writer.blocks.isEmpty)
        #expect(try streakRows(rig.context) == 0)
    }

    @Test("Hidden calendars are ignored in the re-check, as they are everywhere else")
    func hiddenCalendarIgnored() throws {
        let rig = try makeRig()
        rig.writer.addFixed("Subscribed", range(14, 0, 15, 0), calendarID: "holidays")
        let hidden = DayPlanInputs(date: monday, now: at(10), isToday: true,
                                   window: range(7, 0, 22, 0), plannableWindow: range(10, 0, 22, 0),
                                   alarmMinutesBefore: nil, calendar: calendar, hiddenCalendarIDs: ["holidays"])
        let outcome = try rig.planner.addBlockIfFree(title: "Gym", range: range(14, 30, 15, 0),
                                                     categorySlug: nil, inputs: hidden)
        guard case .written = outcome else { Issue.record("expected .written, got \(outcome)"); return }
    }

    @Test("The throwing addBlock refuses a conflict with a safe message instead of overlapping")
    func legacyAddBlockRefuses() throws {
        let rig = try makeRig()
        rig.writer.addFixed("Meeting", range(14, 0, 15, 0))
        #expect(throws: AddBlockError.self) {
            try rig.planner.addBlock(title: "New block", range: range(14, 0, 14, 30),
                                     categorySlug: nil, inputs: inputs())
        }
        #expect(AddBlockError.noLongerFree.errorDescription == "That time is no longer free.")
        #expect(rig.writer.createCalls == 0)
    }
}
