import Foundation
import EventKit

/// Whether Today has any calendar to plan around (ADR 009 decision 4). The rule is pure, so it is
/// tested without an event store.
enum CalendarAvailability: Equatable {
    /// At least one visible calendar, or none that can be judged yet.
    case ready
    /// The phone has no event calendar besides Blockey's own. The fix is in iOS Settings.
    case noCalendars
    /// Calendars exist but every one is hidden in Blockey's Settings. The fix is Blockey's Settings.
    case allHidden

    /// `calendarIDs` must already exclude Blockey's own calendar, so that a Blockey calendar that
    /// exists does not mask the empty states.
    static func resolve(calendarIDs: [String], hidden: Set<String>) -> CalendarAvailability {
        if calendarIDs.isEmpty { return .noCalendars }
        return calendarIDs.allSatisfy(hidden.contains) ? .allHidden : .ready
    }
}

extension CalendarService.Access {
    /// The one mapping from EventKit's status to Blockey's. `.writeOnly` is its own case because
    /// the copy and the fix differ from a denial. Anything unknown (including the deprecated
    /// `.authorized`) reads as undetermined, which asks again rather than blocking.
    static func from(_ status: EKAuthorizationStatus) -> CalendarService.Access {
        switch status {
        case .fullAccess:    return .granted
        case .writeOnly:     return .writeOnly
        case .denied:        return .denied
        case .restricted:    return .restricted
        case .notDetermined: return .undetermined
        @unknown default:    return .undetermined
        }
    }
}
