import SwiftUI
import SwiftData

/// What opens the New block sheet: where it starts and how much free time follows. Both come
/// from `DaySchedule` (`resolveTap` or `firstFreeSlot`), never from the view, so a block cannot
/// begin inside a meeting.
struct NewBlockRequest: Identifiable, Equatable {
    let id = UUID()
    let start: Date
    let room: TimeInterval
}

/// Put a block on a free slot without going through the inbox (Today-first spec 1.4).
///
/// Nothing is written until Add. The old toolbar `+` wrote a placeholder first and opened an
/// editor, so cancelling left a stray block behind; here Cancel is just a dismiss.
struct NewBlockSheet: View {
    let request: NewBlockRequest
    /// "Today" or "Thursday", for the context line.
    let dayLabel: String
    /// "today", "tomorrow" or "Thursday", for sentences that follow "on".
    let dayPhrase: String
    /// Read at every Add, not once at open: the user may take a minute to type, and `now` and
    /// the window move meanwhile.
    let makeInputs: () -> DayPlanInputs
    /// The block was written. The host dismisses the sheet, reloads and says so.
    let onAdded: (_ title: String, _ start: Date) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(CalendarService.self) private var calendars
    @Environment(\.categoryCatalog) private var catalog
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage(SettingsKey.snapMinutes) private var snapMinutes = SettingsKey.defaultSnap

    @State private var draft: ComposerDraft
    @State private var suggestionRow = ComposerSuggestionRow()
    @State private var lastUsed: LastUsedBlock.Choice?
    @FocusState private var titleFocused: Bool

    /// Moves when a meeting arrived and the sheet offers the next free time instead.
    @State private var start: Date
    @State private var room: TimeInterval
    @State private var notice: Notice?
    /// A conflict with no later fit: nothing to offer, so Add is off until the length changes.
    @State private var noRoomLeft = false
    /// Set once written, so a second tap during the dismiss animation cannot add a second block.
    @State private var isDone = false
    /// The length a suggestion was cut to, so the note names it. Cleared when the length changes.
    @State private var shortenedTo: Int?

    private enum Notice: Equatable {
        case conflict(String)
        case saveFailed

        var text: String {
            switch self {
            case .conflict(let text): text
            case .saveFailed: "Couldn\u{2019}t save the block to your calendar. Nothing was added. Try again."
            }
        }
    }

    init(request: NewBlockRequest, dayLabel: String, dayPhrase: String, defaultCategory: String,
         makeInputs: @escaping () -> DayPlanInputs,
         onAdded: @escaping (_ title: String, _ start: Date) -> Void) {
        self.request = request
        self.dayLabel = dayLabel
        self.dayPhrase = dayPhrase
        self.makeInputs = makeInputs
        self.onAdded = onAdded
        // Nothing is remembered: the sheet opens on 30m and the default category, or the longest
        // preset that fits when less is free. "Same as last" is only offered (spec 1.5).
        let minutes = DaySchedule.defaultMinutes(
            presets: ComposerDraft.presetDurations,
            availableMinutes: DaySchedule.availableMinutes(room: request.room)) ?? ComposerDraft.presetDurations[0]
        _draft = State(initialValue: ComposerDraft(minutes: minutes, category: defaultCategory))
        _start = State(initialValue: request.start)
        _room = State(initialValue: request.room)
    }

    // MARK: Derived

    private var available: Int { DaySchedule.availableMinutes(room: room) }

    private var range: TimeRange {
        TimeRange(start: start, duration: TimeInterval(draft.minutes * 60))
    }

    private var hasTitle: Bool { !ComposerTitle.forSubmit(draft.title).isEmpty }

    private var canAdd: Bool {
        hasTitle && !noRoomLeft && !isDone && draft.minutes > 0 && draft.minutes <= available
    }

    private var buttonLabel: String {
        noRoomLeft ? "No free time" : PlanCopy.addBlockButton(start: start)
    }

    /// The fit note, or in its place the shortened note. Never both.
    private var lengthNote: String? {
        if let shortenedTo, shortenedTo == draft.minutes { return PlanCopy.shortened(to: shortenedTo) }
        if draft.durations.contains(where: { $0 > available }) { return PlanCopy.fitNote(availableMinutes: available) }
        return nil
    }

    private var planner: DayPlanner { DayPlanner(writer: calendars, context: context) }

    // MARK: Body

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    Text("\(dayLabel), \(timeRangeText(range))")
                        .typeRole(.supporting)
                        .accessibilityElement(children: .combine)

                    BlockComposerFields(
                        draft: $draft,
                        suggestions: $suggestionRow,
                        titleFocus: $titleFocused,
                        placeholder: "What will you do?",
                        onSubmit: add,
                        submitButtonLabel: nil,
                        availableMinutes: available,
                        lengthChipMinHeight: Spacing.minTap,
                        lastUsed: lastUsed,
                        onSuggestionApplied: { _ in fitDraftToRoom() },
                        onLastUsedApplied: applyLastUsed,
                        // Through the same fit clamp as a suggestion, so a custom length can never
                        // pass the free time even if the room shrank while the picker was open.
                        onCustomLengthChosen: { setMinutes($0) }
                    )

