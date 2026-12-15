import Foundation

/// Pure day-planning arithmetic: what is busy, what is free, and where a block
/// can land.
///
/// Deliberately contains no EventKit, no SwiftUI and no persistence. Every
/// scheduling rule in the app lives here so it can be unit-tested directly,
/// without a calendar store or a running app.
enum DaySchedule {

    /// Collapses overlapping and touching ranges into a minimal sorted set.
    ///
    /// Touching ranges are merged (unlike `overlaps`, which treats them as
    /// distinct): for the purpose of finding free time, 9–10 and 10–11 are one
    /// solid block of busy from 9 to 11, with no usable gap between them.
    static func merge(_ ranges: [TimeRange]) -> [TimeRange] {
        let sorted = ranges.filter { !$0.isEmpty }.sorted { $0.start < $1.start }
        guard var current = sorted.first else { return [] }

        var merged: [TimeRange] = []
        for range in sorted.dropFirst() {
            if range.start <= current.end {
                current = TimeRange(start: current.start,
                                    end: Swift.max(current.end, range.end))
            } else {
                merged.append(current)
                current = range
            }
        }
        merged.append(current)
        return merged
    }

    /// Free space inside `window`, given everything in `busy`.
    ///
    /// Busy ranges may overlap, nest, or extend past the window — all are
    /// handled. Gaps shorter than `minimumDuration` are discarded: a
    /// four-minute sliver between meetings is not a planning slot.
    static func gaps(busy: [TimeRange],
                     within window: TimeRange,
                     minimumDuration: TimeInterval = 0) -> [TimeRange] {
        guard !window.isEmpty else { return [] }
        let blocked = merge(busy.compactMap { $0.clamped(to: window) })

        var free: [TimeRange] = []
        var cursor = window.start
        for range in blocked {
            if cursor < range.start {
                free.append(TimeRange(start: cursor, end: range.start))
            }
            cursor = Swift.max(cursor, range.end)
        }
        if cursor < window.end {
            free.append(TimeRange(start: cursor, end: window.end))
        }
        return free.filter { !$0.isEmpty && $0.duration >= minimumDuration }
    }

    /// The earliest slot of length `duration` among `gaps`.
    ///
    /// `notBefore` trims candidate gaps, which is what stops "fill my day" from
    /// scheduling work into hours that have already passed.
    static func firstFit(duration: TimeInterval,
                         in gaps: [TimeRange],
                         notBefore: Date? = nil) -> TimeRange? {
        guard duration > 0 else { return nil }
        for gap in gaps {
            var usable = gap
            if let notBefore, notBefore > gap.start {
                guard let trimmed = gap.clamped(to: TimeRange(start: notBefore, end: gap.end)) else { continue }
                usable = trimmed
            }
            if usable.duration >= duration {
                return TimeRange(start: usable.start, duration: duration)
            }
        }
        return nil
    }

    /// Rounds `date` onto a `minutes`-wide grid anchored at the start of its day.
    ///
    /// Anchoring at midnight rather than the epoch keeps the grid aligned to
    /// wall-clock time across time zones and DST shifts.
    static func snap(_ date: Date,
                     toMinutes minutes: Int,
                     calendar: Calendar = .current,
                     rounding: FloatingPointRoundingRule = .toNearestOrAwayFromZero) -> Date {
        guard minutes > 0 else { return date }
        let step = TimeInterval(minutes * 60)
        let anchor = calendar.startOfDay(for: date)
        let offset = date.timeIntervalSince(anchor)
        return anchor.addingTimeInterval((offset / step).rounded(rounding) * step)
    }

