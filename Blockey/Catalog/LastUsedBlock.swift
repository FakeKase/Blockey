import Foundation

/// "Same as last": the category and length of the block you most recently made, offered as one
/// suggestion chip in the New block sheet. Pure and Foundation-only; the history comes from
/// `CalendarService.blockHistory` already ordered newest first. See the Today-first UI spec, 1.5.
///
/// Derived from calendar history rather than stored in a setting, so it needs no backup field
/// and survives the weekly reinstall, like the schedule itself.
enum LastUsedBlock {

    /// What the chip restores.
    struct Choice: Equatable, Sendable {
        let categorySlug: String
        let minutes: Int
    }

    /// The first sample that has a category. A sample with no slug is a block whose token was
    /// stripped in Calendar.app (or a tokenless event): it says nothing about a category, so it
    /// is skipped rather than ending the search. A blank or invisible-only slug counts as none.
    ///
    /// "Last" is the most recently *started* block, because that is the order `BlockHistory`
    /// returns, not the most recently created one.
    static func choice(in history: [TitleSample]) -> Choice? {
        for sample in history {
            guard let slug = sample.categorySlug, CategorySlug.hasContent(slug),
                  sample.minutes > 0 else { continue }
            return Choice(categorySlug: slug, minutes: sample.minutes)
        }
        return nil
    }

    /// Whether the chip is worth drawing next to the title suggestions.
    ///
    /// Hidden when the top title suggestion already restores the same category and length: the
    /// per-title history covers that case and a second chip saying the same thing is noise. A
    /// suggestion with no slug (unknown or archived, see `TitleSuggestion`) restores no category,
    /// so it does not cover the choice and the chip stays.
    static func isShown(_ choice: Choice?, topSuggestion: TitleSuggestion?) -> Bool {
        guard let choice else { return false }
        guard let top = topSuggestion else { return true }
        return !(top.categorySlug == choice.categorySlug && top.minutes == choice.minutes)
    }
}