                    if let lengthNote {
                        Text(lengthNote).typeRole(.supporting)
                    }
                }
                .padding(.horizontal, Spacing.pageMargin)
                .padding(.top, Spacing.xs)
            }
            .scrollDismissesKeyboard(.interactively)
            // Pinned, so it rides above the keyboard and stays in thumb reach.
            .safeAreaInset(edge: .bottom, spacing: 0) { footer }
            .navigationTitle("New block")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .task {
                // First, before the history load: the load is synchronous on the main actor, and
                // the keyboard should not wait for it.
                titleFocused = true
                let loaded = ComposerSources.load(context: context, calendars: calendars, query: draft.title)
                suggestionRow = loaded.row
                lastUsed = usableLastUsed(in: loaded.history)
                #if DEBUG && targetEnvironment(simulator)
                if let text = DemoScenario.composerText { draft.title = text }
                #endif
            }
            .onChange(of: draft.minutes) { _, new in
                if new != shortenedTo { shortenedTo = nil }
                // A shorter block may fit where the last one did not. The notice that said
                // otherwise goes with it, or "nothing else fits" would sit above an enabled Add.
                noRoomLeft = false
                if case .conflict = notice { notice = nil }
            }
            .onChange(of: notice) { _, new in
                if let new { AccessibilityNotification.Announcement(new.text).post() }
            }
        }
        // Full height only: the keyboard is up as soon as the sheet opens, and a half sheet would
        // be left with almost no room above it. Unverified on a device (spec 1.4).
        .presentationDetents([.large])
    }

    private var footer: some View {
        VStack(spacing: Spacing.xs) {
            if let notice {
                Label {
                    Text(notice.text)
                        .foregroundStyle(ColorRole.inkPrimary.color)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(ColorRole.warning.color)
                }
                .typeRole(.label)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button(action: add) {
                Text(buttonLabel)
                    .typeRole(.control)
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                    .frame(maxWidth: .infinity, minHeight: Spacing.minTap)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: Radius.card))
            .disabled(!canAdd)
            .accessibilityHint(hasTitle ? "" : "Type a title first")
        }
        .padding(.horizontal, Spacing.pageMargin)
        .padding(.vertical, Spacing.xs)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    // MARK: Fitting

    /// A suggestion carries its own remembered length, which may be longer than the free time.
    /// Cut it to what fits, and say so once.
    private func fitDraftToRoom() {
        setMinutes(draft.minutes)
    }

    /// Sets the length, limited to the free time. Notes the cut so the sheet can say it.
    private func setMinutes(_ wanted: Int) {
        let fitted = DaySchedule.fitMinutes(wanted, availableMinutes: available)
        draft.minutes = fitted
        // A cut length that is not a preset still needs a chip to show the selection.
        draft.extraMinutes = ComposerDraft.presetDurations.contains(fitted) ? nil : fitted
        shortenedTo = fitted < wanted ? fitted : nil
    }

    private func applyLastUsed(_ choice: LastUsedBlock.Choice) {
        draft.category = choice.categorySlug
        setMinutes(choice.minutes)
        titleFocused = true
    }

    /// The most recent block whose category can still be used for new work. A category the
    /// catalog has never heard of (a stand-in) or one the owner archived is skipped rather than
    /// offered: archived means "not offered for new work".
    private func usableLastUsed(in history: [TitleSample]) -> LastUsedBlock.Choice? {
        history.lazy
            .filter { sample in
                guard let slug = sample.categorySlug else { return false }
                let resolved = catalog.resolve(slug)
                return resolved.origin != .standIn && !resolved.isArchived
            }
            .compactMap { LastUsedBlock.choice(in: [$0]) }
            .first
    }

    // MARK: Add

    private func add() {
        guard canAdd else { return }
        let title = ComposerTitle.forSubmit(draft.title)
        let inputs = makeInputs()
        let chosen = range
        notice = nil

        // `addBlockIfFree` only looks for busy time, so the window is checked first, from the same
        // fresh inputs (`NewBlockPlacement`). Typing takes a while; a start that was "now" when
        // the sheet opened can have passed. It is treated like a meeting arriving: offer the next
        // free time, snapped to the grid.
        switch NewBlockPlacement.check(chosen, plannableWindow: inputs.plannableWindow,
                                       snapMinutes: snapMinutes, calendar: inputs.calendar,
                                       busy: { busy(for: inputs) }) {
        case .proceed:
            break
        case .offer(let start, let room):
            settle(onStart: start, room: room)
            return
        case .noRoom:
            settleWithNothing()
            return
        }

        do {
            switch try planner.addBlockIfFree(title: title, range: chosen,
                                              categorySlug: draft.category, inputs: inputs) {
            case .written:
                isDone = true
                onAdded(title, chosen.start)
            case .conflict(let nextFit):
                guard let nextFit else { settleWithNothing(); return }
                let gaps = freshGaps(inputs, minimumDuration: chosen.duration)
                // The rest of the gap, so the length chips keep telling the truth at the new time.
                let room = gaps.first(where: { $0.contains(nextFit.start) })
                    .map { $0.end.timeIntervalSince(nextFit.start) } ?? nextFit.duration
                settle(onStart: nextFit.start, room: room)
            }
        } catch {
            // The planner records nothing when the calendar refuses, so nothing was added.
            notice = .saveFailed
        }
    }

    private func busy(for inputs: DayPlanInputs) -> [TimeRange] {
        calendars.contents(for: inputs.date,
                           ignoring: inputs.hiddenCalendarIDs,
                           calendar: inputs.calendar).busy
    }

    private func freshGaps(_ inputs: DayPlanInputs, minimumDuration: TimeInterval) -> [TimeRange] {
        DaySchedule.gaps(busy: busy(for: inputs), within: inputs.plannableWindow,
                         minimumDuration: minimumDuration)
    }

    /// Keeps the text and choices and moves to the next free time.
    private func settle(onStart next: Date, room nextRoom: TimeInterval) {
        start = next
        room = nextRoom
        notice = .conflict(PlanCopy.conflict(nextFit: next, dayPhrase: dayPhrase))
    }

    /// Nothing later fits: turn Add off until the length changes.
    private func settleWithNothing() {
        noRoomLeft = true
        notice = .conflict(PlanCopy.conflict(nextFit: nil, dayPhrase: dayPhrase))
    }
}
