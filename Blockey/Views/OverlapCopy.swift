import Foundation

/// The words for a block that overlaps a fixed event, and for an edit that would run past
/// midnight (`docs/ui-spec-timeline-touch.md` 6.6 and 7.4). Foundation only, so the strings are
/// tested; the sheet's notice row and the chip's spoken value both read from here and cannot drift.
enum OverlapCopy {

    /// What a view hands over: just the name and the time, never a `Block`.
    struct Meeting: Equatable {
        var title: String
        var range: TimeRange
    }

    /// `Block.init(event:)` writes "(no title)" for an event with no title, so that string and a
    /// blank one both read as "an event".
    static func name(_ title: String) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || trimmed == "(no title)" ? "an event" : trimmed
    }

    /// The sheet's notice row, or nil when nothing overlaps.
    /// One names the time too; two names both; three or more names the first and counts the rest.
    static func row(_ meetings: [Meeting]) -> String? {
        switch meetings.count {
        case 0:
            return nil
        case 1:
            let m = meetings[0]
            return "Overlaps \(name(m.title)), \(PlanCopy.timeText(m.range.start)) to \(PlanCopy.timeText(m.range.end))."
        case 2:
            return "Overlaps \(name(meetings[0].title)) and \(name(meetings[1].title))."
        default:
            return "Overlaps \(name(meetings[0].title)) and \(meetings.count - 1) more events."
        }
    }

    /// Appended to a block's spoken time: ", overlaps Design review" or ", overlaps Design review
    /// and 1 more". Empty when nothing overlaps.
    static func spokenSuffix(_ meetings: [Meeting]) -> String {
        guard let first = meetings.first else { return "" }
        let rest = meetings.count - 1
        return rest == 0 ? ", overlaps \(name(first.title))" : ", overlaps \(name(first.title)) and \(rest) more"
    }

    static let pastMidnightRow = "Ends after midnight. Choose a shorter length or an earlier start."
    /// The spoken hint on a length chip the sheet has disabled.
    static let pastMidnightChipHint = "Runs past midnight"
}
