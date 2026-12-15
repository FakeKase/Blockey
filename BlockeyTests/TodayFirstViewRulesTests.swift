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

    @Test("An advisory banner shows when nothing is up, or the banner up is plain (no Undo, not sticky)")
    func advisoryShowsOverNothingOrAPlainBanner() {
        let advisory = PlanBanner(text: "x", isWarning: true, isAdvisory: true)
        #expect(PlanBanner.keepingUndo(advisory, over: nil).id == advisory.id)
        let plain = PlanBanner(text: "Added")
        #expect(PlanBanner.keepingUndo(advisory, over: plain).id == advisory.id)
        // An advisory warning is not sticky either, so one hint replaces another.
        let earlier = PlanBanner(text: "y", isWarning: true, isAdvisory: true)
        #expect(PlanBanner.keepingUndo(advisory, over: earlier).id == advisory.id)
    }

    @Test("An advisory banner yields to a sticky warning that carries no Undo")
    func advisoryYieldsToStickyWarning() {
        let failure = PlanBanner(text: "Could not save", isWarning: true)
        #expect(failure.isSticky && failure.undo == nil)
        let hint = PlanBanner.tapHint("That time has passed. Tap a later time.")
        #expect(PlanBanner.keepingUndo(hint, over: failure).id == failure.id)
        #expect(PlanBanner.presenting(hint, over: failure) == nil)
        let added = PlanBanner(text: "Added", isAdvisory: true)
        #expect(PlanBanner.keepingUndo(added, over: failure).id == failure.id)
    }

    @Test("A real action still replaces a sticky warning")
    func realActionReplacesStickyWarning() {
        let failure = PlanBanner(text: "Could not save", isWarning: true)
        let next = PlanBanner(text: "Moved 1 task to the day")
        #expect(PlanBanner.keepingUndo(next, over: failure).id == next.id)
    }

    @Test("A banner that is the result of a real action still replaces an Undo, as before")
    func realActionReplaces() {
        let pending = undoBanner()
        let result = PlanBanner(text: "Moved 1 task to the day", isWarning: false)
        #expect(PlanBanner.keepingUndo(result, over: pending).id == result.id)
    }
}

// MARK: View-level decisions, pulled out of TodayView and NewBlockSheet

/// A day with a 9:00 to 17:00 window, built with `Calendar.current` so the tests do not depend on
/// the machine's time zone or calendar.
private struct DayFixture {
    let calendar = Calendar.current
    let day: Date
    init() { day = Calendar.current.startOfDay(for: .now) }

    func at(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
    }
    func range(_ h1: Int, _ h2: Int) -> TimeRange { range(h1, 0, h2, 0) }
    func range(_ h1: Int, _ m1: Int, _ h2: Int, _ m2: Int) -> TimeRange {
        TimeRange(start: at(h1, m1), end: at(h2, m2))
    }
    var window: TimeRange { range(9, 17) }
}

@Suite("Banners made by the Today views are advisory")
struct AdvisoryCallSiteTests {

    @Test("A tap hint is an advisory warning")
    func tapHint() {
        let hint = PlanBanner.tapHint("That time has passed. Tap a later time.")
        #expect(hint.isAdvisory)
        #expect(hint.isWarning)
        #expect(hint.undo == nil)
    }

    @Test("The 'Added' line is advisory and says what PlanCopy says")
    func added() {
        let f = DayFixture()
        let banner = PlanBanner.added(title: "Gym", start: f.at(14, 30), dayPhrase: "today")
        #expect(banner.isAdvisory)
        #expect(!banner.isWarning)
        #expect(banner.text == PlanCopy.added(title: "Gym", start: f.at(14, 30), dayPhrase: "today"))
    }

