import Testing
import Foundation
@testable import Blockey

/// E4 (#14) section 5.6: the rotor actions' pure rule. A nudge refuses; it never clamps.
@Suite("ManualEdit nudge")
struct ManualEditNudgeTests {

    private func calendars() -> [Calendar] {
        var ny = Calendar(identifier: .gregorian)
        ny.timeZone = TimeZone(identifier: "America/New_York") ?? .gmt
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = TimeZone(identifier: "Asia/Bangkok") ?? .gmt
        return [ny, buddhist, Calendar.current]
    }

    private func at(_ c: Calendar, _ h: Int, _ m: Int = 0, _ s: Int = 0, on day: Date) -> Date {
        c.date(bySettingHour: h, minute: m, second: s, of: day) ?? day
    }

    private func day(_ c: Calendar) -> Date { TestDates.ordinaryDay(in: c) }

    private func range(_ c: Calendar, _ h: Int, _ m: Int = 0, minutes: Int, s: Int = 0) -> TimeRange {
        TimeRange(start: at(c, h, m, s, on: day(c)), duration: TimeInterval(minutes * 60))
    }

    private func nudge(_ n: AccessibilityNudge, _ r: TimeRange, _ c: Calendar) -> NudgeOutcome {
        ManualEdit.nudge(n, original: r, calendar: c)
    }

    @Test("Later moves start and end by 15 minutes")
    func later() {
        for c in calendars() {
            let r = range(c, 14, minutes: 60)
            #expect(nudge(.later, r, c) == .changed(range(c, 14, 15, minutes: 60)))
        }
    }

    @Test("Earlier at the start of the day is refused, with no partial step")
    func earlierRefused() {
        for c in calendars() {
            #expect(nudge(.earlier, range(c, 0, minutes: 60), c) == .refused(.startsBeforeMidnight))
            #expect(nudge(.earlier, range(c, 0, 10, minutes: 60), c) == .refused(.startsBeforeMidnight))
            #expect(nudge(.earlier, range(c, 0, 15, minutes: 60), c) == .changed(range(c, 0, minutes: 60)))
        }
    }

    @Test("Later may end exactly at midnight, not past it")
    func laterBound() {
        for c in calendars() {
            #expect(nudge(.later, range(c, 22, 45, minutes: 60), c) == .changed(range(c, 23, minutes: 60)))
            #expect(nudge(.later, range(c, 23, minutes: 60), c) == .refused(.endsAfterMidnight))
        }
    }

    @Test("Longer: day bound first, then the 480 minute ceiling")
    func longer() {
        for c in calendars() {
            #expect(nudge(.longer, range(c, 22, minutes: 105), c) == .changed(range(c, 22, minutes: 120)))
            #expect(nudge(.longer, range(c, 22, minutes: 120), c) == .refused(.endsAfterMidnight))
            #expect(nudge(.longer, range(c, 8, minutes: 465), c) == .changed(range(c, 8, minutes: 480)))
            #expect(nudge(.longer, range(c, 8, minutes: 480), c) == .refused(.tooLong))
            #expect(nudge(.longer, range(c, 8, minutes: 470), c) == .refused(.tooLong))
            #expect(nudge(.longer, range(c, 23, 45, minutes: 30), c) == .refused(.endsAfterMidnight))
        }
    }

    @Test("Shorter keeps at least 15 minutes")
    func shorter() {
        for c in calendars() {
            #expect(nudge(.shorter, range(c, 9, minutes: 30), c) == .changed(range(c, 9, minutes: 15)))
            #expect(nudge(.shorter, range(c, 9, minutes: 15), c) == .refused(.tooShort))
            #expect(nudge(.shorter, range(c, 9, minutes: 20), c) == .refused(.tooShort))
        }
    }

    @Test("A block over 480 can still be made shorter")
    func overlongShorter() {
        let c = Calendar.current
        #expect(nudge(.shorter, range(c, 6, minutes: 600), c) == .changed(range(c, 6, minutes: 585)))
    }

    @Test("Stray seconds survive")
    func seconds() {
        for c in calendars() {
            let r = range(c, 14, minutes: 60, s: 30)
            let moved = nudge(.later, r, c)
            #expect(moved == .changed(TimeRange(start: r.start.addingTimeInterval(900),
                                                end: r.end.addingTimeInterval(900))))
        }
    }

    @Test("On the 23 and 25 hour days the real end of the day is the bound")
    func daylightSaving() {
        var ny = Calendar(identifier: .gregorian)
        ny.timeZone = TimeZone(identifier: "America/New_York") ?? .gmt
        for (y, m, d) in [(2027, 3, 14), (2027, 11, 7)] {
            let start = ny.date(from: DateComponents(year: y, month: m, day: d)) ?? .distantPast
            let end = ny.dateInterval(of: .day, for: start)?.end ?? start
            let block = TimeRange(start: end.addingTimeInterval(-3600), end: end)
            #expect(nudge(.later, block, ny) == .refused(.endsAfterMidnight))
            #expect(nudge(.earlier, block, ny)
                    == .changed(TimeRange(start: end.addingTimeInterval(-4500), end: end.addingTimeInterval(-900))))
        }
    }

    @Test("Spoken refusals name the direction and the reason")
    func refusalCopy() {
        #expect(TimelineSpeech.refusal(.startsBeforeMidnight, for: .earlier)
                == "Can't move earlier. It would start on the day before.")
        #expect(TimelineSpeech.refusal(.endsAfterMidnight, for: .later)
                == "Can't move later. It would end after midnight.")
        #expect(TimelineSpeech.refusal(.endsAfterMidnight, for: .longer)
                == "Can't make it longer. It would end after midnight.")
        #expect(TimelineSpeech.refusal(.tooLong, for: .longer)
                == "Can't make it longer. 8 hours is the longest.")
        #expect(TimelineSpeech.refusal(.tooShort, for: .shorter)
                == "Can't make it shorter. 15 minutes is the shortest.")
    }
}
