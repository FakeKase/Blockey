import Foundation

/// The words on the blocked-access screens and the setup alert, in one file so a translation
/// pass or an owner rewrite touches one place (ADR 009 decision 1). Foundation only, like
/// `PlanCopy`. Row and option names in Settings are a device check (D2); the copy names only the
/// steps after the landing page, so it does not depend on where iOS files the app list.
enum PermissionCopy {

    struct Screen: Equatable {
        let title: String
        let message: String
        /// Nil when the user cannot change the setting themselves, so a button would be a dead end.
        let buttonTitle: String?
    }

    static let openSettings = "Open Settings"

    static func screen(for reason: RootScreen.BlockedReason) -> Screen {
        switch reason {
        case .denied:
            return Screen(
                title: "Calendar access is off",
                message: "Blockey plans your day around the meetings already in your calendar, so it needs to read it. Open Settings, tap Calendars, then choose Full Access.",
                buttonTitle: openSettings)
        case .writeOnly:
            // Owner question 1: Blockey saves nothing under Add Only, so it cannot promise blocks.
            return Screen(
                title: "Blockey needs Full Access",
                message: "Blockey has Add Only access, which lets it add events but not read any. So it cannot see your meetings or the blocks it adds, and it cannot plan your day. Open Settings, tap Calendars, then choose Full Access.",
                buttonTitle: openSettings)
        case .restricted:
            return Screen(
                title: "Calendar access is restricted",
                message: "Calendar access is restricted on this iPhone, for example by Screen Time or a managed profile. If you set that up yourself, check Content & Privacy Restrictions in Screen Time. Otherwise ask whoever manages this iPhone. Then come back to Blockey.",
                buttonTitle: nil)
        }
    }

    /// The alert for `CalendarService.SetupProblem.noCalendarAvailable`. The message repeats
    /// `CalendarService.Failure.noCalendarAvailable`'s text (accurate), because `Planning/` does
    /// not reach into `Calendar/`; `PermissionCopyTests` pins that the two match.
    static let noCalendarAlertTitle = "No calendar account found"
    static let noCalendarAlertMessage =
        "Blockey needs a calendar account to save your blocks. Turn on iCloud or another calendar account in the iPhone\u{2019}s Settings app, then reopen Blockey."
    static let alertDismiss = "OK"

    /// Empty-state wording for `CalendarAvailability` (owner question 4 for `.allHidden`).
    static func availabilityMessage(for availability: CalendarAvailability) -> String? {
        switch availability {
        case .ready:
            return nil
        case .noCalendars:
            return "This iPhone has no calendars yet, so there are no meetings to plan around. Blocks still work. To bring meetings in, add a calendar account in the iPhone\u{2019}s Settings app."
        case .allHidden:
            return "All your calendars are hidden in Blockey, so it is not planning around your meetings. Show one in Blockey\u{2019}s Settings."
        }
    }

    /// Today's message when the planning window cannot be used (owner question 2). The notice is a
    /// button that opens Blockey's Settings, so the copy does not spell out the fix.
    static let invalidWindow = "Your day ends before it starts, so Blockey cannot find free time. Days that run past midnight are not supported yet."
}
