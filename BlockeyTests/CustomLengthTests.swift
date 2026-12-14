import Testing
import Foundation
import SwiftData
@testable import Blockey

/// The composer's Custom length chip: the picker's range and grid (`CustomLength`), what the
/// draft carries (`ComposerDraft`), and that a custom length is what gets written.
@Suite("Custom length")
@MainActor
struct CustomLengthTests {

    // MARK: Range and grid

    @Test("With a slot the top is the free time rounded down to 5 minutes")
    func maximumWithSlot() {
        #expect(CustomLength.maximum(availableMinutes: 50) == 50)
        #expect(CustomLength.maximum(availableMinutes: 54) == 50)
        #expect(CustomLength.maximum(availableMinutes: 5) == 5)
        #expect(CustomLength.maximum(availableMinutes: 4) == nil)
        #expect(CustomLength.maximum(availableMinutes: 0) == nil)
        #expect(CustomLength.maximum(availableMinutes: -10) == nil)
    }

    @Test("With no slot the top is 8 hours")
    func maximumWithoutSlot() {
        #expect(CustomLength.maximum(availableMinutes: nil) == 480)
        let all = CustomLength.options(availableMinutes: nil)
        #expect(all.first == 5 && all.last == 480 && all.count == 96)
    }

    @Test("Options step by 5 from 5 and stop at the free time")
    func optionsAreOnTheGrid() {
        #expect(CustomLength.options(availableMinutes: 22) == [5, 10, 15, 20])
        #expect(CustomLength.options(availableMinutes: 3).isEmpty)
    }

    @Test("Snapping rounds to the nearest step and stays inside the range")
    func snapping() {
        #expect(CustomLength.snapped(50, availableMinutes: nil) == 50)
        #expect(CustomLength.snapped(47, availableMinutes: nil) == 45)
        #expect(CustomLength.snapped(48, availableMinutes: nil) == 50)
        #expect(CustomLength.snapped(0, availableMinutes: nil) == 5)
        #expect(CustomLength.snapped(1000, availableMinutes: nil) == 480)
        #expect(CustomLength.snapped(90, availableMinutes: 40) == 40)
        #expect(CustomLength.snapped(30, availableMinutes: 2) == nil)
    }

    @Test("No option ever exceeds the free time, is off the 5-minute grid, or is out of order")
    func optionsNeverClaimBusyTime() {
        for available in -5...600 {
            let options = CustomLength.options(availableMinutes: available)
            #expect(options.allSatisfy { $0 <= available && $0 % 5 == 0 && $0 >= 5 })
            #expect(options == options.sorted())
            #expect(options.isEmpty == (available < 5))
        }
    }

    @Test("A snapped value is always one the wheel offers")
    func snappedIsAnOption() {
        for available in [5, 9, 10, 49, 50, 54, 55, 300] {
            let options = CustomLength.options(availableMinutes: available)
            for wanted in [-20, 0, 1, 2, 3, 7, 47, 48, 52, 53, 54, 55, 100, 481, 10_000] {
                let snapped = CustomLength.snapped(wanted, availableMinutes: available)
                #expect(snapped.map(options.contains) == true)
            }
        }
    }

    @Test("Rounding up past the top lands on the top, not above it")
    func roundingUpStopsAtTop() {
        // 48 rounds to 50, but only 49 minutes are free, so the top is 45.
        #expect(CustomLength.snapped(48, availableMinutes: 49) == 45)
        #expect(CustomLength.snapped(-3, availableMinutes: nil) == 5)
        #expect(CustomLength.snapped(480, availableMinutes: nil) == 480)
        #expect(CustomLength.snapped(481, availableMinutes: nil) == 480)
    }

    @Test("Labels are hours and minutes, not decimals")
    func labels() {
        #expect(CustomLength.label(50) == "50m")
        #expect(CustomLength.label(180) == "3h")
        #expect(CustomLength.label(190) == "3h 10m")
        #expect(CustomLength.label(65) == "1h 5m")
        #expect(CustomLength.label(480) == "8h")
        #expect(CustomLength.label(5) == "5m")
        #expect(SpokenDuration.text(minutes: 190) == "3 hours 10 minutes")
    }

    // MARK: Draft

    @Test("A custom length is carried as the extra chip and read back")
    func draftCarriesCustom() {
        var d = ComposerDraft()
        #expect(d.customMinutes == nil)
        d.select(customMinutes: 50)
        #expect(d.minutes == 50 && d.extraMinutes == 50 && d.customMinutes == 50)
    }

