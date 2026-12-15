import Testing
import Foundation
@testable import Blockey

@Suite("Overlap copy")
struct OverlapCopyTests {
    private func meeting(_ title: String, _ h1: Int, _ h2: Int) -> OverlapCopy.Meeting {
        let day = TestDates.ordinaryDay()
        func at(_ h: Int) -> Date { Calendar.current.date(bySettingHour: h, minute: 0, second: 0, of: day) ?? day }
        return OverlapCopy.Meeting(title: title, range: TimeRange(start: at(h1), end: at(h2)))
    }

    @Test func nothingOverlappingSaysNothing() {
        #expect(OverlapCopy.row([]) == nil)
        #expect(OverlapCopy.spokenSuffix([]) == "")
    }

    @Test func oneMeetingIsNamedWithItsTime() throws {
        let m = meeting("Design review", 11, 12)
        // Same formatter as every other time in the planning copy, so a locale cannot split them.
        let expected = "Overlaps Design review, \(PlanCopy.timeText(m.range.start)) to \(PlanCopy.timeText(m.range.end))."
        #expect(OverlapCopy.row([m]) == expected)
        #expect(OverlapCopy.spokenSuffix([m]) == ", overlaps Design review")
    }

    @Test func twoMeetingsAreBothNamed() {
        let list = [meeting("Design review", 11, 12), meeting("1:1 with Sam", 11, 12)]
        #expect(OverlapCopy.row(list) == "Overlaps Design review and 1:1 with Sam.")
        #expect(OverlapCopy.spokenSuffix(list) == ", overlaps Design review and 1 more")
    }

    @Test func threeOrMoreCountTheRest() {
        let three = [meeting("A", 9, 10), meeting("B", 9, 10), meeting("C", 9, 10)]
        #expect(OverlapCopy.row(three) == "Overlaps A and 2 more events.")
        #expect(OverlapCopy.spokenSuffix(three) == ", overlaps A and 2 more")
        let four = three + [meeting("D", 9, 10)]
        #expect(OverlapCopy.row(four) == "Overlaps A and 3 more events.")
    }

    @Test func anUntitledMeetingIsCalledAnEvent() {
        for title in ["", "   ", "(no title)"] {
            let m = meeting(title, 9, 10)
            #expect(OverlapCopy.row([m])?.hasPrefix("Overlaps an event, ") == true)
            #expect(OverlapCopy.spokenSuffix([m]) == ", overlaps an event")
        }
    }
}