    @Test("Presenting: an advisory banner is dropped while an Undo is up, anything else shows")
    func presenting() {
        let f = DayFixture()
        let inputs = DayPlanInputs(date: f.day, now: f.day, isToday: false, window: f.window,
                                   plannableWindow: f.window, alarmMinutesBefore: nil,
                                   calendar: f.calendar, hiddenCalendarIDs: [])
        let block = Block(title: "A", range: f.window, kind: .block(nil), isAllDay: false)
        let pending = PlanBanner(text: "Placed 3", undo: UndoRecord(inputs: inputs, created: [block]))

        #expect(PlanBanner.presenting(.tapHint("x"), over: pending) == nil)
        #expect(PlanBanner.presenting(.added(title: "A", start: f.at(10), dayPhrase: "today"), over: pending) == nil)

        let real = PlanBanner(text: "Moved 1 task")
        #expect(PlanBanner.presenting(real, over: pending)?.id == real.id)
        let hint = PlanBanner.tapHint("x")
        #expect(PlanBanner.presenting(hint, over: nil)?.id == hint.id)
    }
}

@Suite("Tapping free time on Today")
struct FreeTimeTapTests {

    private func route(_ f: DayFixture, tapped: Date, isPastDay: Bool = false, canOpen: Bool = true,
                       busy: [TimeRange] = [], plannable: TimeRange? = nil) -> FreeTimeTap.Route {
        FreeTimeTap.route(at: tapped, isPastDay: isPastDay, canOpenNewBlock: canOpen, busy: busy,
                          window: f.window, plannableWindow: plannable ?? f.window,
                          snapMinutes: 15, calendar: f.calendar)
    }

    @Test("A tap in free time opens the sheet")
    func opens() {
        let f = DayFixture()
        #expect(route(f, tapped: f.at(10, 7)) == .openSheet(start: f.at(10), room: TimeInterval(7 * 3600)))
    }

    @Test("On a day that has passed a tap does nothing, even where it would otherwise warn")
    func pastDayIsSilent() {
        let f = DayFixture()
        #expect(route(f, tapped: f.at(10), isPastDay: true) == .ignore)
        // An empty plannable window is what a past day really has; resolveTap alone would say
        // "That time has passed". The guard is what keeps that off the screen.
        let empty = TimeRange(start: f.at(17), end: f.at(17))
        #expect(route(f, tapped: f.at(10), isPastDay: true, plannable: empty) == .ignore)
        #expect(route(f, tapped: f.at(10), isPastDay: false, plannable: empty)
                == .hint(PlanCopy.tapWarning(for: .passed) ?? ""))
    }

    @Test("While another sheet or armed task owns the screen a tap does nothing")
    func notWhileBusy() {
        let f = DayFixture()
        #expect(route(f, tapped: f.at(10), canOpen: false) == .ignore)
    }

    @Test("A tap on a meeting is silent; a tap in a short gap warns")
    func rejections() {
        let f = DayFixture()
        #expect(route(f, tapped: f.at(10, 30), busy: [f.range(10, 11)]) == .ignore)
        let shortGap = [f.range(9, 10), f.range(10, 5, 17, 0)]
        #expect(route(f, tapped: f.at(10, 2), busy: shortGap)
                == .hint(PlanCopy.tapWarning(for: .tooShort) ?? ""))
    }
}

@Suite("Adding from the New block sheet when the start has passed")
struct NewBlockPlacementTests {

    private func check(_ f: DayFixture, chosen: TimeRange, plannable: TimeRange,
                       busy: [TimeRange] = [], snap: Int = 15) -> NewBlockPlacement.Check {
        NewBlockPlacement.check(chosen, plannableWindow: plannable, snapMinutes: snap,
                                calendar: f.calendar, busy: { busy })
    }

    @Test("A range inside the plannable window goes on to the planner")
    func inside() {
        let f = DayFixture()
        #expect(check(f, chosen: f.range(10, 11), plannable: f.range(9, 17)) == .proceed)
    }

    @Test("A start that passed is refused, whatever the length, and busy time is not even read")
    func startPassed() {
        let f = DayFixture()
        // It is 2:41 PM now; the sheet was opened for 2:30.
        let plannable = f.range(14, 41, 17, 0)
        var read = false
        let outcome = NewBlockPlacement.check(f.range(14, 30, 15, 0), plannableWindow: plannable,
                                              snapMinutes: 15, calendar: f.calendar,
                                              busy: { read = true; return [] })
        #expect(outcome != .proceed)
        #expect(read)  // it is needed to find the next free time
        let ok = NewBlockPlacement.check(f.range(15, 0, 15, 30), plannableWindow: plannable,
                                         snapMinutes: 15, calendar: f.calendar,
                                         busy: { read = false; return [] })
        #expect(ok == .proceed)
        #expect(read == true)  // not touched on the happy path
    }

