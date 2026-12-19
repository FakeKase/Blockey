import Foundation

/// The rules for a manual edit of a block: dragging it, stretching it, or changing its time and
/// length in the sheet. One gate for all of them (`docs/ui-spec-timeline-touch.md` section 7 and
/// the architect addendum R0 to R3), so a drag, a resize and the sheet cannot disagree.
///
/// The policy in one paragraph. A manual edit may overlap a fixed event and is never refused for
/// it (the marker says so instead). A manual edit may not *create* a midnight crossing: one block
/// belongs to one day for Clear, rollover and per-day coverage. A block that already crosses
/// midnight (Calendar.app can make one) is not offered drag or resize, and an unchanged range
/// always saves, so its title and category stay editable. Automatic placement is not governed
/// here; it still never overlaps a fixed event.
///
/// Pure: no SwiftUI, EventKit or SwiftData. Every function takes the `Calendar`, because the
/// owner's Mac is Buddhist and two days a year are not 24 hours long.
enum ManualEdit {

    /// Resize is offered only at this length or longer (E4: shorter blocks have no grabber).
    static let minimumResizableDuration: TimeInterval = 30 * 60

    /// The one ceiling the sheet's chips, stepper and wheel share. Applies to `maxMinutes` only:
    /// a drag or a resize is bounded by the day, not by this.
    static let sheetCeilingMinutes = CustomLength.inboxMaximum

    /// Shortest a resize can leave a block, whatever the snap (a 30 minute snap gives 30).
    static let resizeFloorMinutes = 15

    // MARK: Day

    /// The calendar day that contains `date`: midnight to the next midnight, in real elapsed time,
    /// so a spring-forward day is 23 hours and a fall-back day 25.
    private static func dayRange(containing date: Date, calendar: Calendar) -> TimeRange {
        let start = calendar.startOfDay(for: date)
        if let end = calendar.dateInterval(of: .day, for: date)?.end, end > start {
            return TimeRange(start: start, end: end)
        }
        // A calendar that cannot say: the nearest honest answer is 24 hours.
        return TimeRange(start: start, duration: 86_400)
    }

    /// The calendar day intersected with what the timeline shows. `visible` can start before
    /// midnight (an overnight event stretches it), and a block dragged up into that stretch would
    /// save into yesterday. Nil when the two do not meet, which means "no edit".
    static func dayBounds(day: Date, visible: TimeRange, calendar: Calendar) -> TimeRange? {
        visible.clamped(to: dayRange(containing: day, calendar: calendar))
    }

    /// Whether `range` lies wholly inside the day `day`. A range ending exactly at the next
    /// midnight is inside (half-open), so 23:00 for 60 minutes is allowed. Gates drag and resize:
    /// a block that is not inside the selected day is treated as uneditable by both.
    static func isInsideDay(_ range: TimeRange, day: Date, calendar: Calendar) -> Bool {
        dayRange(containing: day, calendar: calendar).contains(range)
    }

    // MARK: Drag and resize

    /// `original` moved by `translation` seconds, snapped to the grid and then clamped into
    /// `bounds`, keeping its duration. Snap first, then clamp: clamping last is what keeps the
    /// result inside the bounds when the bounds are not on the grid. A block longer than `bounds`
    /// pins to `bounds.start` (it is not draggable in the first place; this just never traps).
    static func snappedMove(original: TimeRange, translation: TimeInterval, snapMinutes: Int,
                            bounds: TimeRange, calendar: Calendar) -> TimeRange {
        let moved = DaySchedule.snap(original.start.addingTimeInterval(translation),
                                     toMinutes: snapMinutes, calendar: calendar)
        let latest = bounds.end.addingTimeInterval(-original.duration)
        let start = Swift.min(Swift.max(moved, bounds.start), Swift.max(bounds.start, latest))
        return TimeRange(start: start, duration: original.duration)
    }

    /// `original` with its end moved by `translation` seconds, snapped, then held between the
    /// floor (`max(snap, 15)` minutes after the start) and `bounds.end`. Never a 480 cap: that is
    /// the sheet's ceiling, and a resize is bounded by the day.
    static func snappedResize(original: TimeRange, translation: TimeInterval, snapMinutes: Int,
                              bounds: TimeRange, calendar: Calendar) -> TimeRange {
        let snapped = DaySchedule.snap(original.end.addingTimeInterval(translation),
                                       toMinutes: snapMinutes, calendar: calendar)
        let floor = original.start.addingTimeInterval(
            TimeInterval(Swift.max(snapMinutes, resizeFloorMinutes) * 60))
        let end = Swift.min(Swift.max(snapped, floor), Swift.max(floor, bounds.end))
        return TimeRange(start: original.start, end: end)
    }

    /// Whether a block this long gets a resize grabber and gesture.
    static func canResize(duration: TimeInterval) -> Bool {
        duration >= minimumResizableDuration
    }

    // MARK: Midnight

