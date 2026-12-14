import Foundation
import Testing
@testable import Blockey

/// The one rule `isDone` changes on a chip: which mark the slot gets (spec 7.3). The title
/// treatment that goes with it is a view detail and is checked in the preview, not here.
@Suite("Chip mark")
struct ChipMarkTests {

    private let style = CategoryCatalog(definitions: []).style("deep")

    @Test("A block that is not done shows its category")
    func notDone() {
        #expect(ChipMark.forBlock(style: style, isDone: false) == .category(style))
    }

    @Test("A done block swaps the category for the check")
    func done() {
        #expect(ChipMark.forBlock(style: style, isDone: true) == .done)
    }

    @Test("A meeting's lock is not any block's mark")
    func lockIsDistinct() {
        #expect(ChipMark.lock != .done)
        #expect(ChipMark.lock != .category(style))
    }
}

@Suite("Now pill text")
struct NowPillTextTests {

    private func at(_ hour: Int, _ minute: Int) -> (Date, Calendar) {
        let calendar = Calendar.current
        let date = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: .now) ?? .now
        return (date, calendar)
    }

    @Test("Evening reads as a 12-hour time without a leading zero")
    func evening() {
        let (d, c) = at(21, 5)
        #expect(NowPillText.string(for: d, calendar: c, uses24Hour: false) == "9:05")
    }

    @Test("Midnight and noon read as 12")
    func midnightAndNoon() {
        let (m, c) = at(0, 30)
        let (n, _) = at(12, 0)
        #expect(NowPillText.string(for: m, calendar: c, uses24Hour: false) == "12:30")
        #expect(NowPillText.string(for: n, calendar: c, uses24Hour: false) == "12:00")
    }

    @Test("A 24-hour locale keeps its hour")
    func twentyFourHour() {
        let (d, c) = at(21, 50)
        #expect(NowPillText.string(for: d, calendar: c, uses24Hour: true) == "21:50")
    }
}

@Suite("Now pill and hour labels")
struct NowPillLabelTests {

    @Test("The hour label is hidden when the pill is on its hour")
    func hiddenOnTheHour() {
        #expect(TimelineCanvas.pillCoversLabel(hourY: 640, nowY: 640))
    }

    @Test("The label stays visible exactly 16pt away, and hides just inside it, on both sides")
    func boundary() {
        #expect(!TimelineCanvas.pillCoversLabel(hourY: 640, nowY: 656))
        #expect(TimelineCanvas.pillCoversLabel(hourY: 640, nowY: 655.9))
        #expect(!TimelineCanvas.pillCoversLabel(hourY: 640, nowY: 624))
        #expect(TimelineCanvas.pillCoversLabel(hourY: 640, nowY: 624.1))
    }

    @Test("At 64pt an hour the label hides within a quarter hour of the hour")
    func quarterHour() {
        let hourHeight: CGFloat = 64
        #expect(TimelineCanvas.pillCoversLabel(hourY: 0, nowY: 14.0 / 60 * hourHeight))
        #expect(!TimelineCanvas.pillCoversLabel(hourY: 0, nowY: 16.0 / 60 * hourHeight))
    }
}

@Suite("Now pill text across calendars")
struct NowPillTextCalendarTests {

    private func at(_ hour: Int, _ minute: Int, in calendar: Calendar) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: .now) ?? .now
    }

    @Test("The last minute before midnight and the first after read as 11:59 and 12:00 in 12-hour time")
    func aroundMidnight() {
        let c = Calendar.current
        #expect(NowPillText.string(for: at(23, 59, in: c), calendar: c, uses24Hour: false) == "11:59")
        #expect(NowPillText.string(for: at(0, 0, in: c), calendar: c, uses24Hour: false) == "12:00")
    }

    @Test("Just after noon reads 12:59, and 13:00 reads 1:00")
    func aroundNoon() {
        let c = Calendar.current
        #expect(NowPillText.string(for: at(12, 59, in: c), calendar: c, uses24Hour: false) == "12:59")
        #expect(NowPillText.string(for: at(13, 0, in: c), calendar: c, uses24Hour: false) == "1:00")
    }

    @Test("A 24-hour locale shows hour 0 as 0, and the minute is always two digits")
    func twentyFourHourEdges() {
        let c = Calendar.current
        #expect(NowPillText.string(for: at(0, 5, in: c), calendar: c, uses24Hour: true) == "0:05")
        #expect(NowPillText.string(for: at(23, 59, in: c), calendar: c, uses24Hour: true) == "23:59")
    }

    @Test("Every hour of the day reads the same under a Buddhist and a Gregorian calendar")
    func calendarIdentifierDoesNotChangeTheClock() {
        var greg = Calendar(identifier: .gregorian)
        var buddhist = Calendar(identifier: .buddhist)
        greg.timeZone = .current
        buddhist.timeZone = .current
        for hour in 0..<24 {
            let date = at(hour, 7, in: greg)
            #expect(NowPillText.string(for: date, calendar: buddhist, uses24Hour: true)
                    == NowPillText.string(for: date, calendar: greg, uses24Hour: true))
            #expect(NowPillText.string(for: date, calendar: buddhist, uses24Hour: false)
                    == NowPillText.string(for: date, calendar: greg, uses24Hour: false))
        }
    }
}
