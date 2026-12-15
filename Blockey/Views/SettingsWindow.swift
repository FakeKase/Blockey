import Foundation

/// How the Settings "Day ends" picker maps to the stored minute (ADR 009 decision 2, owner
/// question 2). Pure, so a test pins it without a `DatePicker`.
///
/// A time picker cannot say "24:00": midnight comes back as hour 0, minute 0. Stored as 0 that
/// makes the window end before it starts, which silently empties the planning window. So an end
/// of 00:00 is stored as 1440, which `DaySchedule.timeOfDay` already supports. A window that
/// crosses midnight (22:00 to 02:00) stays unsupported and is reported by `windowProblem`.
enum SettingsWindow {

    /// The value to store for "Day ends" when the picker reports `hour:minute`.
    static func storedEndMinute(hour: Int, minute: Int) -> Int {
        let minuteOfDay = hour * 60 + minute
        return minuteOfDay == 0 ? 1440 : minuteOfDay
    }

    /// The inverse, for display: the minute of the day the picker should show for a stored end.
    /// 1440 shows as 00:00 (0). Anything else out of range wraps, and `windowProblem` flags it.
    static func displayedMinute(forStoredEnd stored: Int) -> Int {
        let effective = DaySchedule.effectiveEndMinute(stored: stored)
        return ((effective % 1440) + 1440) % 1440
    }

    /// The footer shown when `DaySchedule.windowProblem` is non-nil. Its own copy rather than
    /// Today's, because Settings is where it is fixed.
    static let warning = "Day ends must be later than Day starts. Until then, Blockey cannot find free time. Days that run past midnight are not supported yet."
}
