import Foundation

/// What the inbox button in Today's toolbar shows and says (Today-first spec 2.1). Pure, so the
/// singular and the 99 cap are tested instead of eyeballed. Replaces the old bar pill's label,
/// which read "Inbox, 1 tasks".
///
/// The number is the owner's only cue that the inbox still has something in it, and in the
/// week-long trial the badge is how "never opened it" is judged (spec 8, decision 6). So the
/// count must be visible, and the state must not rest on colour: the symbol differs too.
enum InboxBadge {
    /// Above this the badge reads `99+`.
    static let cap = 99

    static let hint = "Opens your saved tasks"

    static func symbol(count: Int) -> String { count > 0 ? "tray.full" : "tray" }

    /// Nil when empty: no number beside the symbol.
    static func countText(_ count: Int) -> String? {
        if count <= 0 { return nil }
        return count > cap ? "\(cap)+" : "\(count)"
    }

    static func accessibilityLabel(count: Int) -> String {
        switch count {
        case ...0: "To do, empty"
        case 1: "To do, 1 task"
        case 2...cap: "To do, \(count) tasks"
        default: "To do, more than \(cap) tasks"
        }
    }
}