    /// Whole minutes from `start` to the next midnight, uncapped and never negative. Elapsed
    /// time, so 00:00 on 2027-03-14 in New York is 1380 and on 2027-11-07 is 1500.
    static func roomToMidnight(start: Date, calendar: Calendar) -> Int {
        let end = dayRange(containing: start, calendar: calendar).end
        return Swift.max(0, Int(end.timeIntervalSince(start) / 60))
    }

    /// The longest length the sheet's chips, stepper and wheel offer from `start`: the room to
    /// midnight, capped at 480 and rounded down to 5. May be 0 (23:58), which means nothing fits.
    static func maxMinutes(start: Date, calendar: Calendar) -> Int {
        let capped = Swift.min(sheetCeilingMinutes, roomToMidnight(start: start, calendar: calendar))
        return capped / CustomLength.step * CustomLength.step
    }

    /// The stepper's range. `5...maxMinutes` traps when `maxMinutes` is under 5 (`5...0` is an
    /// invalid range), so the sheet builds its range here and the notice row and the disabled
    /// Save carry the error instead.
    static func stepperRange(maxMinutes: Int) -> ClosedRange<Int> {
        CustomLength.minimum...Swift.max(CustomLength.minimum, maxMinutes)
    }

    /// Whether saving `proposed` over `original` would *create* a midnight crossing. False when
    /// the range is unchanged (an unchanged range always saves, so a block that already crosses
    /// can still be renamed), and false for a range ending exactly at the next midnight.
    static func crossesMidnightByEdit(original: TimeRange, proposed: TimeRange, calendar: Calendar) -> Bool {
        if isUnchanged(original: original, proposed: proposed) { return false }
        return proposed.end > dayRange(containing: proposed.start, calendar: calendar).end
    }

    /// Whether the sheet's proposed range is the original, at minute resolution. The sheet holds
    /// a whole number of minutes, so a block with stray seconds (22:00 to 00:30:30 from
    /// Calendar.app) would otherwise always read as edited and could not even be renamed.
    static func isUnchanged(original: TimeRange, proposed: TimeRange) -> Bool {
        proposed.start == original.start
            && Int(proposed.duration / 60) == Int(original.duration / 60)
    }

    /// What Save writes: the original range, seconds and all, when the edit did not change it.
    static func rangeToSave(original: TimeRange, proposed: TimeRange) -> TimeRange {
        isUnchanged(original: original, proposed: proposed) ? original : proposed
    }

    /// The range the sheet validates, checks for overlap and saves, from its two controls.
    /// The length control holds whole minutes, but a stored block can carry stray seconds
    /// (Calendar.app). While the length control still reads what the stored duration shows, the
    /// stored duration is kept exactly, so a start-only edit does not drop the seconds, an overlap
    /// with the seconds is seen, and a 30 second block is not turned into an empty range. Once the
    /// length changes it is whole minutes.
    static func effectiveRange(original: TimeRange, start: Date, minutes: Int) -> TimeRange {
        if minutes == Int(original.duration / 60) {
            return TimeRange(start: start, duration: original.duration)
        }
        return TimeRange(start: start, duration: TimeInterval(minutes * 60))
    }

    /// The start of every calendar day `range` touches, in order. Half-open, so a range ending
    /// exactly at midnight does not touch the next day; an empty range belongs to its own day.
    /// The sheet reads blocking events for each of these, because a block that crosses midnight
    /// can be opened from its second day, and a meeting on the first day still overlaps it.
    static func daysCovered(by range: TimeRange, calendar: Calendar) -> [Date] {
        var days: [Date] = []
        var cursor = calendar.startOfDay(for: range.start)
        // No cap: a block is limited elsewhere, and a silent stop would drop a touched day. The
        // loop ends because each step must move strictly forward.
        while true {
            days.append(cursor)
            // Step from a start-of-day value, then re-snap: where a zone skips midnight (Sao Paulo
            // 2018-11-04) the plain step lands on 01:00 or on the day before, and `startOfDay`
            // names the day's real first instant either way.
            guard let stepped = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            let next = calendar.startOfDay(for: stepped)
            guard next > cursor, next < range.end else { break }
            cursor = next
        }
        return days
    }

    /// The blocking events the sheet's overlap notice and the post-save warning both read: the
    /// viewed day's own, then those of every other day `range` covers, without duplicates. One
    /// computation for both, so the notice and the warning cannot disagree. `eventsOn` loads one
    /// day (the view passes the same `CalendarService.contents` path as the timeline) and is not
    /// called for the viewed day, which the caller already holds. `sameEvent` is the identity: a
    /// recurring event shares an identifier across occurrences, so it should compare the range too.
    static func blockingEvents<T>(covering range: TimeRange, viewedDay: Date, viewedEvents: [T],
                                  calendar: Calendar, eventsOn: (Date) -> [T],
                                  range rangeOf: (T) -> TimeRange,
                                  sameEvent: (T, T) -> Bool) -> [T] {
        let viewed = calendar.startOfDay(for: viewedDay)
        var found = viewedEvents
        for day in daysCovered(by: range, calendar: calendar) where day != viewed {
            for event in eventsOn(day) where !found.contains(where: { sameEvent($0, event) }) {
                found.append(event)
            }
        }
        return found
    }

