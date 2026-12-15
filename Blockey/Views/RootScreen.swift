import Foundation

/// Which top-level screen the app shows, decided from calendar access alone. Pure and
/// Foundation-only (the `TodayFirstRules.swift` pattern) so a test pins it without SwiftUI.
/// E10 adds `.welcome` and a `hasSeenWelcome` input to `screen(for:)` (ADR 009 decision 5).
enum RootScreen: Equatable {
    case today
    /// Access has not been asked yet.
    case asking
    case blocked(BlockedReason)

    enum BlockedReason: Equatable { case denied, restricted, writeOnly }

    static func screen(for access: CalendarService.Access) -> RootScreen {
        switch access {
        case .granted:      return .today
        case .undetermined: return .asking
        case .denied:       return .blocked(.denied)
        case .restricted:   return .blocked(.restricted)
        case .writeOnly:    return .blocked(.writeOnly)
        }
    }
}
