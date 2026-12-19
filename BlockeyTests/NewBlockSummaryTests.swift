import Testing
import Foundation
@testable import Blockey

/// The summary and overlap line under the New block page's rows (docs/ui-spec-new-block.md,
/// 1.6 and 4.3). Times are built with `Calendar.current` through `TestDates`; expected strings go
/// through the same formatters the app uses, because the range text carries locale specific
/// spacing that a literal in a test would get wrong.
@Suite("New block summary")
struct NewBlockSummaryTests {

    private let cal = TestDates.calendar(timeZone: TimeZone(identifier: "UTC"))
    private var day: Date { TestDates.ordinaryDay(in: cal) }

    private func at(_ h: Int, _ m: Int = 0) -> Date {
        cal.date(byAdding: .minute, value: h * 60 + m, to: cal.startOfDay(for: day)) ?? day
    }
    private func span(_ h1: Int, _ m1: Int, _ h2: Int, _ m2: Int) -> TimeRange {
        TimeRange(start: at(h1, m1), end: at(h2, m2))
    }
    private func meeting(_ title: String, _ h1: Int, _ m1: Int, _ h2: Int, _ m2: Int) -> OverlapCopy.Meeting {
        OverlapCopy.Meeting(title: title, range: span(h1, m1, h2, m2))
    }

    private func state(_ range: TimeRange, fixed: [OverlapCopy.Meeting] = [], busy: [TimeRange]? = nil,
                       windowEnd: Date? = nil) -> NewBlockSummary.State {
        NewBlockSummary.state(range: range, fixed: fixed, busy: busy ?? fixed.map(\.range),
                              windowEnd: windowEnd ?? at(22))
    }

    @Test("Free after the block: names when the next thing starts")
    func freeUntilNextMeeting() {
        let call = meeting("Client call", 13, 0, 14, 0)
        let range = span(12, 0, 12, 45)
        let s = state(range, fixed: [call])
        #expect(s == .free(until: at(13)))
        let text = NewBlockSummary.text(s, locale: Locale(identifier: "en_GB"), calendar: cal, range: range)
        #expect(text.hasSuffix(" \u{00B7} free until 13:00"))
        #expect(text.hasPrefix("12:00"))
        #expect(text.contains("12:45"))
        let us = NewBlockSummary.text(s, locale: Locale(identifier: "en_US"), calendar: cal, range: range)
        #expect(us.hasSuffix(" \u{00B7} free until 1:00\u{202F}PM") || us.hasSuffix(" \u{00B7} free until 1:00 PM"))
    }

    @Test("A block that ends exactly when a meeting starts is not a clash and has no tail")
    func touching() {
        let call = meeting("Client call", 13, 0, 14, 0)
        let range = span(12, 15, 13, 0)
        let s = state(range, fixed: [call])
        #expect(s == .free(until: nil))
        let text = NewBlockSummary.text(s, locale: Locale(identifier: "en_GB"), calendar: cal, range: range)
        #expect(!text.contains("free until"))
    }

    @Test("Over a meeting: the overlap line replaces the summary")
    func overlapping() {
        let call = meeting("Client call", 13, 0, 14, 0)
        let s = state(span(12, 30, 13, 15), fixed: [call])
        #expect(s == .overlapsFixed([call]))
        let line = NewBlockSummary.overlapLine([call])
        #expect(line == "\(OverlapCopy.row([call]) ?? "") You can still add it.")
        #expect(line?.hasPrefix("Overlaps Client call, ") == true)
        #expect(line?.hasSuffix(" You can still add it.") == true)
        #expect(NewBlockSummary.text(s, locale: .current, calendar: cal, range: span(12, 30, 13, 15)) == line)
    }

    @Test("Two meetings, three, and an untitled one")
    func counts() {
        let a = meeting("Client call", 13, 0, 14, 0)
        let b = meeting("Design review", 13, 0, 14, 0)
        let c = meeting("1:1", 13, 0, 14, 0)
        #expect(NewBlockSummary.overlapLine([a, b]) == "Overlaps Client call and Design review. You can still add it.")
        #expect(NewBlockSummary.overlapLine([a, b, c]) == "Overlaps Client call and 2 more events. You can still add it.")
        let blank = meeting("", 13, 0, 14, 0)
        #expect(NewBlockSummary.overlapLine([blank, b]) == "Overlaps an event and Design review. You can still add it.")
        #expect(NewBlockSummary.overlapLine([]) == nil)
    }

    @Test("Nothing later: free until the end of the planning window, unless the block runs to it")
    func windowEnd() {
        #expect(state(span(20, 0, 20, 30)) == .free(until: at(22)))
        #expect(state(span(21, 45, 22, 30)) == .free(until: nil))
        #expect(state(span(21, 30, 22, 0)) == .free(until: nil))
    }

    @Test("Over only your own block: no warning and no tail")
    func ownBlock() {
        let own = span(14, 0, 15, 0)
        let s = state(span(14, 30, 15, 0), busy: [own])
        #expect(s == .free(until: nil))
        #expect(NewBlockSummary.overlapLine([]) == nil)
    }

    @Test("A zero length meeting is not a clash")
    func zeroLength() {
        let reminder = meeting("Reminder", 12, 15, 12, 15)
        #expect(state(span(12, 0, 12, 45), fixed: [reminder], busy: []) == .free(until: at(22)))
    }

    @Test("Free until: the earliest later start among meetings and own blocks")
    func nextBusy() {
        let own = span(12, 50, 13, 10)
        let call = meeting("Call", 15, 0, 16, 0)
        #expect(state(span(12, 0, 12, 45), fixed: [call], busy: [own, call.range]) == .free(until: at(12, 50)))
    }

    @Test("Only meetings the page has not shown count as new")
    func newMeetings() {
        let a = meeting("Client call", 13, 0, 14, 0)
        let b = meeting("Design review", 13, 30, 14, 0)
        let sameTitleOtherDay = OverlapCopy.Meeting(
            title: "Client call",
            range: TimeRange(start: cal.date(byAdding: .day, value: 1, to: a.range.start) ?? a.range.start,
                             end: cal.date(byAdding: .day, value: 1, to: a.range.end) ?? a.range.end))
        #expect(NewBlockSummary.newMeetings(shown: [a], fresh: [a, b]) == [b])
        #expect(NewBlockSummary.newMeetings(shown: [], fresh: []) == [])
        #expect(NewBlockSummary.newMeetings(shown: [a], fresh: [a]) == [])
        // A recurring event repeats its title: the range tells the days apart.
        #expect(NewBlockSummary.newMeetings(shown: [a], fresh: [sameTitleOtherDay]) == [sameTitleOtherDay])
    }

    @Test("Identical meetings are counted, so an extra copy is new")
    func newMeetingsMultiset() {
        let a = meeting("Standup", 13, 0, 14, 0)
        #expect(NewBlockSummary.newMeetings(shown: [a], fresh: [a, a]) == [a])
        #expect(NewBlockSummary.newMeetings(shown: [a, a], fresh: [a, a]) == [])
        #expect(NewBlockSummary.newMeetings(shown: [a, a], fresh: [a]) == [])
        #expect(NewBlockSummary.newMeetings(shown: [], fresh: [a, a]) == [a, a])
    }

    @Test("No em dash or hyphen form of the overlap line")
    func noDashes() {
        let line = NewBlockSummary.overlapLine([meeting("Client call", 13, 0, 14, 0)]) ?? ""
        #expect(!line.contains("\u{2014}"))
        #expect(!line.contains(" - "))
    }
}
