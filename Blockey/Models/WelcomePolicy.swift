import Foundation

/// Whether the welcome slides show. Pure and Foundation-only so a test pins every case.
///
/// The signal is the authorization status plus a one-time flag, and deliberately NOT
/// `hasSeededStarterTemplates`: ADR 009 moves seeding before the first frame, so that flag is set
/// on every fresh install and using it would hide the slides from exactly the people they are for
/// (docs/ui-spec-onboarding.md 5.2). Every existing user has already answered the calendar
/// prompt, so "access is no longer undetermined" excludes them with no migration.
enum WelcomePolicy {
    static func shouldShow(hasSeenWelcome: Bool, access: CalendarService.Access) -> Bool {
        !hasSeenWelcome && access == .undetermined
    }
}

/// Every string on the welcome slides, in one place so a translation pass touches one file.
/// English now; short on purpose (no puns, no idioms) because Thai runs longer.
enum WelcomeCopy {
    struct Page: Equatable {
        let headline: String
        let body: String
    }

    static let pages: [Page] = [
        Page(headline: "Plan your day in blocks",
             body: "A block is time you plan for one task."),
        Page(headline: "Meetings stay fixed",
             body: "Blockey finds the free time around them."),
        Page(headline: "Reuse a day you like",
             body: "A template is a saved set of blocks. Add it to any day."),
        // A paraphrase of the Info.plist calendar usage string. It promises nothing that string
        // does not (no privacy claim). Re-read it if that string changes.
        Page(headline: "Connect your calendar",
             body: "Blockey reads your meetings and saves your blocks to its own calendar."),
    ]

    /// The replay shows the first three pages only: the fourth asks for something already decided.
    static let replayPageCount = 3

    /// The spec text says 4 words and 60 characters, but its own approved copy runs to 5 words
    /// ("Plan your day in blocks") and 70 characters (slide 4). The limits are set to the copy the
    /// owner reviewed, so a future edit cannot grow past it; tighten them if the owner shortens it.
    static let limits = (headlineWords: 5, bodyCharacters: 70)

    static let skip = "Skip"
    static let skipHintFirstRun = "Goes to the last page"
    static let skipHintReplay = "Closes the welcome slides"
    static let next = "Continue"
    static let nextHint = "Shows the next page"
    static let allow = "Allow calendar access"
    static let allowHint = "Opens the calendar permission request"
    static let requesting = "Requesting\u{2026}"
    static let done = "Done"

    static func position(_ page: Int, of count: Int) -> String { "Page \(page) of \(count)" }

    /// Every string above, for the length and punctuation tests.
    static var allStrings: [String] {
        pages.flatMap { [$0.headline, $0.body] }
            + [skip, skipHintFirstRun, skipHintReplay, next, nextHint, allow, allowHint, requesting,
               done, position(1, of: 4)]
    }
}
