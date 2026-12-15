import Foundation

/// Whether "Add my Workday" should open the inbox when it finishes (owner decision Q7).
///
/// A pure decision, so the twelve cases of `docs/ui-spec-today-chrome.md` 6.3 can be pinned
/// without a screen. The views only route the answer: `addTemplate()` (preview skipped) and
/// `PlanSheet.onWritten` through `showPendingBanner()` (the sheet has to finish dismissing first).
enum InboxAfterStamp {
    /// What the stamp did, reduced to the numbers the rule reads.
    enum Outcome: Equatable {
        case written(created: Int, toInbox: Int, returnedByClear: Int, dayHasPassed: Bool)
        /// The preview went stale and the plan sheet reopens instead.
        case stale
        /// Writing threw, and the warning banner says so.
        case failed
    }

    static func outcome(for result: StampResult) -> Outcome {
        .written(created: result.created.count,
                 toInbox: result.toInbox,
                 returnedByClear: result.cleared?.returned.count ?? 0,
                 dayHasPassed: result.dayHasPassed)
    }

    static func shouldOpen(_ result: StampResult, openTaskCount: Int, isPastDay: Bool,
                           isArmed: Bool, otherSheetUp: Bool) -> Bool {
        shouldOpen(outcome(for: result), openTaskCount: openTaskCount, isPastDay: isPastDay,
                   isArmed: isArmed, otherSheetUp: otherSheetUp)
    }

    /// `openTaskCount` is the `@Query` count at the moment the result is known. That query may not
    /// have refreshed after `reload()`, and the stamp itself inserts inbox tasks for rows that
    /// missed (and a Start over returns cleared blocks to the inbox), so those two are counted
    /// directly: the OR gives the right answer whichever side is stale, and never double counts.
    /// `isDone` has no writer yet (CLAUDE.md gap 2), so there is deliberately no done filter here.
    ///
    /// A partial failure (some blocks written, the rest in the inbox) still opens it: that is
    /// where the misses went, and the banner's own action points there.
    static func shouldOpen(_ outcome: Outcome, openTaskCount: Int, isPastDay: Bool,
                           isArmed: Bool, otherSheetUp: Bool) -> Bool {
        guard case let .written(created, toInbox, returned, dayHasPassed) = outcome else { return false }
        guard created > 0, !dayHasPassed, !isPastDay, !isArmed, !otherSheetUp else { return false }
        return openTaskCount > 0 || toInbox > 0 || returned > 0
    }
}
