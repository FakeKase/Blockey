import Testing
import Foundation
import SwiftData
@testable import Blockey

/// `DayPlanner.addBlock`: what the New block page writes (docs/ui-spec-new-block.md, 4.6).
/// A manual add never looks for busy time. It may overlap a meeting, and says so in its result,
/// so the page can buzz a warning and name the meeting. Automatic placement (stamping, fill-day,
/// templates) still never overlaps a fixed event, and its own tests keep saying so.
@Suite("Adding a block from the New block page")
@MainActor
struct DayPlannerAddBlockTests {

    private let calendar = Calendar.current
    private let monday = TestDates.ordinaryDay(weekday: 2)

    private func at(_ hour: Int, _ minute: Int = 0) -> Date {
        // Minutes from midnight, so 24:00 is the next midnight (`bySettingHour: 24` is not).
        calendar.date(byAdding: .minute, value: hour * 60 + minute, to: calendar.startOfDay(for: monday)) ?? monday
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

    private func inputs(alarm: Int? = nil, hidden: Set<String> = []) -> DayPlanInputs {
        let window = TimeRange(start: at(7), end: at(22))
        let n = at(10)
        return DayPlanInputs(date: monday, now: n, isToday: true, window: window,
                             plannableWindow: TimeRange(start: Swift.max(window.start, n), end: window.end),
                             alarmMinutesBefore: alarm, calendar: calendar, hiddenCalendarIDs: hidden)
    }

    @Test("A free range is written, carries category and alarm, and reports no overlap")
    func writesWhenFree() throws {
        let rig = try makeRig()
        rig.writer.addFixed("Standup", range(9, 0, 9, 30))
        let result = try rig.planner.addBlock(title: "Gym", range: range(14, 30, 15, 0),
                                              categorySlug: "move", inputs: inputs(alarm: 10))
        #expect(result.block.title == "Gym")
        #expect(result.overlapping.isEmpty)
        #expect(!result.overlapsFixed)
        #expect(rig.writer.created.count == 1)
        #expect(rig.writer.created.first?.slug == "move")
        #expect(rig.writer.created.first?.source == nil)
        #expect(rig.writer.created.first?.alarm == 10)
        #expect(rig.writer.created.first?.range == range(14, 30, 15, 0))
    }

    @Test("Over a meeting it still writes, and names the meeting")
    func writesOverMeeting() throws {
        let rig = try makeRig()
        let call = rig.writer.addFixed("Client call", range(14, 0, 15, 0))
        let result = try rig.planner.addBlock(title: "Gym", range: range(14, 30, 15, 0),
                                              categorySlug: nil, inputs: inputs())
        #expect(rig.writer.createCalls == 1)
        #expect(result.overlapping.map(\.id) == [call.id])
        #expect(result.overlapsFixed)
    }

    @Test("Two meetings come back in start order")
    func overlapOrder() throws {
        let rig = try makeRig()
        let late = rig.writer.addFixed("Late", range(14, 30, 15, 0))
        let early = rig.writer.addFixed("Early", range(14, 0, 14, 45))
        let result = try rig.planner.addBlock(title: "Gym", range: range(14, 15, 14, 45),
                                              categorySlug: nil, inputs: inputs())
        #expect(result.overlapping.map(\.id) == [early.id, late.id])
    }

    @Test("Touching a meeting is not an overlap")
    func touchingIsFine() throws {
        let rig = try makeRig()
        rig.writer.addFixed("Call", range(14, 0, 14, 30))
        let result = try rig.planner.addBlock(title: "Gym", range: range(14, 30, 15, 0),
                                              categorySlug: nil, inputs: inputs())
        #expect(result.overlapping.isEmpty)
    }

    @Test("Over only one of your own blocks it writes, and does not warn")
    func ownBlockIsNotAWarning() throws {
        let rig = try makeRig()
        rig.writer.seedBlock("Mine", range(14, 0, 15, 0))
        let result = try rig.planner.addBlock(title: "Gym", range: range(14, 30, 15, 0),
                                              categorySlug: nil, inputs: inputs())
        #expect(rig.writer.createCalls == 1)
        #expect(result.overlapping.isEmpty)
    }

    @Test("A zero length event takes no time, so it is not an overlap")
    func zeroLengthIgnored() throws {
        let rig = try makeRig()
        rig.writer.addFixed("Reminder", range(14, 30, 14, 30))
        let result = try rig.planner.addBlock(title: "Gym", range: range(14, 0, 15, 0),
                                              categorySlug: nil, inputs: inputs())
        #expect(result.overlapping.isEmpty)
    }

    @Test("Hidden calendars are ignored, as they are everywhere else")
    func hiddenCalendarIgnored() throws {
        let rig = try makeRig()
        rig.writer.addFixed("Subscribed", range(14, 0, 15, 0), calendarID: "holidays")
        let result = try rig.planner.addBlock(title: "Gym", range: range(14, 30, 15, 0),
                                              categorySlug: nil, inputs: inputs(hidden: ["holidays"]))
        #expect(result.overlapping.isEmpty)
        #expect(rig.writer.createCalls == 1)
    }

    @Test("Any time of the day is allowed: before now, and outside the planning window")
    func anywhereInTheDay() throws {
        let rig = try makeRig()
        // Now is 10:00 and the window is 07:00 to 22:00.
        _ = try rig.planner.addBlock(title: "Early", range: range(2, 0, 3, 0), categorySlug: nil, inputs: inputs())
        _ = try rig.planner.addBlock(title: "Late", range: range(23, 0, 24, 0), categorySlug: nil, inputs: inputs())
        #expect(rig.writer.createCalls == 2)
    }

    @Test("A range ending exactly at midnight is inside the day")
    func endsAtMidnight() throws {
        let rig = try makeRig()
        let result = try rig.planner.addBlock(title: "Late", range: range(23, 0, 24, 0),
                                              categorySlug: nil, inputs: inputs())
        #expect(result.block.range == range(23, 0, 24, 0))
    }

    @Test("Leaving the day is refused, with nothing written")
    func leavesDay() throws {
        let rig = try makeRig()
        #expect(throws: AddBlockRefusal.leavesDay) {
            try rig.planner.addBlock(title: "Late", range: range(23, 30, 24, 30), categorySlug: nil, inputs: inputs())
        }
        #expect(rig.writer.createCalls == 0)
        #expect(rig.writer.blocks.isEmpty)
    }