    @Test("The offered time is snapped up to the grid, not the raw 2:41")
    func offerIsSnapped() {
        let f = DayFixture()
        let outcome = check(f, chosen: f.range(14, 30, 15, 0), plannable: f.range(14, 41, 17, 0))
        #expect(outcome == .offer(start: f.at(14, 45), room: TimeInterval(2 * 3600 + 15 * 60)))
    }

    @Test("The offer never overlaps a meeting: snapping up is clamped into the gap")
    func offerStaysInGap() {
        let f = DayFixture()
        // Free 2:41 to 3:12 only: 2:45 would overrun the meeting by three minutes, so the start
        // is clamped back to 2:42.
        let busy = [f.range(15, 12, 17, 0)]
        let outcome = check(f, chosen: f.range(14, 30, 15, 0), plannable: f.range(14, 41, 17, 0), busy: busy)
        guard case .offer(let start, let room) = outcome else { Issue.record("expected an offer, got \(outcome)"); return }
        #expect(start >= f.at(14, 41))
        #expect(start == f.at(14, 42))
        #expect(start.addingTimeInterval(30 * 60) <= f.at(15, 12))
        #expect(room >= TimeInterval(30 * 60))
    }

    @Test("A range that overruns the window's end finds no room rather than sliding back to the morning")
    func overrunDoesNotSlideBack() {
        let f = DayFixture()
        // 4:30 PM to 5:30 PM overruns a 9 to 5 day. The open morning must not be offered for it.
        let outcome = check(f, chosen: f.range(16, 30, 17, 30), plannable: f.range(9, 17))
        #expect(outcome == .noRoom)
    }

    @Test("Nothing later fits: no room, never an earlier time")
    func noRoom() {
        let f = DayFixture()
        let busy = [f.range(15, 0, 17, 0)]
        #expect(check(f, chosen: f.range(14, 30, 15, 30), plannable: f.range(14, 41, 17, 0), busy: busy) == .noRoom)
        // The day closed: an empty window.
        let closed = TimeRange(start: f.at(17), end: f.at(17))
        #expect(check(f, chosen: f.range(16, 30, 17, 0), plannable: closed) == .noRoom)
    }
}

@Suite("Spoken durations")
struct SpokenDurationTests {

    @Test("Minutes, hours and both, singular and plural")
    func text() {
        #expect(SpokenDuration.text(minutes: 1) == "1 minute")
        #expect(SpokenDuration.text(minutes: 30) == "30 minutes")
        #expect(SpokenDuration.text(minutes: 60) == "1 hour")
        #expect(SpokenDuration.text(minutes: 90) == "1 hour 30 minutes")
        #expect(SpokenDuration.text(minutes: 120) == "2 hours")
    }

    @Test("'Same as last' reads 1 hour, where the chip draws 1h")
    func sameAsLast() {
        #expect(SpokenDuration.sameAsLast(categoryName: "Focus", minutes: 60) == "Same as last: Focus, 1 hour")
        #expect(PlanCopy.sameAsLast(categoryName: "Focus", minutes: 60) == "Same as last: Focus, 1h")
    }
}

@Suite("What the plan sheet says when confirming throws")
struct StampFailureTextTests {

    private struct Other: Error {}

    @Test("A refused past day says so, not 'Couldn't clear'")
    func refusal() {
        let text = StampFailureText.text(for: StampRefusal.dayHasPassed, dayPhrase: "Monday")
        #expect(text == PlanCopy.planDayHasPassed)
        #expect(!text.contains("clear"))
    }

    @Test("Any other throw is the failed clear of Start over, naming the day")
    func clearFailure() {
        #expect(StampFailureText.text(for: Other(), dayPhrase: "Monday")
                == "Couldn\u{2019}t clear Monday. Nothing was changed. Try again.")
    }
}