    /// Whether a save of `proposed` over `original` should buzz the overlap warning: the range
    /// changed and now meets a blocking event. Reads the events through `blockingEvents` over the
    /// original's days, the very set the sheet showed, so an overnight repair opened from its
    /// second day still sees a meeting on the first.
    static func savedOverlapWarning<T>(original: TimeRange, proposed: TimeRange, viewedDay: Date,
                                       viewedEvents: [T], calendar: Calendar,
                                       eventsOn: (Date) -> [T], range rangeOf: (T) -> TimeRange,
                                       sameEvent: (T, T) -> Bool) -> Bool {
        guard proposed != original else { return false }
        let events = blockingEvents(covering: original, viewedDay: viewedDay, viewedEvents: viewedEvents,
                                    calendar: calendar, eventsOn: eventsOn, range: rangeOf,
                                    sameEvent: sameEvent)
        return !conflicts(proposed, with: events, range: rangeOf).isEmpty
    }

    // MARK: Resize intent

    /// Whether a touch in the resize zone has moved more up or down than sideways. The drag has an
    /// 8 pt minimum that counts both axes, so a sideways swipe would otherwise reach the resize
    /// and snap an off-grid end. Diagonal counts as vertical (`|dy| >= |dx|`), so a thumb that
    /// drifts while stretching is not refused.
    static func hasVerticalIntent(dx: Double, dy: Double) -> Bool {
        dy != 0 && abs(dy) >= abs(dx)
    }

    // MARK: Overlap

    /// The items that really intersect `proposed`, in start order. Half-open: a block that ends
    /// exactly when a meeting starts does not overlap it. Generic over the item so `Scheduling/`
    /// never learns what a `Block` is; the view passes `blockingFixed` and gets titles back.
    static func conflicts<T>(_ proposed: TimeRange, with items: [T], range: (T) -> TimeRange) -> [T] {
        guard !proposed.isEmpty else { return [] }
        return items
            // A zero-length item (a reminder-like event) takes no time, so it is not an overlap.
            // `TimeRange.overlaps` alone would call a point inside the proposal a conflict.
            .filter { !range($0).isEmpty && range($0).overlaps(proposed) }
            .sorted { range($0).start < range($1).start }
    }

    // MARK: Accessibility nudge

    /// The step the VoiceOver rotor takes. Fixed, not the drag snap: a user who cannot see the grid
    /// needs the same step every time, and exact arithmetic keeps stray seconds.
    static let nudgeMinutes = 15

    /// One rotor action on a block (`docs/ui-spec-timeline-accessibility.md` section 5).
    ///
    /// Unlike a drag, which clamps because a finger sees the result as it goes, a nudge refuses:
    /// at 00:10 "earlier" is not a half step to 00:00. Bound is the calendar day, not what the
    /// timeline happens to show, because a VoiceOver user cannot perceive `visible`. It never
    /// looks at meetings: overlapping one is allowed and spoken afterwards.
    static func nudge(_ nudge: AccessibilityNudge, original: TimeRange, calendar: Calendar) -> NudgeOutcome {
        let day = dayRange(containing: original.start, calendar: calendar)
        let step = TimeInterval(nudgeMinutes * 60)
        switch nudge {
        case .earlier:
            let moved = TimeRange(start: original.start.addingTimeInterval(-step),
                                  end: original.end.addingTimeInterval(-step))
            return moved.start < day.start ? .refused(.startsBeforeMidnight) : .changed(moved)
        case .later:
            let moved = TimeRange(start: original.start.addingTimeInterval(step),
                                  end: original.end.addingTimeInterval(step))
            return moved.end > day.end ? .refused(.endsAfterMidnight) : .changed(moved)
        case .longer:
            let longer = TimeRange(start: original.start, end: original.end.addingTimeInterval(step))
            // Midnight is checked first, so a block with no room left hears that and not the ceiling.
            if longer.end > day.end { return .refused(.endsAfterMidnight) }
            if longer.duration > TimeInterval(sheetCeilingMinutes * 60) { return .refused(.tooLong) }
            return .changed(longer)
        case .shorter:
            let shorter = TimeRange(start: original.start, end: original.end.addingTimeInterval(-step))
            let floor = TimeInterval(resizeFloorMinutes * 60)
            return shorter.duration < floor ? .refused(.tooShort) : .changed(shorter)
        }
    }
}

enum AccessibilityNudge: CaseIterable, Equatable {
    case earlier, later, longer, shorter
}

enum NudgeRefusal: Equatable {
    case startsBeforeMidnight, endsAfterMidnight, tooLong, tooShort
}

enum NudgeOutcome: Equatable {
    case changed(TimeRange)
    case refused(NudgeRefusal)
}
