import Testing
import Foundation
@testable import Blockey

/// E4 (#14) sections 3, 4 and 5.4: every spoken string on the timeline comes from one pure helper.
/// Exact strings for en_US and en_GB; Thai is shape only, because its output cannot be verified here.
@Suite("TimelineSpeech")
struct TimelineSpeechTests {

    private var gregorian: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York") ?? .gmt
        return c
    }
    private let us = Locale(identifier: "en_US")
    private let gb = Locale(identifier: "en_GB")

    private func at(_ h: Int, _ m: Int = 0, dayOffset: Int = 0) -> Date {
        let base = gregorian.date(from: DateComponents(year: 2027, month: 5, day: 4 + dayOffset)) ?? .distantPast
        return gregorian.date(bySettingHour: h, minute: m, second: 0, of: base) ?? base
    }
    private func r(_ h1: Int, _ m1: Int, _ h2: Int, _ m2: Int, endDayOffset: Int = 0) -> TimeRange {
        TimeRange(start: at(h1, m1), end: at(h2, m2, dayOffset: endDayOffset))
    }
    private func range(_ x: TimeRange, _ locale: Locale) -> String {
        TimelineSpeech.range(x, calendar: gregorian, locale: locale)
    }

    // MARK: Time ranges

    @Test("12 hour: shared AM or PM is said once, whole hours drop the minutes")
    func twelveHour() {
        #expect(range(r(9, 30, 10, 0), us) == "9:30 to 10 AM")
        #expect(range(r(14, 0, 15, 0), us) == "2 to 3 PM")
        #expect(range(r(13, 15, 14, 0), us) == "1:15 to 2 PM")
        #expect(range(r(14, 15, 15, 15), us) == "2:15 to 3:15 PM")
    }

    @Test("12 hour: ends in different halves keep both periods")
    func halves() {
        #expect(range(r(11, 30, 12, 30), us) == "11:30 AM to 12:30 PM")
        #expect(range(r(23, 0, 0, 0, endDayOffset: 1), us) == "11 PM to 12 AM")
    }

    @Test("24 hour always says the minutes")
    func twentyFourHour() {
        #expect(range(r(9, 30, 10, 0), gb) == "09:30 to 10:00")
        #expect(range(r(14, 0, 15, 0), gb) == "14:00 to 15:00")
    }

    @Test("The narrow no-break space never reaches the output")
    func narrowSpace() {
        let text = range(r(11, 30, 12, 30), us) + TimelineSpeech.time(at(9, 5), calendar: gregorian, locale: us)
        #expect(!text.contains("\u{202F}"))
        #expect(!text.contains("\u{00A0}"))
    }

    @Test("A single time")
    func singleTime() {
        #expect(TimelineSpeech.time(at(14, 41), calendar: gregorian, locale: us) == "2:41 PM")
        #expect(TimelineSpeech.time(at(14, 0), calendar: gregorian, locale: us) == "2 PM")
        #expect(TimelineSpeech.time(at(14, 41), calendar: gregorian, locale: gb) == "14:41")
    }

    @Test("A range that ends at the end of a 23 or 25 hour day speaks without crashing")
    func daylightSavingEnds() {
        for (y, m, d) in [(2027, 3, 14), (2027, 11, 7)] {
            let start = gregorian.date(from: DateComponents(year: y, month: m, day: d)) ?? .distantPast
            let end = gregorian.dateInterval(of: .day, for: start)?.end ?? start
            let text = range(TimeRange(start: end.addingTimeInterval(-3600), end: end), us)
            #expect(!text.isEmpty)
            #expect(text.contains(" to "))
        }
    }

    @Test("Thai, in both hour cycles and the Buddhist calendar: shape only")
    func thai() {
        var buddhist = Calendar(identifier: .buddhist)
        buddhist.timeZone = TimeZone(identifier: "Asia/Bangkok") ?? .gmt
        let start = buddhist.date(from: DateComponents(year: 2570, month: 5, day: 4, hour: 9, minute: 30)) ?? .distantPast
        let span = TimeRange(start: start, duration: 30 * 60)
        func thai(_ cycle: Locale.HourCycle) -> Locale {
            var parts = Locale.Components(languageCode: "th", languageRegion: "TH")
            parts.hourCycle = cycle
            return Locale(components: parts)
        }
        let th24 = thai(.zeroToTwentyThree)
        let th12 = thai(.oneToTwelve)
        let s24 = TimelineSpeech.range(span, calendar: buddhist, locale: th24)
        let s12 = TimelineSpeech.range(span, calendar: buddhist, locale: th12)
        #expect(s24.contains(" to "))
        #expect(!s24.contains("AM") && !s24.contains("PM"))
        #expect(s12.contains(" to "))
        #expect(!s12.isEmpty)
        #expect(!s12.contains("\u{202F}"))
    }

    // MARK: Meetings and blocks

    @Test("A meeting reads title and kind, then time and that it cannot move")
    func meeting() {
        #expect(TimelineSpeech.meetingLabel(title: "Standup") == "Standup, meeting")
        #expect(TimelineSpeech.meetingLabel(title: "(no title)") == "Untitled, meeting")
        #expect(TimelineSpeech.meetingLabel(title: "  ") == "Untitled, meeting")
        #expect(TimelineSpeech.meetingValue(range: r(9, 30, 10, 0), calendar: gregorian, locale: us)
                == "9:30 to 10 AM, not movable")
    }

    @Test("A block names its category, once when the title is the category")
    func blockLabel() {
        #expect(TimelineSpeech.blockLabel(title: "Deep work", categoryTitle: "Deep work", isDone: false) == "Deep work block")
        #expect(TimelineSpeech.blockLabel(title: "deep WORK", categoryTitle: "Deep work", isDone: false) == "Deep work block")
        #expect(TimelineSpeech.blockLabel(title: "Write the post", categoryTitle: "Deep work", isDone: false)
                == "Write the post, Deep work block")
        #expect(TimelineSpeech.blockLabel(title: "Write", categoryTitle: "Gym", isDone: false) == "Write, Gym block")
        #expect(TimelineSpeech.blockLabel(title: "Gym", categoryTitle: "Gym", isDone: false) == "Gym block")
        #expect(TimelineSpeech.blockLabel(title: "Gym", categoryTitle: "Gym", isDone: true) == "Gym block, done")
        #expect(TimelineSpeech.blockLabel(title: "", categoryTitle: "Gym", isDone: false) == "Untitled, Gym block")
    }

    @Test("A block's value: time, then what it overlaps, then not movable")
    func blockValue() {
        let design = OverlapCopy.Meeting(title: "Design review", range: r(11, 0, 12, 0))
        #expect(TimelineSpeech.blockValue(range: r(14, 0, 15, 0), overlaps: [], isEditable: true,
                                          calendar: gregorian, locale: us) == "2 to 3 PM")
        #expect(TimelineSpeech.blockValue(range: r(11, 0, 11, 45), overlaps: [design], isEditable: true,
                                          calendar: gregorian, locale: us) == "11 to 11:45 AM, overlaps Design review")
        #expect(TimelineSpeech.blockValue(range: r(11, 0, 11, 45), overlaps: [design], isEditable: false,
                                          calendar: gregorian, locale: us)
                == "11 to 11:45 AM, overlaps Design review, not movable")
    }

    // MARK: Free slot and now

    @Test("A free slot says its length, its time and what a tap does")
    func freeSlot() {
        #expect(TimelineSpeech.freeSlotLabel(minutes: 45) == "Free slot, 45 minutes")
        #expect(TimelineSpeech.freeSlotLabel(minutes: 90) == "Free slot, 1 hour 30 minutes")
        #expect(TimelineSpeech.freeSlotValue(range: r(13, 15, 14, 0), calendar: gregorian, locale: us) == "1:15 to 2 PM")
        #expect(TimelineSpeech.freeSlotHint(armedTitle: nil) == "Opens the new block form")
        #expect(TimelineSpeech.freeSlotHint(armedTitle: "Write the launch post")
                == "Places \u{201C}Write the launch post\u{201D} here")
    }

    @Test("The now line is one element")
    func now() {
        #expect(TimelineSpeech.nowLabel == "Now")
        #expect(TimelineSpeech.nowValue(at(14, 41), calendar: gregorian, locale: us) == "2:41 PM")
    }

    // MARK: Results of a rotor action

    @Test("Moved and resized results speak the new range and any overlap")
    func results() {
        let design = OverlapCopy.Meeting(title: "Design review", range: r(11, 0, 12, 0))
        #expect(TimelineSpeech.moved(to: r(14, 15, 15, 15), overlaps: [], calendar: gregorian, locale: us)
                == "Moved to 2:15 to 3:15 PM")
        #expect(TimelineSpeech.moved(to: r(11, 0, 12, 0), overlaps: [design], calendar: gregorian, locale: us)
                == "Moved to 11 AM to 12 PM, overlaps Design review")
        #expect(TimelineSpeech.lengthChanged(to: r(14, 0, 15, 15), overlaps: [], calendar: gregorian, locale: us)
                == "Now 1 hour 15 minutes, 2 to 3:15 PM")
    }

    // MARK: Reading order

    @Test("Earlier reads first; same start: meeting, then block, then higher column; slot after")
    func priority() {
        let visible = at(8)
        func p(_ kind: TimelineSpeech.ReadingKind, _ h: Int, _ m: Int = 0, column: Int = 0) -> Double {
            TimelineSpeech.readingPriority(start: at(h, m), visibleStart: visible, kind: kind, column: column)
        }
        #expect(p(.block, 9) > p(.block, 10))
        #expect(p(.meeting, 9) > p(.block, 9))
        #expect(p(.block, 9) > p(.block, 9, column: 1))
        #expect(p(.block, 9) > p(.freeSlot, 9))
        // Between neighbours: a slot at 10:00 sits between a block at 9 and a block at 11.
        #expect(p(.block, 9) > p(.freeSlot, 10) && p(.freeSlot, 10) > p(.block, 11))
        // Now sits after an item that started before it, before one that starts after.
        #expect(p(.block, 11) > p(.now, 11, 40) && p(.now, 11, 40) > p(.freeSlot, 12))
    }

    @Test("Priority counts elapsed seconds, so a 25 hour day still orders")
    func priorityDaylightSaving() {
        let day = gregorian.date(from: DateComponents(year: 2027, month: 11, day: 7)) ?? .distantPast
        let early = day.addingTimeInterval(3600)
        let late = day.addingTimeInterval(20 * 3600)
        let a = TimelineSpeech.readingPriority(start: early, visibleStart: day, kind: .block, column: 0)
        let b = TimelineSpeech.readingPriority(start: late, visibleStart: day, kind: .block, column: 0)
        #expect(a > b)
    }
}
