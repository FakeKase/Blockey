import Testing
import Foundation
@testable import Blockey

/// E4 (#14) section 2.7: a short meeting must not be covered by the block that follows it.
@Suite("TimelineLayout minimum footprint")
struct TimelineLayoutFootprintTests {

    private let base = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private func span(_ startMin: Int, _ minutes: Int) -> TimeRange {
        TimeRange(start: base.addingTimeInterval(TimeInterval(startMin * 60)), duration: TimeInterval(minutes * 60))
    }
    private func columns(_ ranges: [TimeRange], minimum: TimeInterval? = nil) -> [TimelineLayout.Placed<TimeRange>] {
        if let minimum {
            return TimelineLayout.columns(for: ranges, range: { $0 }, minimumDuration: minimum)
        }
        return TimelineLayout.columns(for: ranges, range: { $0 })
    }

    @Test("Zero minimum changes nothing: a 5 minute item and one at its end are separate clusters")
    func defaultUnchanged() {
        let placed = columns([span(0, 5), span(5, 30)])
        #expect(placed.map(\.columnCount) == [1, 1])
        #expect(columns([span(0, 5), span(5, 30)], minimum: 0).map(\.columnCount) == [1, 1])
    }

    @Test("A 5 minute meeting and a block at its end share a cluster at 15 minutes")
    func shortMeetingNotCovered() {
        let placed = columns([span(0, 5), span(5, 60)], minimum: 15 * 60)
        #expect(placed.map(\.columnCount) == [2, 2])
        #expect(placed.map(\.column) == [0, 1])
    }

    @Test("Two back-to-back 15 minute blocks stay full width")
    func backToBack() {
        let placed = columns([span(0, 15), span(15, 15), span(30, 15)], minimum: 15 * 60)
        #expect(placed.map(\.columnCount) == [1, 1, 1])
    }

    @Test("A 10 minute item and an item 10 minutes later share a cluster")
    func tenMinutes() {
        let placed = columns([span(0, 10), span(10, 30)], minimum: 15 * 60)
        #expect(placed.map(\.columnCount) == [2, 2])
    }

    @Test("Items already at least 15 minutes are unaffected, and the real range is untouched")
    func longItemsUnchanged() {
        let ranges = [span(0, 60), span(30, 60), span(120, 20)]
        let with = columns(ranges, minimum: 15 * 60)
        let without = columns(ranges)
        #expect(with.map(\.column) == without.map(\.column))
        #expect(with.map(\.columnCount) == without.map(\.columnCount))
        #expect(with.map(\.item) == without.map(\.item))
    }
}
