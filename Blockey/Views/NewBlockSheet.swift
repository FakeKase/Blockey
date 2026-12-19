import SwiftUI
import SwiftData

/// What opens the New block sheet: where it starts and how much free time follows. Both come
/// from `DaySchedule` (`resolveTap` or `firstFreeSlot`), never from the view, so the *default*
/// start cannot be inside a meeting. The person may move it there afterwards (docs/ui-spec-new-block.md 0.1).
struct NewBlockRequest: Identifiable, Equatable {
    let id = UUID()
    let start: Date
    let room: TimeInterval
}

/// Put a block on the day without going through the inbox: title, category, length, start
/// (`docs/ui-spec-new-block.md`). Nothing is written until Add, so Cancel is just a dismiss.
///
/// A manual add may overlap a fixed event. The summary line says so while the person is choosing,
/// and Add refuses (once) to write an overlap that arrived after the line was last drawn.
struct NewBlockSheet: View {
    let request: NewBlockRequest
    /// Read at every Add, not once at open: the user may take a minute to type.
    let makeInputs: () -> DayPlanInputs
    /// The day's events, read fresh. At open for the summary, and again at Add.
    let makeContents: () -> DayContents
    let defaultCategory: String
    /// The block was written. The host dismisses the sheet, reloads and says so.
    let onAdded: (_ title: String, _ result: AddBlockResult) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(CalendarService.self) private var calendars
    @Environment(\.categoryCatalog) private var catalog
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.locale) private var locale

    @State private var draft = NewBlockDraft()
    @State private var category: String
    @State private var minutes: Int
    @State private var start: Date
    @State private var contents: DayContents
    @State private var notice: String?
    @State private var newCategory: CategoryEditorRequest?
    /// The overlap last spoken, so scrolling through three meetings announces the last once.
    @State private var announced: [OverlapCopy.Meeting] = []
    @FocusState private var titleFocused: Bool

    // Suggestion row (owner Q3): its own file, removable.
    @State private var suggestionRow = ComposerSuggestionRow()
    @State private var lastUsed: LastUsedBlock.Choice?

    private static let lengthID = "new-block-length-panel"
    private static let startID = "new-block-start-panel"

    init(request: NewBlockRequest, defaultCategory: String,
         makeInputs: @escaping () -> DayPlanInputs,
         makeContents: @escaping () -> DayContents,
         onAdded: @escaping (_ title: String, _ result: AddBlockResult) -> Void) {
        self.request = request
        self.defaultCategory = defaultCategory
        self.makeInputs = makeInputs
        self.makeContents = makeContents
        self.onAdded = onAdded
        let inputs = makeInputs()
        // Off-grid starts round up and the length is fitted to what is left, so the page never
        // opens in a clash (spec 3.1).
        let opening = NewBlockRange.opening(requestStart: request.start, requestRoom: request.room,
                                            presets: ComposerDraft.presetDurations, calendar: inputs.calendar)
        var openStart = opening.start
        var openMinutes = opening.minutes
        #if DEBUG && targetEnvironment(simulator)
        if let forced = DemoScenario.newBlockMinutes {
            openMinutes = NewBlockRange.clampMinutes(forced, start: openStart, calendar: inputs.calendar)
        }
        if let forced = DemoScenario.newBlockStart(on: inputs.date, calendar: inputs.calendar) {
            openStart = NewBlockRange.clampStart(forced, minutes: openMinutes, day: inputs.date,
                                                 calendar: inputs.calendar)
        }
        #endif
        _start = State(initialValue: openStart)
        _minutes = State(initialValue: openMinutes)
        _category = State(initialValue: defaultCategory)
        _contents = State(initialValue: makeContents())
    }

    // MARK: Derived

    private var calendar: Calendar { makeInputs().calendar }
    private var day: Date { makeInputs().date }
    private var range: TimeRange { TimeRange(start: start, duration: TimeInterval(minutes * 60)) }
    private var limit: Int { NewBlockRange.maxMinutes(start: start, calendar: calendar) }
    private var planner: DayPlanner { DayPlanner(writer: calendars, context: context) }

    private static func meetings(_ events: [Block]) -> [OverlapCopy.Meeting] {
        events.map { OverlapCopy.Meeting(title: $0.title, range: $0.range) }
    }

    private func summaryState(for contents: DayContents) -> NewBlockSummary.State {
        NewBlockSummary.state(range: range, fixed: Self.meetings(contents.blockingFixed),
                              busy: contents.busy, windowEnd: makeInputs().window.end)
    }

    private var overlapping: [OverlapCopy.Meeting] {
        if case .overlapsFixed(let meetings) = summaryState(for: contents) { return meetings }
        return []
    }

    private var animation: Animation? { reduceMotion ? nil : .snappy(duration: 0.25) }

    // MARK: Body

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    page
                        .padding(.horizontal, Spacing.pageMargin)
                        .padding(.top, Spacing.xs)
                        .padding(.bottom, Spacing.md)
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: draft.openPanel) { _, panel in
                    guard let panel else { return }
                    announcePanelOpened()
                    // After the open animation, so the target is where it will rest.
                    Task { @MainActor in
                        try? await _Concurrency.Task.sleep(for: .milliseconds(320))
                        withAnimation(animation) { proxy.scrollTo(panel == .length ? Self.lengthID : Self.startID) }
                    }
                }
            }
            // Pinned, so it rides above the keyboard and stays in thumb reach.
            .safeAreaInset(edge: .bottom, spacing: 0) { footer }
            .navigationTitle("New block")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    // No confirmation, even with a title typed (spec 1.8).
                    Button("Cancel") { dismiss() }
                }
            }
            .task { await openPage() }
            // Both directions between the field and the draft (spec 1.4).
            .onChange(of: titleFocused) { _, focused in
                if focused { draft.focusTitle() } else { draft.dismissKeyboard() }
            }
            .onChange(of: draft.isKeyboardUp) { _, up in
                if titleFocused != up { titleFocused = up }
            }
            .onChange(of: notice) { _, new in
                if let new { AccessibilityNotification.Announcement(new).post() }
            }
            .task(id: overlapping) { await announceOverlapIfChanged() }
            // Debounce only: `.task(id:)` cancels the sleep on every keystroke.
            .task(id: draft.title) {
                try? await _Concurrency.Task.sleep(for: ComposerSuggestionRow.debounce)
                guard !_Concurrency.Task.isCancelled else { return }
                suggestionRow.refresh(query: draft.title, now: .now)
            }
            .sheet(item: $newCategory) { request in
                CategoryEditorSheet(mode: request.mode, catalog: catalog) { category = $0.slug }
            }
        }
        // Full height only; the keyboard is up as soon as the page opens (spec 1.2).
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(ColorRole.raised.color)
    }

    private var page: some View {
        VStack(alignment: .leading, spacing: draft.gap) {
            NewBlockTitleField(draft: $draft, focus: $titleFocused)
            suggestions
            NewBlockCategoryGrid(category: $category, onNewCategory: { newCategory = CategoryEditorRequest(mode: .add) })
            lengthSection
            startSection
            if draft.showsSummary {
                NewBlockSummaryLine(state: summaryState(for: contents), range: range, calendar: calendar)
            }
        }
        .animation(animation, value: draft.gap)
    }

    @ViewBuilder
    private var suggestions: some View {
        NewBlockSuggestionRow(row: suggestionRow, title: draft.title, lastUsed: lastUsed,
                              currentCategory: category, currentMinutes: minutes,
                              onSuggestion: apply, onLastUsed: apply)
    }

    // MARK: Rows and panels

    private var lengthSection: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            NewBlockPickerRow(label: "Length", value: CustomLength.label(minutes),
                              spokenValue: SpokenDuration.text(minutes: minutes),
                              isOpen: draft.openPanel == .length,
                              collapsedHint: "Expands the length picker",
                              openHint: "Collapses the length picker") { toggle(.length) }
            if draft.openPanel == .length {
                LengthRulerPanel(minutes: lengthBinding, limit: limit)
                    .id(Self.lengthID)
                    .transition(reduceMotion ? .identity : .opacity)
            }
        }
    }

    /// 160 pt, up to 320 pt at the accessibility sizes (spec 2.9): the wheel's text grows with
    /// Dynamic Type and 160 would show barely one row.
    @ScaledMetric(relativeTo: .body) private var wheelHeight = NewBlockMetrics.wheelPanelHeight

    private var startSection: some View {
        let wheelCalendar = calendar
        return VStack(alignment: .leading, spacing: Spacing.xs) {
            NewBlockPickerRow(label: "Starts", value: PlanCopy.timeText(start),
                              spokenValue: TimelineSpeech.time(start, calendar: wheelCalendar, locale: locale),
                              isOpen: draft.openPanel == .start,
                              collapsedHint: "Expands the start time picker",
                              openHint: "Collapses the start time picker") { toggle(.start) }
            if draft.openPanel == .start {
                StartTimeWheel(start: start,
                               minimum: NewBlockRange.earliestStart(day: day, calendar: wheelCalendar),
                               maximum: NewBlockRange.latestStart(minutes: minutes, day: day, calendar: wheelCalendar),
                               calendar: wheelCalendar, onChange: setStart)
                    .frame(maxWidth: .infinity)
                    .frame(height: min(wheelHeight, 2 * NewBlockMetrics.wheelPanelHeight))
                    .clipped()
                    .background(ColorRole.controlFill.color, in: RoundedRectangle(cornerRadius: Radius.sheet))
                    .clipShape(RoundedRectangle(cornerRadius: Radius.sheet))
                    .id(Self.startID)
                    .transition(reduceMotion ? .identity : .opacity)
            }
        }
    }

    private func toggle(_ panel: NewBlockDraft.Panel) {
        withAnimation(animation) { draft.toggle(panel) }
    }

    /// One way to set each value (spec 3.4): the ruler, the wheel and the VoiceOver steps all
    /// land here, so the limits cannot differ between them.
    private var lengthBinding: Binding<Int> {
        Binding(get: { minutes }, set: { setMinutes($0) })
    }

    /// Editing the length wins: it is held to the room from the start, and the start stays.
    private func setMinutes(_ wanted: Int) {
        let clamped = NewBlockRange.clampMinutes(wanted, start: start, calendar: calendar)
        if clamped != minutes { minutes = clamped }
        notice = nil
    }

    /// Editing the start wins: it is snapped to 5 and held to the day, and the length stays
    /// (the wheel's own maximum already stops it short of the midnight).
    private func setStart(_ wanted: Date) {
        let clamped = NewBlockRange.clampStart(wanted, minutes: minutes, day: day, calendar: calendar)
        if clamped != start { start = clamped }
        // A later start can leave less room for the same length.
        let fitted = NewBlockRange.clampMinutes(minutes, start: clamped, calendar: calendar)
        if fitted != minutes { minutes = fitted }
        notice = nil
    }

    private func announcePanelOpened() {
        AccessibilityNotification.LayoutChanged().post()
    }

    // MARK: Footer

    private var footer: some View {
        VStack(spacing: Spacing.xs) {
            if let notice {
                Label {
                    Text(notice)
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
                Text(NewBlockDraft.addLabel)
                    .typeRole(.control)
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                    // `PrimaryButtonStyle` adds Spacing.xs above and below, so the pill is 56.
                    .frame(maxWidth: .infinity, minHeight: NewBlockMetrics.addHeight - 2 * Spacing.xs)
            }
            .buttonStyle(.primary)
            .disabled(!draft.canAdd)
            .accessibilityHint(draft.addHint ?? "")
        }
        .padding(.horizontal, Spacing.pageMargin)
        .padding(.vertical, Spacing.xs)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    // MARK: Open

    private func openPage() async {
        #if DEBUG && targetEnvironment(simulator)
        if let text = DemoScenario.composerText { draft.apply(NewBlockDraft.titleAfterEdit(text)) }
        switch DemoScenario.newBlockOpen {
        case "length": draft.toggle(.length)
        case "starts": draft.toggle(.start)
        default: break
        }
        if DemoScenario.newBlockAutoAdd {
            do { try await _Concurrency.Task.sleep(for: .seconds(2)) } catch { return }
            if draft.title.isEmpty { draft.apply(NewBlockDraft.titleAfterEdit("Review notes")) }
            add()
            return
        }
        if DemoScenario.newBlockKeyboardOff { await loadSuggestions(); return }
        #endif
        // First: the keyboard should not wait for anything else. A demo that opens a panel
        // keeps the keyboard down.
        if draft.openPanel == nil { titleFocused = true }
        await loadSuggestions()
    }

    // MARK: Add

    private func add() {
        guard draft.canAdd else { return }
        let title = ComposerTitle.forSubmit(draft.title)
        let inputs = makeInputs()
        let chosen = range
        notice = nil

        // Never write a clash the person has not seen (spec 3.5). `contents` is what the summary
        // line was drawn from; the calendar may have gained a meeting since.
        let fresh = makeContents()
        let shown = overlapping
        let current = NewBlockSummary.state(range: chosen, fixed: Self.meetings(fresh.blockingFixed),
                                            busy: fresh.busy, windowEnd: inputs.window.end)
        if case .overlapsFixed(let now) = current, !NewBlockSummary.newMeetings(shown: shown, fresh: now).isEmpty {
            contents = fresh
            // The line is hidden under the keyboard; lower it so the person can read it.
            titleFocused = false
            if let line = NewBlockSummary.overlapLine(now) {
                AccessibilityNotification.Announcement(line).post()
            }
            // So the debounced announcement does not say it a second time.
            announced = now
            return
        }

        do {
            let result = try planner.addBlock(title: title, range: chosen, categorySlug: category, inputs: inputs)
            draft.markDone()
            onAdded(title, result)
        } catch let refusal as AddBlockRefusal {
            notice = refusal.message ?? Self.saveFailed
        } catch {
            // The planner records nothing when the calendar refuses.
            notice = Self.saveFailed
        }
    }

    private static let saveFailed = "Couldn\u{2019}t save the block to your calendar. Nothing was added. Try again."

    // MARK: Announcements

    /// Debounced 600 ms (spec 5.6) so scrolling the ruler through three meetings speaks the last
    /// state once. Silence is normal for "no overlap".
    private func announceOverlapIfChanged() async {
        let now = overlapping
        guard now != announced else { return }
        try? await _Concurrency.Task.sleep(for: .milliseconds(600))
        guard !_Concurrency.Task.isCancelled else { return }
        announced = now
        if let line = NewBlockSummary.overlapLine(now) {
            AccessibilityNotification.Announcement(line).post()
        }
    }

    // MARK: Suggestions

    private func loadSuggestions() async {
        let loaded = ComposerSources.load(context: context, calendars: calendars, query: draft.title)
        suggestionRow = loaded.row
        lastUsed = NewBlockSuggestionRow.usableLastUsed(in: loaded.history, catalog: catalog)
    }

    /// A suggestion sets the title, category and length through the same setters the pickers use.
    private func apply(_ suggestion: TitleSuggestion) {
        var filled = ComposerDraft(minutes: minutes, category: category)
        filled.apply(suggestion)
        draft.apply(NewBlockDraft.titleAfterEdit(filled.title))
        category = filled.category
        setMinutes(filled.minutes)
        suggestionRow.suppress(forText: draft.title)
    }

    /// "Same as last": category and length, never the title.
    private func apply(_ choice: LastUsedBlock.Choice) {
        category = choice.categorySlug
        setMinutes(choice.minutes)
    }
}