    @Test("A block that starts on another day than the one open is refused")
    func wrongDay() throws {
        let rig = try makeRig()
        let nextDay = TimeRange(start: calendar.date(byAdding: .day, value: 1, to: at(9)) ?? at(9), duration: 1800)
        #expect(throws: AddBlockRefusal.leavesDay) {
            try rig.planner.addBlock(title: "Gym", range: nextDay, categorySlug: nil, inputs: inputs())
        }
        #expect(rig.writer.createCalls == 0)
    }

    @Test("The midnight trap: the edit rule calls the same range unchanged, the planner still refuses it")
    func midnightTrap() throws {
        let rig = try makeRig()
        let r = range(23, 30, 24, 30)
        #expect(!ManualEdit.crossesMidnightByEdit(original: r, proposed: r, calendar: calendar))
        #expect(throws: AddBlockRefusal.leavesDay) {
            try rig.planner.addBlock(title: "Late", range: r, categorySlug: nil, inputs: inputs())
        }
        #expect(rig.writer.createCalls == 0)
    }

    @Test("Longer than the ceiling is refused with the ceiling named")
    func tooLong() throws {
        let rig = try makeRig()
        #expect(throws: AddBlockRefusal.lengthOutOfRange(maxMinutes: 480)) {
            try rig.planner.addBlock(title: "Long", range: range(8, 0, 16, 5), categorySlug: nil, inputs: inputs())
        }
        _ = try rig.planner.addBlock(title: "Eight hours", range: range(8, 0, 16, 0), categorySlug: nil, inputs: inputs())
        #expect(rig.writer.createCalls == 1)
    }

    @Test("Zero and sub-minute lengths are refused")
    func tooShort() throws {
        let rig = try makeRig()
        #expect(throws: AddBlockRefusal.self) {
            try rig.planner.addBlock(title: "Zero", range: TimeRange(start: at(9), duration: 0),
                                     categorySlug: nil, inputs: inputs())
        }
        #expect(rig.writer.createCalls == 0)
    }

    @Test("Documented choice: from 23:56 on the ceiling floors to 5 minutes, so a 3 minute block is refused")
    func lateNight() throws {
        let rig = try makeRig()
        #expect(throws: AddBlockRefusal.lengthOutOfRange(maxMinutes: 0)) {
            try rig.planner.addBlock(title: "Tiny", range: TimeRange(start: at(23, 57), duration: 180),
                                     categorySlug: nil, inputs: inputs())
        }
        #expect(rig.writer.createCalls == 0)
    }

    @Test("A calendar refusal throws and writes nothing")
    func refusalThrows() throws {
        let rig = try makeRig()
        rig.writer.failCreateAtCalls = [0]
        #expect(throws: (any Error).self) {
            try rig.planner.addBlock(title: "Gym", range: range(14, 30, 15, 0), categorySlug: nil, inputs: inputs())
        }
        #expect(rig.writer.blocks.isEmpty)
    }

    @Test("Two adds make two blocks, even at the same time")
    func twoAdds() throws {
        let rig = try makeRig()
        _ = try rig.planner.addBlock(title: "A", range: range(14, 0, 14, 30), categorySlug: nil, inputs: inputs())
        _ = try rig.planner.addBlock(title: "B", range: range(14, 0, 14, 30), categorySlug: nil, inputs: inputs())
        #expect(rig.writer.createCalls == 2)
        #expect(rig.writer.blocks.count == 2)
    }

    @Test("A custom length is written as long as it is")
    func customLength() throws {
        let rig = try makeRig()
        let result = try rig.planner.addBlock(title: "Read", range: TimeRange(start: at(11), duration: 190 * 60),
                                              categorySlug: nil, inputs: inputs())
        #expect(result.block.range.duration == 190 * 60)
    }

    @Test("A day that ended while the page was open is refused by the real clock, writing nothing")
    func dayHasPassedAtWrite() throws {
        let rig = try makeRig()
        let planner = DayPlanner(writer: rig.writer, context: rig.context,
                                 clock: { [next = at(24, 1)] in next })
        #expect(throws: AddBlockRefusal.dayHasPassed) {
            try planner.addBlock(title: "Gym", range: range(23, 0, 23, 30), categorySlug: nil, inputs: inputs())
        }
        #expect(rig.writer.createCalls == 0)
        #expect(AddBlockRefusal.dayHasPassed.message == PlanCopy.planDayHasPassed)
    }
}
