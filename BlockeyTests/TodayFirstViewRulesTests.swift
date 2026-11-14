import Testing
import Foundation
@testable import Blockey

/// The rules the Today-first views lean on that are pure enough to pin without a screen: what
/// the inbox button says, and which banner wins when a hint arrives while an Undo is pending.
@Suite("Inbox badge")
struct InboxBadgeTests {

    @Test("Empty shows the plain tray and no number")
    func empty() {
        #expect(InboxBadge.symbol(count: 0) == "tray")
        #expect(InboxBadge.countText(0) == nil)
        #expect(InboxBadge.accessibilityLabel(count: 0) == "Inbox, empty")
    }

    @Test("One task is singular, not '1 tasks'")
    func one() {
        #expect(InboxBadge.symbol(count: 1) == "tray.full")
        #expect(InboxBadge.countText(1) == "1")
        #expect(InboxBadge.accessibilityLabel(count: 1) == "Inbox, 1 task")
    }

    @Test("Several tasks are plural")
    func several() {
        #expect(InboxBadge.countText(4) == "4")
        #expect(InboxBadge.accessibilityLabel(count: 4) == "Inbox, 4 tasks")
    }

    @Test("The cap: 99 is shown as is, 100 reads 99+")
    func cap() {
        #expect(InboxBadge.countText(99) == "99")
        #expect(InboxBadge.accessibilityLabel(count: 99) == "Inbox, 99 tasks")
        #expect(InboxBadge.countText(100) == "99+")
        #expect(InboxBadge.accessibilityLabel(count: 100) == "Inbox, more than 99 tasks")
        #expect(InboxBadge.countText(5000) == "99+")
    }

    @Test("A negative count is treated as empty")
    func negative() {
        #expect(InboxBadge.countText(-3) == nil)
        #expect(InboxBadge.accessibilityLabel(count: -3) == "Inbox, empty")
    }
}

@Suite("A hint never costs the user an Undo")
struct BannerKeepsUndoTests {

    private func undoBanner() -> PlanBanner {
        let day = Calendar.current.startOfDay(for: .now)
        let window = TimeRange(start: day, end: day.addingTimeInterval(3600))
        let inputs = DayPlanInputs(date: day, now: day, isToday: false, window: window,
                                   plannableWindow: window, alarmMinutesBefore: nil,
                                   calendar: .current, hiddenCalendarIDs: [])
        let block = Block(title: "A", range: window, kind: .block(nil), isAllDay: false)
        return PlanBanner(text: "Placed 3", undo: UndoRecord(inputs: inputs, created: [block]))
    }

    @Test("An advisory warning does not replace a banner that still offers Undo")
    func advisoryYields() {
        let pending = undoBanner()
        let warning = PlanBanner(text: "That time has passed. Tap a later time.", isWarning: true, isAdvisory: true)
        let shown = PlanBanner.keepingUndo(warning, over: pending)
        #expect(shown.id == pending.id)
        #expect(shown.undo != nil)
    }

    @Test("The 'Added' confirmation yields the same way")
    func addedYields() {
        let pending = undoBanner()
        let added = PlanBanner(text: "Added \u{201C}Gym\u{201D} at 2:30 PM", isAdvisory: true)
        #expect(PlanBanner.keepingUndo(added, over: pending).id == pending.id)
    }

    @Test("An advisory banner shows when nothing is up, or the banner up has no Undo")
    func advisoryShowsOtherwise() {
        let advisory = PlanBanner(text: "x", isWarning: true, isAdvisory: true)
        #expect(PlanBanner.keepingUndo(advisory, over: nil).id == advisory.id)
        let plain = PlanBanner(text: "Added")
        #expect(PlanBanner.keepingUndo(advisory, over: plain).id == advisory.id)
    }

    @Test("A banner that is the result of a real action still replaces an Undo, as before")
    func realActionReplaces() {
        let pending = undoBanner()
        let result = PlanBanner(text: "Moved 1 task to the day", isWarning: false)
        #expect(PlanBanner.keepingUndo(result, over: pending).id == result.id)
    }
}