    @Test("A custom length equal to a preset selects the preset, no custom chip")
    func customEqualToPreset() {
        var d = ComposerDraft()
        d.select(customMinutes: 50)
        d.select(customMinutes: 60)
        #expect(d.minutes == 60 && d.extraMinutes == nil && d.customMinutes == nil)
    }

    @Test("Every preset length reads as no custom length")
    func presetsAreNotCustom() {
        for preset in ComposerDraft.presetDurations {
            var d = ComposerDraft()
            d.select(minutes: preset)
            #expect(d.customMinutes == nil)
        }
    }

    @Test("A preset suggestion leaves the Custom chip unselected")
    func presetSuggestionNotCustom() {
        var d = ComposerDraft()
        d.apply(TitleSuggestion(title: "Gym", minutes: 45, categorySlug: nil))
        #expect(d.customMinutes == nil && d.extraMinutes == nil)
    }

    @Test("No free time leaves the Custom chip empty, not 0m")
    func zeroIsNotCustom() {
        var d = ComposerDraft()
        d.select(minutes: 0)
        #expect(d.customMinutes == nil)
    }

    @Test("A preset chip tap clears the custom length")
    func presetClearsCustom() {
        var d = ComposerDraft()
        d.select(customMinutes: 50)
        d.select(minutes: 45)
        #expect(d.customMinutes == nil && d.extraMinutes == nil)
    }

    @Test("Submitting clears the title and keeps the custom length")
    func resetKeepsCustom() {
        var d = ComposerDraft()
        d.title = "Read"
        d.select(customMinutes: 190)
        d.resetTitle()
        #expect(d.title.isEmpty && d.minutes == 190 && d.customMinutes == 190)
    }

    @Test("A suggestion with an odd length shows on the Custom chip")
    func suggestionSetsCustom() {
        var d = ComposerDraft()
        d.apply(TitleSuggestion(title: "Gym", minutes: 50, categorySlug: nil))
        #expect(d.customMinutes == 50)
    }

    @Test("Same-as-last and suggestions longer than the room still clamp")
    func clampStillApplies() {
        // The sheet's path: fit first, then store. A custom value over the room is cut.
        let fitted = DaySchedule.fitMinutes(190, availableMinutes: 120)
        var d = ComposerDraft()
        d.select(customMinutes: fitted)
        #expect(d.minutes == 120 && d.customMinutes == nil)
        let odd = DaySchedule.fitMinutes(95, availableMinutes: 55)
        d.select(customMinutes: odd)
        #expect(d.minutes == 55 && d.customMinutes == 55)
    }

    @Test("The picker never offers more than the room the clamp allows")
    func pickerRangeIsInsideTheClamp() {
        for available in [5, 17, 55, 120, 300] {
            let top = CustomLength.maximum(availableMinutes: available) ?? 0
            #expect(DaySchedule.fitMinutes(top, availableMinutes: available) == top)
        }
    }

    // MARK: Submit

    @Test("The New block sheet writes a block as long as the custom length")
    func writesCustomLength() throws {
        let calendar = Calendar.current
        let day = TestDates.ordinaryDay(weekday: 2)
        func at(_ h: Int, _ m: Int = 0) -> Date { calendar.date(bySettingHour: h, minute: m, second: 0, of: day) ?? day }
        let container = try ModelContainer(
            for: TaskItem.self, DayTemplate.self, TemplateRow.self, TemplateAssignment.self, ActivityDay.self, CategoryDefinition.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        let writer = FakeBlockWriter()
        let planner = DayPlanner(writer: writer, context: context, clock: { at(10) })
        let window = TimeRange(start: at(7), end: at(22))
        let inputs = DayPlanInputs(date: day, now: at(10), isToday: true, window: window,
                                   plannableWindow: TimeRange(start: at(10), end: at(22)),
                                   alarmMinutesBefore: nil, calendar: calendar, hiddenCalendarIDs: [])
        var d = ComposerDraft()
        d.title = "Read"
        d.select(customMinutes: 190)
        let range = TimeRange(start: at(11), duration: TimeInterval(d.minutes * 60))
        let outcome = try planner.addBlockIfFree(title: d.title, range: range, categorySlug: d.category, inputs: inputs)
        guard case .written(let block) = outcome else {
            Issue.record("expected .written, got \(outcome)")
            return
        }
        #expect(block.range.duration == 190 * 60)
    }

    @Test("The inbox task takes its estimate from the draft's custom length")
    func inboxEstimate() throws {
        var d = ComposerDraft()
        d.title = "Read"
        d.select(customMinutes: 190)
        let task = TaskItem(title: d.title, estimatedMinutes: d.minutes, categoryRaw: d.category, sortIndex: 1)
        #expect(task.estimatedMinutes == 190)
    }
}
