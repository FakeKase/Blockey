import Foundation

/// The line under the New block page's rows (`docs/ui-spec-new-block.md` 1.6 and 4.3): when the
/// block is free of clashes it says where the free time ends, and when it overlaps a fixed
/// event it says so in the app's one set of overlap words. Foundation only, so it is tested.
enum NewBlockSummary {

    enum State: Equatable {
        /// No fixed event in the way. `until` is when the next thing starts (or the planning
        /// window ends), nil for no tail: the block ends right where something starts, or runs to
        /// the end of the window, or overlaps one of your own blocks (which is not warned about:
        /// the timeline lays them side by side).
        case free(until: Date?)
        /// Overlaps these fixed events (`DayContents.blockingFixed`), in start order.
        case overlapsFixed([OverlapCopy.Meeting])
    }

    static let stillAddable = "You can still add it."

    /// `fixed` is every blocking fixed event on the day, `busy` is fixed events and your own
    /// blocks, and `windowEnd` is where the planning window ends. A clash is
    /// `ManualEdit.conflicts`: half open, zero length events never count, so a block ending at
    /// 13:00 against a 13:00 meeting is clear.
    static func state(range: TimeRange, fixed: [OverlapCopy.Meeting], busy: [TimeRange],
                      windowEnd: Date) -> State {
        let clashes = ManualEdit.conflicts(range, with: fixed, range: \.range)
        if !clashes.isEmpty { return .overlapsFixed(clashes) }
        let real = busy.filter { !$0.isEmpty }
        if real.contains(where: { $0.overlaps(range) }) { return .free(until: nil) }
        if let next = real.map(\.start).filter({ $0 >= range.end }).min() {
            return .free(until: next == range.end ? nil : next)
        }
        return .free(until: range.end < windowEnd ? windowEnd : nil)
    }

    /// `Overlaps Client call, 1:00 PM to 2:00 PM. You can still add it.`, or nil with no clash.
    static func overlapLine(_ meetings: [OverlapCopy.Meeting]) -> String? {
        OverlapCopy.row(meetings).map { "\($0) \(stillAddable)" }
    }

    /// The summary as drawn: `12:00 – 12:45 · free until 13:00`, or the overlap line.
    /// `locale` and `calendar` are parameters so the output can be tested in a 12 and a 24 hour
    /// locale; the view passes the environment's.
    static func text(_ state: State, locale: Locale, calendar: Calendar, range: TimeRange) -> String {
        switch state {
        case .overlapsFixed(let meetings):
            return overlapLine(meetings) ?? ""
        case .free(let until):
            let span = rangeText(range, locale: locale, calendar: calendar)
            guard let until else { return span }
            return "\(span) \u{00B7} free until \(timeText(until, locale: locale, calendar: calendar))"
        }
    }

    /// The meetings in `fresh` that `shown` did not name. Title and range, not an id: a
    /// recurring event shares its identifier across days.
    static func newMeetings(shown: [OverlapCopy.Meeting], fresh: [OverlapCopy.Meeting]) -> [OverlapCopy.Meeting] {
        // A multiset: two identical meetings are two meetings, so a fresh list with more copies
        // than were shown counts the extras as new.
        var remaining = shown
        return fresh.filter { meeting in
            if let i = remaining.firstIndex(of: meeting) {
                remaining.remove(at: i)
                return false
            }
            return true
        }
    }

    private static func rangeText(_ range: TimeRange, locale: Locale, calendar: Calendar) -> String {
        var style = Date.IntervalFormatStyle().hour().minute()
        style.locale = locale
        style.calendar = calendar
        style.timeZone = calendar.timeZone
        return (range.start..<range.end).formatted(style)
    }

    private static func timeText(_ date: Date, locale: Locale, calendar: Calendar) -> String {
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        style.locale = locale
        style.calendar = calendar
        style.timeZone = calendar.timeZone
        return date.formatted(style)
    }
}