    /// A wall-clock time on a given day.
    ///
    /// `startOfDay + minutes * 60` is wrong on the two days a year that are not
    /// 24 hours long. On a spring-forward day it lands an hour late, on a
    /// fall-back day an hour early — which would shift the planning window and
    /// every block a template stamps, while still reporting them as placed at
    /// their intended time.
    static func timeOfDay(_ minuteOfDay: Int,
                          on date: Date,
                          calendar: Calendar = .current) -> Date {
        let midnight = calendar.startOfDay(for: date)
        let hour = minuteOfDay / 60
        let minute = minuteOfDay % 60
        if (0..<24).contains(hour),
           let exact = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: midnight) {
            return exact
        }
        // A minute-of-day at or past 24:00 has no wall-clock equivalent that day. Count whole
        // days with the calendar, so 24:00 is the next midnight even on a 23 or 25 hour day
        // (elapsed time from midnight would land an hour off). The remainder is wall-clock.
        let extraDays = minuteOfDay / 1440
        let rest = minuteOfDay % 1440
        if minuteOfDay >= 1440,
           let later = calendar.date(byAdding: .day, value: extraDays, to: midnight),
           let exact = calendar.date(bySettingHour: rest / 60, minute: rest % 60, second: 0, of: later) {
            return exact
        }
        return midnight.addingTimeInterval(TimeInterval(minuteOfDay * 60))
    }

    /// Why a planning window cannot be used.
    enum WindowProblem: Equatable, Sendable {
        /// The end is at or before the start (an overnight window such as 22:00 to 02:00 lands
        /// here: windows that cross midnight are unsupported).
        case endNotAfterStart
        /// A minute outside 0...1440.
        case outOfRange
    }

    /// Nil when 0 <= start < end <= 1440. The one rule for a valid planning window, shared by
    /// Settings, Today and Backup restore.
    ///
    /// It reports validity rather than a corrected window, so Today can say what is wrong.
    /// `window(for:)` is unchanged: an inverted pair still becomes an empty range through the
    /// `TimeRange` clamp, so every planning path refuses safely. Range is checked first, so a
    /// pair that is both out of range and inverted reports `.outOfRange`.
    static func windowProblem(startMinute: Int, endMinute: Int) -> WindowProblem? {
        guard (0...1440).contains(startMinute), (0...1440).contains(endMinute) else { return .outOfRange }
        return startMinute < endMinute ? nil : .endNotAfterStart
    }

    /// The stored "Day ends" as the planner should read it. Before E8 the picker stored 12:00 AM as
    /// 0, which reads as an end before the start and empties the window. A stored 0 can only have
    /// meant midnight (no window ends at the very start of the day), so it is read as 1440. The
    /// stored value is not rewritten; every reader goes through this.
    static func effectiveEndMinute(stored: Int) -> Int { stored == 0 ? 1440 : stored }

    /// The planning window for `date`, expressed as minutes from midnight.
    static func window(for date: Date,
                       startMinute: Int,
                       endMinute: Int,
                       calendar: Calendar = .current) -> TimeRange {
        TimeRange(start: timeOfDay(startMinute, on: date, calendar: calendar),
                  end: timeOfDay(endMinute, on: date, calendar: calendar))
    }

    // MARK: Plannable window

    /// The part of `window` that planning may still use, for the day `selectedDate` as seen from
    /// `now`.
    ///
    /// - Today: from now (never earlier) to the end of the window. Counting this morning's
    ///   elapsed hours as free, or offering them as slots, is wrong by lunchtime. Once now is
    ///   past the end of the window the result is empty, not backwards.
    /// - A future day: the whole window, unchanged.
    /// - A day that has fully passed: an **empty** window, at the window's start. Empty rather
    ///   than nil so every caller that already feeds a window to `gaps` just finds no gaps, and
    ///   Fill day, Place and the free-time tap all refuse a past day without a special case.
    ///
    /// "Day" is the calendar day of `now`, not the view's real-clock `isToday`; the demo pins
    /// `now` to a time on the real today, so the two agree everywhere the app runs.
    static func plannableWindow(window: TimeRange,
                                selectedDate: Date,
                                now: Date,
                                calendar: Calendar = .current) -> TimeRange {
        if isPastDay(selectedDate, now: now, calendar: calendar) {
            return TimeRange(start: window.start, end: window.start)
        }
        guard calendar.startOfDay(for: selectedDate) == calendar.startOfDay(for: now) else { return window }
        return TimeRange(start: Swift.max(window.start, now), end: window.end)
    }

    /// Whether `selectedDate` is a calendar day before the day `now` falls on. The one test for
    /// "this day has passed": `plannableWindow` is built on it, and so is the stamping guard.
    ///
    /// It is a separate question from an empty `plannableWindow`, which today also becomes once
    /// now is past the end of the window. That day is still open for stamping (the rows go to
    /// the inbox), where a past day takes nothing.
    static func isPastDay(_ selectedDate: Date, now: Date, calendar: Calendar = .current) -> Bool {
        calendar.startOfDay(for: selectedDate) < calendar.startOfDay(for: now)
    }

    // MARK: Tapping free time

    /// Why a tap on the timeline did not become a block.
    enum TapRejection: Equatable, Sendable {
        /// The tap landed on a meeting or one of your own blocks. The caller says nothing.
        case busy
        /// The free gap under the tap is shorter than the minimum block.
        case tooShort
        /// The tap is before now (today), or the day has passed.
        case passed
        /// The tap is outside the planning window (Settings, "Day starts" and "Day ends").
        case outsideHours
    }

    /// Where a tap on the timeline puts a new block.
    enum TapResolution: Equatable, Sendable {
        /// `start` is where the block begins. `room` is the time from `start` to the end of the
        /// gap, never less than the minimum duration: the longest block that fits there.
        case slot(start: Date, room: TimeInterval)
        case rejected(TapRejection)
    }

    /// The shortest block the app creates by tapping. Matches the summary line's "free" and the
    /// shortest length chip.
    static let minimumTapDuration: TimeInterval = 15 * 60

    /// Turns a tapped time into a start, or says why not.
    ///
    /// Snap first, then clamp into the gap, the same order `TimelineCanvas.gapLayer` uses.
    /// Clamping last is what keeps the block inside the gap: a gap that starts at 10:50 would
    /// otherwise snap back to 10:45 and overlap the meeting that just ended. So fixed events win
    /// by construction: the returned start and `start + minimumDuration` both lie inside a gap,
    /// and gaps are what is left after `busy`.
    ///
    /// The gap is chosen by the *raw* tap, not the snapped time, because that is the area the
    /// finger actually landed on.
    ///
    /// - Parameters:
    ///   - window: the full planning window of the day. Decides `outsideHours`.
    ///   - plannableWindow: see `plannableWindow(window:selectedDate:now:calendar:)`. Decides
    ///     `passed`, and bounds the gaps.
    static func resolveTap(at tapped: Date,
                           busy: [TimeRange],
                           window: TimeRange,
                           plannableWindow: TimeRange,
                           snapMinutes: Int,
                           minimumDuration: TimeInterval = minimumTapDuration,
                           calendar: Calendar = .current) -> TapResolution {
        guard window.contains(tapped) else { return .rejected(.outsideHours) }
        // An empty plannable window is a past day, or today after the window closed.
        guard !plannableWindow.isEmpty, tapped >= plannableWindow.start else { return .rejected(.passed) }

        let free = gaps(busy: busy, within: plannableWindow)
        guard let gap = free.first(where: { $0.contains(tapped) }) else { return .rejected(.busy) }
        guard gap.duration >= minimumDuration else { return .rejected(.tooShort) }

        let snapped = snap(tapped, toMinutes: snapMinutes, calendar: calendar)
        let latestStart = gap.end.addingTimeInterval(-minimumDuration)
        let start = Swift.min(Swift.max(snapped, gap.start), Swift.max(gap.start, latestStart))
        return .slot(start: start, room: gap.end.timeIntervalSince(start))
    }

    /// The first place a block of at least `minimumDuration` fits in `plannableWindow`, for the
    /// "Add a block" button. Same snap-then-clamp as a tap, so it cannot overlap a meeting.
    ///
    /// The gap start is snapped *up*: rounding to nearest could move it earlier, which the clamp
    /// would then have to repair, and rounding up reads as "the next quarter hour". Nil when no
    /// gap is long enough; the caller disables the button and never invents a time.
    static func firstFreeSlot(busy: [TimeRange],
                              plannableWindow: TimeRange,
                              snapMinutes: Int,
                              minimumDuration: TimeInterval = minimumTapDuration,
                              calendar: Calendar = .current) -> (start: Date, room: TimeInterval)? {
        let free = gaps(busy: busy, within: plannableWindow, minimumDuration: minimumDuration)
        guard let gap = free.first else { return nil }
        let snapped = snap(gap.start, toMinutes: snapMinutes, calendar: calendar, rounding: .up)
        let latestStart = gap.end.addingTimeInterval(-minimumDuration)
        let start = Swift.min(Swift.max(snapped, gap.start), Swift.max(gap.start, latestStart))
        return (start, gap.end.timeIntervalSince(start))
    }

    // MARK: Fitting a length

    /// A wanted length (a chip, or a suggestion's remembered one) limited to the free minutes.
    /// Never more than `availableMinutes`, never negative.
    static func fitMinutes(_ wanted: Int, availableMinutes: Int) -> Int {
        Swift.max(0, Swift.min(wanted, availableMinutes))
    }

    /// Whole minutes in `room`. Rounded down: a block must not claim a minute that is not free.
    static func availableMinutes(room: TimeInterval) -> Int {
        Int((Swift.max(0, room) / 60).rounded(.down))
    }

    /// The length a fresh sheet starts on: `preferred` if it fits, else the longest preset that
    /// does. Nil when not even the shortest preset fits.
    static func defaultMinutes(preferred: Int = 30,
                               presets: [Int],
                               availableMinutes: Int) -> Int? {
        if preferred <= availableMinutes { return preferred }
        return presets.filter { $0 <= availableMinutes }.max()
    }
}
