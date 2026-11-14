import Testing
import Foundation
@testable import Blockey

@Suite("Same as last: the last used category and length")
struct LastUsedBlockTests {

    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func sample(_ title: String = "Gym", _ minutes: Int = 60, slug: String?, hoursAgo: Double = 1) -> TitleSample {
        TitleSample(title: title, minutes: minutes, categorySlug: slug, date: now.addingTimeInterval(-hoursAgo * 3600))
    }

    @Test("The newest sample with a category wins; the list is already newest first")
    func firstWithCategory() {
        let history = [sample("A", 45, slug: "deep"), sample("B", 90, slug: "move", hoursAgo: 5)]
        #expect(LastUsedBlock.choice(in: history) == LastUsedBlock.Choice(categorySlug: "deep", minutes: 45))
    }

    @Test("Samples with no category are skipped, not treated as the end of the search")
    func skipsTokenless() {
        let history = [sample("Stripped", 20, slug: nil),
                       sample("Blank", 25, slug: "  "),
                       sample("Real", 60, slug: "move", hoursAgo: 9)]
        #expect(LastUsedBlock.choice(in: history) == LastUsedBlock.Choice(categorySlug: "move", minutes: 60))
    }

    @Test("A category made only of invisible characters counts as none")
    func invisibleSlug() {
        #expect(LastUsedBlock.choice(in: [sample(slug: "\u{200B}")]) == nil)
    }

    @Test("No history, or no sample with a category, gives nothing")
    func nothing() {
        #expect(LastUsedBlock.choice(in: []) == nil)
        #expect(LastUsedBlock.choice(in: [sample(slug: nil), sample(slug: nil)]) == nil)
    }

    @Test("Custom slugs are kept as they are")
    func customSlug() {
        #expect(LastUsedBlock.choice(in: [sample(slug: "u-reading")])?.categorySlug == "u-reading")
    }

    // MARK: Hide rule

    private let choice = LastUsedBlock.Choice(categorySlug: "deep", minutes: 60)

    @Test("Shown when there is no title suggestion")
    func shownWithoutSuggestion() {
        #expect(LastUsedBlock.isShown(choice, topSuggestion: nil))
    }

    @Test("Hidden when the top suggestion gives the same category and length")
    func hiddenWhenCovered() {
        let top = TitleSuggestion(title: "Focus", minutes: 60, categorySlug: "deep")
        #expect(!LastUsedBlock.isShown(choice, topSuggestion: top))
    }

    @Test("Shown when the top suggestion differs in length, category, or has no category")
    func shownWhenDifferent() {
        #expect(LastUsedBlock.isShown(choice, topSuggestion: TitleSuggestion(title: "F", minutes: 45, categorySlug: "deep")))
        #expect(LastUsedBlock.isShown(choice, topSuggestion: TitleSuggestion(title: "F", minutes: 60, categorySlug: "move")))
        #expect(LastUsedBlock.isShown(choice, topSuggestion: TitleSuggestion(title: "F", minutes: 60, categorySlug: nil)))
    }

    @Test("Never shown without a choice")
    func noChoice() {
        #expect(!LastUsedBlock.isShown(nil, topSuggestion: nil))
        #expect(!LastUsedBlock.isShown(nil, topSuggestion: TitleSuggestion(title: "F", minutes: 60, categorySlug: "deep")))
    }

    @Test("It reads the real sample type end to end: history in, choice out")
    func throughBlockHistory() {
        let start = now.addingTimeInterval(-7200)
        func facts(_ title: String, url: URL?, at start: Date) -> EventFacts {
            EventFacts(title: title, start: start, end: start.addingTimeInterval(3600), isAllDay: false,
                       hasRecurrence: false, url: url, isInBlockeyCalendar: true)
        }
        let tagged = URL(string: "blockey://block/\(UUID().uuidString)?c=deep")
        let events = [facts("Stripped", url: nil, at: start.addingTimeInterval(3600)),
                      facts("Tagged", url: tagged, at: start)]
        let history = BlockHistory.samples(from: events, windowStart: now.addingTimeInterval(-86_400 * 7),
                                           now: now, limit: 10)
        #expect(history.count == 2)
        #expect(LastUsedBlock.choice(in: history) == LastUsedBlock.Choice(categorySlug: "deep", minutes: 60))
    }
}
