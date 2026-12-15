import Foundation

/// Which top-level screen the app shows, decided from calendar access and the one-time welcome
/// flag. Pure and
/// Foundation-only (the `TodayFirstRules.swift` pattern) so a test pins it without SwiftUI.
/// `.welcome` is the first-run slides (E10, ADR 009 decision 5); `.asking` is what remains once
/// they have been seen but access is still undetermined (the app was killed over the alert).
enum RootScreen: Equatable {
    case today
    /// First run: the welcome slides, which end at the calendar request.
    case welcome
    /// Access has not been asked yet and the slides were already seen.
    case asking
    case blocked(BlockedReason)

    enum BlockedReason: Equatable { case denied, restricted, writeOnly }

    static func screen(for access: CalendarService.Access, hasSeenWelcome: Bool) -> RootScreen {
        switch access {
        case .granted:      return .today
        case .undetermined:
            return WelcomePolicy.shouldShow(hasSeenWelcome: hasSeenWelcome, access: access) ? .welcome : .asking
        case .denied:       return .blocked(.denied)
        case .restricted:   return .blocked(.restricted)
        case .writeOnly:    return .blocked(.writeOnly)
        }
    }
}
