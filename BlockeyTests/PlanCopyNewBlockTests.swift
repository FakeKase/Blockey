import Testing
import Foundation
@testable import Blockey

/// The New block copy (docs/ui-spec-today-first.md, section 5). Times are built with
/// `Calendar.current` and compared through `PlanCopy.timeText`, so the tests do not pin a locale
/// but do pin every word around the time.
@Suite("New block copy")
struct PlanCopyNewBlockTests {

    private func time(_ hour: Int, _ minute: Int = 0) -> Date {
        let cal = Calendar.current
        return cal.date(byAdding: .minute, value: hour * 60 + minute, to: cal.startOfDay(for: .now)) ?? .now
    }

    @Test("No free time: today, tomorrow and a named day")
    func noFreeTime() {
        #expect(PlanCopy.noFreeTime(dayPhrase: "today") == "No free time left today.")
        #expect(PlanCopy.noFreeTime(dayPhrase: "tomorrow") == "No free time tomorrow.")
        #expect(PlanCopy.noFreeTime(dayPhrase: "Thursday") == "No free time on Thursday.")
        #expect(PlanCopy.dayHasPassed == "This day has passed.")
    }

    @Test("Added banner: today, and another day, with curly quotes")
    func added() {
        let t = time(14, 30)
        let clock = PlanCopy.timeText(t)
        #expect(PlanCopy.added(title: "Gym", start: t, dayPhrase: "today")
                == "Added \u{201C}Gym\u{201D} at \(clock)")
        #expect(PlanCopy.added(title: "Gym", start: t, dayPhrase: "Thursday")
                == "Added \u{201C}Gym\u{201D} for Thursday at \(clock)")
        #expect(PlanCopy.added(title: "Gym", start: t, dayPhrase: "tomorrow")
                == "Added \u{201C}Gym\u{201D} for tomorrow at \(clock)")
    }

    @Test("Added banner for an overlapping add: the success line, then the overlap words")
    func addedOverlapping() {
        let t = time(13)
        let row = "Overlaps Client call, 1:00 PM to 2:00 PM."
        #expect(PlanCopy.addedOverlapping(title: "Gym", start: t, dayPhrase: "today", overlapRow: row)
                == "Added \u{201C}Gym\u{201D} at \(PlanCopy.timeText(t)). \(row)")
        #expect(PlanCopy.addedOverlapping(title: "Gym", start: t, dayPhrase: "Thursday", overlapRow: row)
                == "Added \u{201C}Gym\u{201D} for Thursday at \(PlanCopy.timeText(t)). \(row)")
    }

    @Test("Same as last chip")
    func sameAsLast() {
        #expect(PlanCopy.sameAsLast(categoryName: "Focus", minutes: 60) == "Same as last: Focus, 1h")
        #expect(PlanCopy.sameAsLast(categoryName: "Move", minutes: 45) == "Same as last: Move, 45m")
    }

    @Test("Tap warnings: silent for a busy tap, worded for the rest")
    func tapWarnings() {
        #expect(PlanCopy.tapWarning(for: .busy) == nil)
        #expect(PlanCopy.tapWarning(for: .tooShort) == "That gap is under 15 minutes. Tap a longer one.")
        #expect(PlanCopy.tapWarning(for: .passed) == "That time has passed. Tap a later time.")
        #expect(PlanCopy.tapWarning(for: .outsideHours)
                == "That is outside your planning hours. You can change them in Settings.")
    }

    @Test("No em dashes in any new string")
    func noEmDashes() {
        let t = time(14)
        let strings = [
            PlanCopy.noFreeTime(dayPhrase: "today"), PlanCopy.noFreeTime(dayPhrase: "Thursday"),
            PlanCopy.dayHasPassed, PlanCopy.added(title: "Gym", start: t, dayPhrase: "today"),
            PlanCopy.addedOverlapping(title: "Gym", start: t, dayPhrase: "today",
                                      overlapRow: "Overlaps Client call and 2 more events."),
            PlanCopy.sameAsLast(categoryName: "Focus", minutes: 60),
        ] + [DaySchedule.TapRejection.tooShort, .passed, .outsideHours].compactMap(PlanCopy.tapWarning(for:))
        for string in strings {
            #expect(!string.contains("\u{2014}"), "\(string)")
            #expect(!string.contains("\u{2013}"), "\(string)")
        }
    }
}
