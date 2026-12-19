import Foundation

/// Where a block added from the New block page may start and how long it may be
/// (`docs/ui-spec-new-block.md` 4.2, with the owner's answer to Q1).
///
/// The rule is the one drag and the block sheet already use: the whole range lies inside the
/// calendar day (`ManualEdit.isInsideDay`) and the length is within `ManualEdit.maxMinutes`.
/// Not the planning window, and not "before now". A manual add may also overlap a fixed event;
/// only *automatic* placement (the default start, stamping, fill-day) must never.
///
/// Pure: no SwiftUI, EventKit or SwiftData. `Calendar` is always a parameter.
enum NewBlockRange {

    /// The pickers move in 5 minute steps whatever the snap setting is.
    static let step = CustomLength.step

    /// The minutes the start wheel's second column shows.
    static let minuteValues = Array(stride(from: 0, to: 60, by: step))

    enum Verdict: Equatable {
        case ok
        /// The range is not wholly inside the day. Also the answer for a block that would cross
        /// midnight: see `validate`.
        case leavesDay
        /// Shorter than a minute, or longer than `ManualEdit.maxMinutes` from that start.
        case lengthOutOfRange(maxMinutes: Int)
    }

    // MARK: Start

    /// The first legal start on `day`: midnight. Anywhere in the day is allowed (Q1).
    static func earliestStart(day: Date, calendar: Calendar) -> Date {
        calendar.startOfDay(for: day)
    }

    /// The last start on the 5 minute grid from which `minutes` still ends by the next midnight.
    /// Worked in elapsed minutes (`ManualEdit.roomToMidnight`), so a 23 or 25 hour day is right.
    static func latestStart(minutes: Int, day: Date, calendar: Calendar) -> Date {
        let first = earliestStart(day: day, calendar: calendar)
        let dayMinutes = ManualEdit.roomToMidnight(start: first, calendar: calendar)
        let latest = Swift.max(0, dayMinutes - Swift.max(0, minutes))
        return first.addingTimeInterval(TimeInterval(latest / step * step * 60))
    }

    /// `start` snapped to the 5 minute grid and held to `[earliest, latest]` for `minutes`.
    static func clampStart(_ start: Date, minutes: Int, day: Date, calendar: Calendar) -> Date {
        let earliest = earliestStart(day: day, calendar: calendar)
        let latest = Swift.max(earliest, latestStart(minutes: minutes, day: day, calendar: calendar))
        let snapped = DaySchedule.snap(start, toMinutes: step, calendar: calendar)
        return Swift.min(Swift.max(snapped, earliest), latest)
    }

    /// Every start the wheel can offer for `minutes`, ascending.
    static func startOptions(minutes: Int, day: Date, calendar: Calendar) -> [Date] {
        let first = earliestStart(day: day, calendar: calendar)
        let last = latestStart(minutes: minutes, day: day, calendar: calendar)
        let count = Int(last.timeIntervalSince(first) / 60) / step
        return (0...count).map { first.addingTimeInterval(TimeInterval($0 * step * 60)) }
    }

    // MARK: Length

    /// The longest length from `start`: `ManualEdit.maxMinutes`, 0 from 23:56 on.
    static func maxMinutes(start: Date, calendar: Calendar) -> Int {
        ManualEdit.maxMinutes(start: start, calendar: calendar)
    }

    /// `minutes` held to the room from `start`, never under 5. The floor repairs the empty
    /// `5...0` range; `validate` is what refuses a block with no room.
    static func clampMinutes(_ minutes: Int, start: Date, calendar: Calendar) -> Int {
        let range = ManualEdit.stepperRange(maxMinutes: maxMinutes(start: start, calendar: calendar))
        return Swift.min(Swift.max(minutes, range.lowerBound), range.upperBound)
    }

    // MARK: Opening

    /// Where the page opens. `requestStart` and `requestRoom` come from `DaySchedule.firstFreeSlot`
    /// or `resolveTap`, which can return an off-grid start (a meeting at 14:07 gives 13:52). The
    /// wheel cannot show 13:52, so the start rounds *up* to the next 5 and the room shrinks by
    /// the same amount: never earlier (that could land on the previous meeting), and the default
    /// length is fitted to what is left, so it never opens in a clash.
    /// `presets` is `ComposerDraft.presetDurations`, passed in so `Scheduling/` stays clear of
    /// the composer.
    static func opening(requestStart: Date, requestRoom: TimeInterval, presets: [Int],
                        calendar: Calendar) -> (start: Date, minutes: Int) {
        let start = DaySchedule.snap(requestStart, toMinutes: step, calendar: calendar, rounding: .up)
        let room = requestRoom - start.timeIntervalSince(requestStart)
        let fits = DaySchedule.availableMinutes(room: room) / step * step
        // 30, or the longest preset that fits. With 10 free no preset does, so the room itself
        // (spec 3.1 says 5 here, which would waste half the gap; the test pins 10).
        let preferred = DaySchedule.defaultMinutes(presets: presets,
                                                   availableMinutes: fits) ?? fits
        let wanted = Swift.max(CustomLength.minimum, preferred)
        return (start, clampMinutes(wanted, start: start, calendar: calendar))
    }

    // MARK: Gate

    /// The one gate for a block the page writes. Deliberately **not**
    /// `ManualEdit.crossesMidnightByEdit`: a new block has no original, and passing the proposed
    /// range as its own original reads as "unchanged" and returns false every time, so it would
    /// never refuse a block that crosses midnight.
    static func validate(_ range: TimeRange, day: Date, calendar: Calendar) -> Verdict {
        guard ManualEdit.isInsideDay(range, day: day, calendar: calendar) else { return .leavesDay }
        let ceiling = maxMinutes(start: range.start, calendar: calendar)
        guard range.duration >= 60, range.duration <= TimeInterval(ceiling * 60) else {
            return .lengthOutOfRange(maxMinutes: ceiling)
        }
        return .ok
    }
}
