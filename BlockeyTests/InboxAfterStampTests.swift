import Testing
import Foundation
@testable import Blockey

/// The 12-row table of `docs/ui-spec-today-chrome.md` 6.3, as a pure decision. Rows 11 and 12 are
/// wiring (same answer on both paths; a swiped-down plan sheet), so row 11 is pinned here as
/// "same inputs, same answer" and row 12 lives in `showPendingBanner()` clearing its flag.
@Suite("Inbox after Add my Workday (Q7)")
struct InboxAfterStampTests {

    private func written(created: Int = 5, toInbox: Int = 0, returned: Int = 0,
                         dayHasPassed: Bool = false) -> InboxAfterStamp.Outcome {
        .written(created: created, toInbox: toInbox, returnedByClear: returned, dayHasPassed: dayHasPassed)
    }

    private func opens(_ outcome: InboxAfterStamp.Outcome, openTasks: Int,
                       isPastDay: Bool = false, isArmed: Bool = false, otherSheetUp: Bool = false) -> Bool {
        InboxAfterStamp.shouldOpen(outcome, openTaskCount: openTasks, isPastDay: isPastDay,
                                   isArmed: isArmed, otherSheetUp: otherSheetUp)
    }

    @Test("1. Normal stamp, tasks waiting: opens")
    func normalWithTasks() { #expect(opens(written(), openTasks: 3)) }

    @Test("2. Normal stamp, empty inbox, nothing missed: does not open")
    func normalEmptyInbox() { #expect(!opens(written(), openTasks: 0)) }

    @Test("3. Rows missed, inbox empty before: opens, the misses are in the inbox now")
    func missedRows() { #expect(opens(written(created: 4, toInbox: 1), openTasks: 0)) }

    @Test("4. Start over returned blocks to the inbox: opens")
    func startOverReturned() { #expect(opens(written(returned: 2), openTasks: 0)) }

    @Test("5. Nothing wrote because every row failed: does not open, even with tasks and toInbox")
    func allRowsFailed() { #expect(!opens(written(created: 0, toInbox: 3), openTasks: 2)) }

    @Test("6. Nothing wrote because nothing fits: does not open")
    func nothingFits() { #expect(!opens(written(created: 0), openTasks: 2)) }

    @Test("7. Stale preview: does not open")
    func stale() { #expect(!opens(.stale, openTasks: 2)) }

    @Test("8. Calendar write threw: does not open")
    func failed() { #expect(!opens(.failed, openTasks: 2)) }

    @Test("9. Past day: does not open, by the day or by the result's refusal")
    func pastDay() {
        #expect(!opens(written(), openTasks: 2, isPastDay: true))
        #expect(!opens(written(created: 5, dayHasPassed: true), openTasks: 2))
    }

    @Test("10. Armed or another sheet up: does not open")
    func armedOrSheet() {
        #expect(!opens(written(), openTasks: 3, isArmed: true))
        #expect(!opens(written(), openTasks: 3, otherSheetUp: true))
    }

    @Test("11. Path A and path B ask the same question, so the same data gives the same answer")
    func samePathsSameAnswer() {
        let outcome = written(created: 5, toInbox: 0)
        let pathA = opens(outcome, openTasks: 3)
        let pathB = opens(outcome, openTasks: 3)
        #expect(pathA && pathB)
    }

    @Test("12. Partial failure (created and a warning) opens, A9")
    func partialFailure() { #expect(opens(written(created: 2, toInbox: 2), openTasks: 0)) }
}
