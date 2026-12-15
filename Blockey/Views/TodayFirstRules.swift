import Foundation

// View-level decisions of the Today-first screens, kept out of the views so a test can pin them.
// Pure and Foundation-only: TodayView and NewBlockSheet only route the answers. The scheduling
// itself stays in `DaySchedule`; this file decides who may ask and what the banner is called.

// MARK: Banners

extension PlanBanner {
    /// The banner for a planner's `PlanMessage`. Every site that turns a message into a banner
    /// goes through this, so `isAdvisory` cannot be dropped on the way and make a timed line
    /// sticky by accident (ADR 009 decision 3).
    init(_ message: PlanMessage, undo: UndoRecord? = nil, action: Action? = nil, afterUndo: Bool = false) {
        self.init(text: message.text, isWarning: message.isWarning, undo: undo, action: action,
                  afterUndo: afterUndo, isAdvisory: message.isAdvisory)
    }

    /// The warning for a tap on the timeline that opened nothing. Advisory, so it can never
    /// replace a banner that still offers Undo.
    static func tapHint(_ text: String) -> PlanBanner {
        PlanBanner(text: text, isWarning: true, isAdvisory: true)
    }

    /// "Added ..." after the New block sheet wrote a block. Advisory for the same reason: the
    /// block on the timeline already says it, and Undo from Fill day is worth more than this line.
    static func added(title: String, start: Date, dayPhrase: String) -> PlanBanner {
        PlanBanner(text: PlanCopy.added(title: title, start: start, dayPhrase: dayPhrase), isAdvisory: true)
    }

    /// The banner to show when `incoming` arrives while `current` is up, or nil when `incoming`
    /// yields to a pending Undo and must not be shown. The caller speaks the dropped text to
    /// VoiceOver, since no banner id changes and nothing else will.
    static func presenting(_ incoming: PlanBanner, over current: PlanBanner?) -> PlanBanner? {
        let shown = keepingUndo(incoming, over: current)
        return shown.id == incoming.id ? incoming : nil
    }
}

// MARK: Tapping free time

enum FreeTimeTap {
    enum Route: Equatable {
        /// Nothing happens and nothing is said.
        case ignore
        case openSheet(start: Date, room: TimeInterval)
        /// A warning banner (`PlanBanner.tapHint`) with this text.
        case hint(String)
    }

    /// Where a tap on the timeline goes.
    ///
    /// The day is checked first: on a day that has passed a tap does nothing and says nothing,
    /// rather than warning "that time has passed" about every spot on the screen. The same goes
    /// while anything else owns the screen (`canOpenNewBlock` false).
    static func route(at tapped: Date,
                      isPastDay: Bool,
                      canOpenNewBlock: Bool,
                      busy: [TimeRange],
                      window: TimeRange,
                      plannableWindow: TimeRange,
                      snapMinutes: Int,
                      calendar: Calendar) -> Route {
        guard !isPastDay, canOpenNewBlock else { return .ignore }
        switch DaySchedule.resolveTap(at: tapped, busy: busy, window: window,
                                      plannableWindow: plannableWindow,
                                      snapMinutes: snapMinutes, calendar: calendar) {
        case .slot(let start, let room):
            return .openSheet(start: start, room: room)
        case .rejected(let reason):
            // A tap on a meeting or a block has no warning (nil): silence.
            guard let text = PlanCopy.tapWarning(for: reason) else { return .ignore }
            return .hint(text)
        }
    }
}

// MARK: Adding from the New block sheet

enum NewBlockPlacement {
    enum Check: Equatable {
        /// The range lies inside the plannable window: ask the planner, which looks for busy time.
        case proceed
        /// It does not (the start passed while the user typed). This is the next free time.
        case offer(start: Date, room: TimeInterval)
        /// It does not, and nothing later fits.
        case noRoom
    }

    /// `addBlockIfFree` only looks for busy time. It would write a block that starts before now,
    /// or outside the planning window, so that is refused here, from fresh inputs.
    ///
    /// The offered start goes through `DaySchedule.firstFreeSlot`, which snaps up to the grid and
    /// clamps into the gap. Without that the offer would be the raw plannable start, which is
    /// "now" to the minute (2:41 PM). `busy` is read only when it is needed.
    static func check(_ chosen: TimeRange,
                      plannableWindow: TimeRange,
                      snapMinutes: Int,
                      calendar: Calendar,
                      busy: () -> [TimeRange]) -> Check {
        guard !plannableWindow.contains(chosen) else { return .proceed }
        // Never earlier than the start that was chosen, as before: a miss at the far end of the
        // window must not slide the block back to the morning.
        let later = TimeRange(start: Swift.max(plannableWindow.start, chosen.start), end: plannableWindow.end)
        guard !later.isEmpty,
              let slot = DaySchedule.firstFreeSlot(busy: busy(), plannableWindow: later,
                                                   snapMinutes: snapMinutes,
                                                   minimumDuration: chosen.duration,
                                                   calendar: calendar)
        else { return .noRoom }
        return .offer(start: slot.start, room: slot.room)
    }
}

// MARK: Spoken labels

enum SpokenDuration {
    /// "30 minutes", "1 hour", "1 hour 30 minutes", "2 hours". The chips draw `1h`, which
    /// VoiceOver would read as "1 h".
    static func text(minutes: Int) -> String {
        let hours = minutes / 60
        let rest = minutes % 60
        var parts: [String] = []
        if hours > 0 { parts.append(hours == 1 ? "1 hour" : "\(hours) hours") }
        if rest > 0 || hours == 0 { parts.append(rest == 1 ? "1 minute" : "\(rest) minutes") }
        return parts.joined(separator: " ")
    }

    /// The "Same as last" chip as VoiceOver reads it.
    static func sameAsLast(categoryName: String, minutes: Int) -> String {
        "Same as last: \(categoryName), \(text(minutes: minutes))"
    }
}

// MARK: Stamp failures

enum StampFailureText {
    /// What the plan sheet says when confirming threw. A refused past day is its own sentence:
    /// the generic one blames a failed clear, and a day that has passed is not that.
    ///
    /// Anything else can only be Start over failing to clear the day, and `DayPlanner.clear`
    /// throws having changed nothing, so that wording is exact. Keep mode cannot reach it.
    static func text(for error: Error, dayPhrase: String) -> String {
        if let refusal = error as? StampRefusal { return refusal.localizedDescription }
        return "Couldn\u{2019}t clear \(dayPhrase). Nothing was changed. Try again."
    }
}
