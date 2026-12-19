import SwiftUI
import SwiftData

/// The whole app, really: one day, what is fixed, what you have blocked, and
/// the actions that fill the rest: tap free time (or "Add a block") to put a block there,
/// add a template ("Add my Workday"), or open the inbox to place a saved task.
struct TodayView: View {
    @Environment(CalendarService.self) private var calendars
    @Environment(\.modelContext) private var context
    @Environment(\.categoryCatalog) private var catalog

    @Query(sort: [SortDescriptor(\TaskItem.sortIndex), SortDescriptor(\TaskItem.createdAt)])
    private var tasks: [TaskItem]
    @Query(sort: \DayTemplate.name) private var templates: [DayTemplate]
    @Query private var assignments: [TemplateAssignment]

    @AppStorage(SettingsKey.dayStartMinute) private var dayStartMinute = SettingsKey.defaultDayStart
    @AppStorage(SettingsKey.dayEndMinute) private var dayEndMinute = SettingsKey.defaultDayEnd
    @AppStorage(SettingsKey.snapMinutes) private var snapMinutes = SettingsKey.defaultSnap
    @AppStorage(SettingsKey.hiddenCalendarIDs) private var hiddenCalendarsRaw = ""
    @AppStorage(SettingsKey.alarmEnabled) private var alarmEnabled = false
    @AppStorage(SettingsKey.alarmMinutesBefore) private var alarmMinutesBefore = 5
    @AppStorage(SettingsKey.skipPlanPreview) private var skipPlanPreview = false
    @AppStorage(SettingsKey.hasSeededTemplates) private var hasSeededTemplates = false
    @AppStorage(SettingsKey.hasSeenStarterTemplatesNote) private var hasSeenStarterNote = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverRunning
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedDate = Date()
    @State private var contents = DayContents()
    /// Whether there is any calendar to plan around; read in `reload()`, not per frame.
    @State private var availability: CalendarAvailability = .ready
    @State private var armedTask: TaskItem?
    @State private var selectedBlock: Block?
    @State private var sheet: Sheet?
    @State private var inboxDetent: PresentationDetent = .medium
    @State private var banner: PlanBanner?
    /// Held while the plan sheet dismisses, then shown, so the sheet's own animation does not
    /// swallow the first moments of a message the user needs to read.
    @State private var pendingBanner: PlanBanner?
    /// Q7, path B: decided in `PlanSheet.onWritten`, where the result is in hand, and acted on in
    /// `showPendingBanner()` once the plan sheet is gone (the inbox shares the `sheet` item).
    @State private var opensInboxAfterPlanSheet = false
    /// The preview the plan sheet opens with.
    @State private var planDraft: StampPreview?
    @State private var now = Date()
    /// Nil until first computed, so the first load is never announced (issue #7).
    @State private var streak: StreakSummary?
    @State private var isConfirmingClear = false
    /// The New block sheet, when it is up. Its own item rather than a case of `Sheet`, which has
    /// no payload to carry the start time. Never set while `sheet` or `selectedBlock` is: two
    /// `.sheet(item:)` on one view are not reliably presented together.
    @State private var newBlockRequest: NewBlockRequest?
    /// Bumped when a tap on free time opens the sheet, to fire the light haptic the drag uses.
    @State private var tapFeedback = 0
    /// The outcome haptic for place, Add my Workday, Place all and a sheet Save that overlaps.
    /// Bumped by the actions themselves, never by a background `reload()`.
    @State private var planFeedback = PlanFeedback()
    /// Set by the block sheet's Save when the saved range overlaps a meeting, fired once the sheet
    /// has gone, so the buzz is not spent under a sheet that is still animating out.
    @State private var savedOverlappingMeeting = false

    private let clock = Timer.publish(every: 30, on: .main, in: .common).autoconnect()
    private var calendar: Calendar { .current }

    /// The tray height that leaves the timeline usable while a task is armed.
    private static let armedDetent = PresentationDetent.height(112)

    private enum Sheet: String, Identifiable {
        case inbox, templates, settings, plan
        var id: String { rawValue }
    }

    /// What the banner timer is waiting on. A new key restarts the wait, which is how pausing
    /// (and resuming with a full lifetime) works.
    private struct BannerTimerKey: Hashable {
        let id: UUID?
        let isPaused: Bool
    }

    // MARK: Derived state

    private var window: TimeRange {
        DaySchedule.window(for: selectedDate,
                           startMinute: dayStartMinute,
                           endMinute: effectiveDayEnd,
                           calendar: calendar)
    }

    /// The part of the window still ahead of you.
    ///
    /// Planning is always forward-looking: counting this morning's elapsed
    /// hours as "free", or offering them as slots, is just wrong by lunchtime. On a day that has
    /// passed it is empty, so the tap, Fill day and Place all refuse it without a special case.
    private var plannableWindow: TimeRange {
        DaySchedule.plannableWindow(window: window, selectedDate: selectedDate, now: now, calendar: calendar)
    }

    /// Before today, by the same clock `plannableWindow` uses (`now`, which the demo pins).
    private var isPastDay: Bool {
        calendar.startOfDay(for: selectedDate) < calendar.startOfDay(for: now)
    }

    /// Free stretches a block can start in. 15 minutes is the shortest block a tap creates.
    private var openGaps: [TimeRange] {
        DaySchedule.gaps(busy: contents.busy, within: plannableWindow,
                         minimumDuration: DaySchedule.minimumTapDuration)
    }

    /// Where "Add a block" puts the block: the first free quarter hour, never an overlap. Nil
    /// means the day is full, and the button says so instead of inventing a time.
    private var firstFreeSlot: (start: Date, room: TimeInterval)? {
        DaySchedule.firstFreeSlot(busy: contents.busy, plannableWindow: plannableWindow,
                                  snapMinutes: snapMinutes, calendar: calendar)
    }

    /// Whether anything else owns the screen. A free-time tap or "Add a block" while armed, or
    /// while any sheet is up, does nothing (spec 2.3).
    private var canOpenNewBlock: Bool {
        armedTask == nil && sheet == nil && selectedBlock == nil && newBlockRequest == nil
    }

    /// Blocks whose token is gone, so Blockey can no longer tell whether they
    /// came from a task. Theirs is the one case "back to the inbox" cannot
    /// honour, and the only way work is lost for good.
    ///
    /// Only blocks the clear will actually delete count: a block Blockey cannot edit survives it.
    private var untaggedBlocks: Int {
        contents.blocks.filter { $0.isEditable && $0.token == nil }.count
    }

    /// What "Clear the day" deletes. Blocks Blockey cannot edit survive it, so they are not counted.
    private var editableBlockCount: Int {
        contents.blocks.filter(\.isEditable).count
    }

    private var clearWarning: String {
        let promise = "Anything you placed from the inbox goes back to the inbox."
        guard untaggedBlocks > 0 else { return promise }
        return promise + " " + PlanCopy.untaggedLoss(count: untaggedBlocks)
    }

    private var visibleRange: TimeRange {
        var start = window.start
        var end = window.end
        for range in contents.busy {
            start = min(start, range.start)
            end = max(end, range.end)
        }
        // Always keep the current moment on screen when looking at today,
        // otherwise late-evening planning happens below the fold.
        if isToday {
            start = min(start, now)
            end = max(end, now.addingTimeInterval(1800))
        }
        return TimeRange(start: calendar.flooredToHour(start), end: calendar.ceiledToHour(end))
    }

    private var hiddenCalendarIDs: Set<String> {
        Set(hiddenCalendarsRaw.split(separator: "\n").map(String.init))
    }

    private var openTasks: [TaskItem] { tasks.filter { !$0.isDone } }

    /// Gaps big enough for the armed task, and still ahead of you.
    private var candidateGaps: [TimeRange] {
        guard let armedTask else { return [] }
        return DaySchedule.gaps(busy: contents.busy,
                                within: plannableWindow,
                                minimumDuration: armedTask.duration)
    }

    private var longestFreeStretch: TimeInterval {
        DaySchedule.gaps(busy: contents.busy, within: plannableWindow)
            .map(\.duration).max() ?? 0
    }

    private var templateForToday: DayTemplate? {
        let weekday = calendar.component(.weekday, from: selectedDate)
        guard let id = assignments.first(where: { $0.weekday == weekday })?.templateID else { return nil }
        return templates.first { $0.id == id }
    }

    private var isToday: Bool { calendar.isDateInToday(selectedDate) }

    /// Shown while `CalendarService.setupProblem` is set, so every path that hit it is caught,
    /// including the three that swallow the error. Either button, or a swipe away, clears it.
    private var setupAlertBinding: Binding<Bool> {
        Binding(get: { calendars.setupProblem != nil },
                set: { if !$0 { calendars.acknowledgeSetupProblem() } })
    }

    /// Why the planning window cannot be used, nil when it can (ADR 009 decision 2).
    private var windowProblem: DaySchedule.WindowProblem? {
        DaySchedule.windowProblem(startMinute: dayStartMinute, endMinute: effectiveDayEnd)
    }

    /// The stored end, with a pre-E8 "12:00 AM" (stored as 0) read as midnight (1440).
    private var effectiveDayEnd: Int { DaySchedule.effectiveEndMinute(stored: dayEndMinute) }

    private var weekdayName: String {
        selectedDate.formatted(.dateTime.weekday(.wide))
    }

    /// "today", "tomorrow" or "Monday", for use after "for".
    private var dayPhrase: String {
        StampPreview.dayPhrase(for: selectedDate, now: now, calendar: calendar)
    }

    /// Whether a banner timer should hold still: under VoiceOver (the banner stays until it is
    /// dismissed), and while a sheet other than the inbox covers the banner (Q7). The inbox
    /// shows its own copy, so it does not pause. The New block sheet covers it too.
    private var isBannerTimerPaused: Bool {
        #if DEBUG && targetEnvironment(simulator)
        if DemoScenario.holdsBanner { return true }
        #endif
        return voiceOverRunning || selectedBlock != nil || newBlockRequest != nil
            || (sheet != nil && sheet != .inbox)
    }

    /// The first-launch card: only for people who were handed the sample templates and have
    /// not answered it, while Workday still exists to be shown. Not on a day that has passed:
    /// it sells "add it to a day", which that day no longer accepts, and it would sit above
    /// "This day has passed."
    ///
    /// At accessibility sizes it also stays away while the day is empty: the empty-day card
    /// explains the same thing and needs the room, and with both up only a sliver of it showed.
    private var showsStarterCard: Bool {
        hasSeededTemplates && !hasSeenStarterNote && armedTask == nil && !isPastDay
            && !(typeSize.isAccessibilitySize && contents.isEmpty)
            && templates.contains { $0.name == "Workday" }
    }

    /// Whether Fill day would place anything. First-fit goes task by task, so if no task fits
    /// on its own against the day as it stands, none fits at all.
    private var fillFitCount: Int {
        openTasks.filter { task in
            !DaySchedule.gaps(busy: contents.busy, within: plannableWindow,
                              minimumDuration: task.duration).isEmpty
        }.count
    }

    // MARK: Body

    var body: some View {
        NavigationStack {
            timeline
                .navigationTitle("")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { toolbarContent }
                .safeAreaInset(edge: .top, spacing: 0) { dayHeader }
                // An inset rather than an overlay: the scroll view then reserves
                // room for the bar, instead of hiding the last hour behind it.
                .safeAreaInset(edge: .bottom, spacing: 0) { actionArea }
        }
        .sheet(item: $sheet, onDismiss: showPendingBanner) { destination in
            switch destination {
            case .inbox:
                InboxTray(
                    tasks: openTasks,
                    onArm: { task in
                        armedTask = task
                        // Shrink rather than dismiss: re-opening the tray for
                        // every task is the single biggest cost in the morning
                        // pass, and the timeline stays reachable behind it.
                        withAnimation { inboxDetent = Self.armedDetent }
                    },
                    onFillDay: fillDay,
                    banner: banner,
                    onUndo: undoBanner,
                    onDismissBanner: dismissBanner,
                    isCompact: inboxDetent == Self.armedDetent,
                    placeAllTitle: PlanCopy.placeAllTitle(count: openTasks.count, fitting: fillFitCount,
                                                          dayPhrase: dayPhrase),
                    canFill: fillFitCount > 0,
                    fillReason: PlanCopy.placeAllReason(isToday: isToday, dayPhrase: dayPhrase)
                )
                .presentationDetents([Self.armedDetent, .medium, .large], selection: $inboxDetent)
                // Opaque: the default sheet material let the timeline bleed through at the medium
                // detent. `canvas` is the surface the ink pairs were measured against.
                .presentationBackground(ColorRole.canvas.color)
                .presentationBackgroundInteraction(.enabled(upThrough: .medium))
            case .templates:
                TemplatesView()
            case .settings:
                SettingsView()
            case .plan:
                if let draft = planDraft {
                    PlanSheet(initial: draft,
                              template: templateForToday.map { StampTemplate($0) },
                              inputs: planInputs,
                              openTasks: openTasks,
                              ownBlocks: contents.blocks,
                              onWritten: { result in
                                  reload()
                                  // The starter card's job ("add it with one tap") is done.
                                  hasSeenStarterNote = true
                                  pendingBanner = stampBanner(result)
                                  planFeedback.fire(PlanFeedback.kind(isWarning: stampBanner(result).isWarning))
                                  // `sheet` is still `.plan` here, which is the sheet that just
                                  // wrote, so it does not count as "another sheet".
                                  opensInboxAfterPlanSheet = shouldOpenInbox(after: result)
                                  sheet = nil
                              },
                              onEditTemplate: { sheet = .templates },
                              onTryTomorrow: { shiftDay(1) })
                }
            }
        }
        .sheet(item: $selectedBlock, onDismiss: {
            if savedOverlappingMeeting {
                savedOverlappingMeeting = false
                planFeedback.fire(.warning)
            }
        }) { block in
            BlockDetailSheet(
                block: block,
                blockingFixed: blockingFixed(forSheetOn: block),
                calendar: calendar,
                onSave: { title, range, category in saveBlock(block, title: title, range: range, category: category) },
                onDelete: { perform { try calendars.delete(block) } },
                onReturnToInbox: { returnToInbox(block) }
            )
            // Detents live in the sheet (medium and large, large only at accessibility sizes).
            .presentationBackground(ColorRole.canvas.color)
        }
        .sheet(item: $newBlockRequest, onDismiss: showPendingBanner) { request in
            NewBlockSheet(request: request,
                          dayLabel: isToday ? "Today" : weekdayName,
                          dayPhrase: dayPhrase,
                          // Nobody chose a category, so not one that is archived
                          // ("not offered for new work", UI spec 1.2).
                          defaultCategory: catalog.defaultSlugForNewWork,
                          makeInputs: { planInputs },
                          onAdded: newBlockAdded)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: tapFeedback)
        .sensoryFeedback(trigger: planFeedback) { _, new in new.kind.feedback }
        .confirmationDialog("Clear \(editableBlockCount) block\(editableBlockCount == 1 ? "" : "s")?",
                            isPresented: $isConfirmingClear, titleVisibility: .visible) {
            Button("Clear the day", role: .destructive) { clearDay() }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text(clearWarning)
        }
        .task {
            // Starter templates are seeded in BlockeyApp.init, before the first frame (ADR 009).
            #if DEBUG && targetEnvironment(simulator)
            DemoScenario.syncInvertedWindow()
            if let pinned = DemoScenario.overrideNow { now = pinned }
            if DemoScenario.isRequested {
                DemoScenario.apply(calendars: calendars, context: context, on: selectedDate)
            }
            if let offset = DemoScenario.dayOffset,
               let moved = calendar.date(byAdding: .day, value: offset, to: selectedDate) {
                selectedDate = moved
            }
            #endif
            reload()
            scheduleSigningReminder()
            #if DEBUG && targetEnvironment(simulator)
            if DemoScenario.forcesSetupProblem { calendars.demoRaiseSetupProblem() }
            if DemoScenario.shouldStamp {
                try? await _Concurrency.Task.sleep(for: .milliseconds(600))
                demoStamp()
            }
            if DemoScenario.wantsPlanSheet {
                // The template query has not landed yet on a cold launch without `-blockeyStamp`.
                try? await _Concurrency.Task.sleep(for: .milliseconds(600))
                demoOpenPlanSheet()
            }
            if DemoScenario.wantsSettings { sheet = .settings }
            if DemoScenario.wantsTemplates { sheet = .templates }
            if DemoScenario.wantsArmed {
                try? await _Concurrency.Task.sleep(for: .milliseconds(800))
                armedTask = openTasks.first
            }
            if let title = DemoScenario.openBlockTitle {
                try? await _Concurrency.Task.sleep(for: .milliseconds(800))
                selectedBlock = contents.blocks.first { $0.title == title }
            }
            if DemoScenario.wantsInbox {
                inboxDetent = .medium
                sheet = .inbox
            }
            if DemoScenario.wantsNewBlock {
                try? await _Concurrency.Task.sleep(for: .milliseconds(800))
                openNewBlockFromBar()
            }
            if DemoScenario.wantsStickyBanner {
                // A failure that offers Undo, shown without having to make one happen.
                let record = UndoRecord(inputs: planInputs, created: [], insertedTaskIDs: [UUID()])
                withAnimation {
                    banner = PlanBanner(text: "Added 2 blocks. 1 could not be saved and is back in your inbox.",
                                        isWarning: true, undo: record)
                }
                if DemoScenario.dismissesStickyBanner {
                    try? await _Concurrency.Task.sleep(for: .seconds(3))
                    dismissBanner()
                }
            }
            #endif
        }
        // Once per banner id. Announcing from the banner view would repeat it whenever the
        // inbox tray, which shows a copy, opens.
        .onChange(of: banner?.id) { _, _ in
            if let banner { AccessibilityNotification.Announcement(banner.text).post() }
        }
        .task(id: BannerTimerKey(id: banner?.id, isPaused: isBannerTimerPaused)) {
            guard let current = banner, !isBannerTimerPaused else { return }
            guard let lifetime = current.lifetime else { return }   // sticky: stays until dismissed
            try? await _Concurrency.Task.sleep(for: .seconds(lifetime))
            guard !_Concurrency.Task.isCancelled else { return }
            withAnimation { if banner?.id == current.id { banner = nil } }
        }
        .onChange(of: selectedDate) { _, _ in reload() }
        // Hiding or showing a calendar in Settings changes both the day and `availability`.
        .onChange(of: hiddenCalendarsRaw) { _, _ in reload() }
        .alert(PermissionCopy.noCalendarAlertTitle, isPresented: setupAlertBinding) {
            // Lands on Blockey's own page in Settings, not on calendar accounts. The owner's
            // acceptance asks for this button; whether it helps is device check D2 (ADR 009).
            Button(PermissionCopy.openSettings) {
                calendars.acknowledgeSetupProblem()
                SystemSettings.open()
            }
            Button(PermissionCopy.alertDismiss, role: .cancel) { calendars.acknowledgeSetupProblem() }
        } message: {
            Text(PermissionCopy.noCalendarAlertMessage)
        }
        .onChange(of: calendars.revision) { _, _ in reload() }
        .onReceive(clock) { tick in
            #if DEBUG && targetEnvironment(simulator)
            if DemoScenario.overrideNow != nil { return }
            #endif
            now = tick
            refreshStreak()
        }
    }

    // MARK: Header

    /// The day's name. The streak used to sit beside it; the owner moved it to the top left of the
    /// navigation bar, directly under the status bar clock (see `toolbarContent`), so this line
    /// is only the title again.
    private var titleLine: some View {
        let day = isToday ? "Today" : selectedDate.formatted(.dateTime.weekday(.wide))
        return Text(day)
            .typeRole(.dayTitle)
            // Stand-in until E5b (#29) builds the adjustable day element: the title carries the
            // spoken summary and the visual summary row is hidden, so there is one stop either way.
            .accessibilityLabel(day)
            .accessibilityValue(TimelineSpeech.spokenSummary(summaryLine))
            .accessibilityAddTraits(.isHeader)
    }

    /// Not a button. Colour is never the only signal: the symbol and the words differ by state.
    private func streakLabel(_ badge: StreakCopy.Badge) -> some View {
        let isActive: Bool = { if case .active = badge { return true } else { return false } }()
        return Label {
            Text(badge.text)
                .foregroundStyle((isActive ? ColorRole.inkPrimary : .inkSecondary).color)
        } icon: {
            // Ink, not orange (owner question A1): chrome stays ink, and filled versus outline
            // plus the words already carry active versus at risk.
            Image(systemName: isActive ? "flame.fill" : "flame")
                .foregroundStyle((isActive ? ColorRole.inkPrimary : .inkSecondary).color)
        }
        .typeRole(.label)
        .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
        .fixedSize(horizontal: false, vertical: true)
        .contentTransition(.opacity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(badge.accessibility)
    }

    /// Recomputed wherever it can change: reload (every add path calls it), and the day tick.
    private func refreshStreak() {
        let old = streak
        let new = StreakStore(context: context, calendar: calendar).summary(now: now)
        guard new != old else { return }
        if reduceMotion {
            streak = new
        } else {
            withAnimation(.easeInOut(duration: 0.25)) { streak = new }
        }
        if voiceOverRunning, StreakCopy.shouldAnnounce(from: old, to: new) {
            AccessibilityNotification.Announcement(StreakCopy.incrementAnnouncement(new.current)).post()
        }
    }

    private var dayHeader: some View {
        VStack(spacing: 0) {
            if typeSize.isAccessibilitySize { accessibilityHeaderRows } else { defaultHeaderRow }
            if !contents.allDay.isEmpty { allDayBanner }
            // At accessibility sizes the notice scrolls with the timeline instead (`stateNotices`
            // is passed to the canvas): pinned, it would cost a third of the screen.
            if !typeSize.isAccessibilitySize { stateNotices }
            // The token, not the system Divider, so the rule matches every other edge.
            Rectangle()
                .fill(ColorRole.hairline.color)
                .frame(height: Stroke.hairline)
        }
        // Chrome follows the canvas cap (tokens section 1): past accessibility1 the header would
        // take a quarter of the screen. The action area and the sheets still scale fully.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .background(.bar)
    }

    /// A 44 x 44 target around a glyph that is capped at xxxLarge, so it cannot balloon.
    private func dayChevron(_ symbol: String, label: String, shift delta: Int) -> some View {
        Button { shiftDay(delta) } label: {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .foregroundStyle(ColorRole.inkPrimary.color)
                .frame(width: Spacing.minTap, height: Spacing.minTap)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var todayButton: some View {
        Button { goToToday() } label: {
            Text("Today").typeRole(.control).capsuleMinimumTap()
        }
        .buttonStyle(.secondary)
        .controlSize(.small)
    }

    /// No horizontal padding on the chevron side: the 44pt frames start at the screen edge, so the
    /// visible glyph (about 10pt wide, centred) lands at the 16pt margin rather than 33pt in.
    private var defaultHeaderRow: some View {
        HStack(spacing: Spacing.sm) {
            dayChevron("chevron.left", label: "Previous day", shift: -1)

            VStack(alignment: .leading, spacing: 0) {
                titleLine
                Text(summaryLine)
                    .typeRole(.supporting)
                    .lineLimit(2)
                    .accessibilityHidden(true)
            }
            Spacer()

            if !isToday { todayButton }
            dayChevron("chevron.right", label: "Next day", shift: 1)
        }
        .padding(.vertical, Spacing.xxs)
    }

    /// Accessibility sizes: the title row carries both chevrons, the summary gets the full width
    /// and wraps (the narrow column between two 44pt chevrons is what used to cut it off), and the
    /// Today button takes a third row. An `if` rather than `AnyLayout`, because the chevrons move
    /// to a different row.
    private var accessibilityHeaderRows: some View {
        VStack(alignment: .leading, spacing: Spacing.xxs) {
            HStack(spacing: 0) {
                titleLine.padding(.leading, Spacing.pageMargin)
                Spacer()
                dayChevron("chevron.left", label: "Previous day", shift: -1)
                dayChevron("chevron.right", label: "Next day", shift: 1)
            }
            Text(summaryLine)
                .typeRole(.supporting)
                .lineLimit(nil)
                .accessibilityHidden(true)
                // Without this the stack clamps the text before it wraps, as the streak and the
                // banner already guard against.
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Spacing.pageMargin)
            if !isToday {
                todayButton.padding(.horizontal, Spacing.pageMargin)
            }
        }
        .padding(.vertical, Spacing.xxs)
    }

    /// Why the day looks the way it does: an unusable window, or no calendar to plan around. A
    /// condition, not the result of an action, so these are persistent rows and not a banner. The
    /// window comes first: it explains why nothing can be planned.
    @ViewBuilder
    private var stateNotices: some View {
        if windowProblem != nil {
            // A button, because the fix is one tap away: it opens Blockey's own Settings sheet.
            stateNotice(PermissionCopy.invalidWindow, symbol: "exclamationmark.triangle.fill",
                        tint: .warning, action: { sheet = .settings })
        }
        if let text = PermissionCopy.availabilityMessage(for: availability) {
            stateNotice(text, symbol: "info.circle", tint: .inkSecondary)
        }
    }

    private var summaryLine: String {
        let free = openGaps.reduce(0) { $0 + $1.duration }
        let hours = free / 3600
        let freeText = hours >= 1
            ? String(format: "%.0fh free", hours.rounded())
            : "\(Int(free / 60)) min free"

        // An unusable window has no free time to report and nothing to fill; the notice says why.
        if windowProblem != nil {
            let count = contents.blocks.count
            return count == 0 ? "Nothing blocked" : "\(count) block\(count == 1 ? "" : "s")"
        }
        // A day that has passed has no plannable time, so "0 min free" would be noise, and
        // "add your Workday" advice would point at something the day no longer accepts.
        if contents.blocks.isEmpty, !contents.fixed.isEmpty, let template = templateForToday, !isPastDay {
            return "Your meetings are in. Add your \(template.name) to fill the rest."
        }
        if contents.blocks.isEmpty {
            return isPastDay ? "Nothing blocked" : "Nothing blocked · \(freeText)"
        }
        let count = contents.blocks.count
        let blocksText = "\(count) block\(count == 1 ? "" : "s")"
        return isPastDay ? blocksText : "\(blocksText) · \(freeText)"
    }

    /// A persistent explanation of why the day looks the way it does (no calendars, all hidden,
    /// an unusable window). Symbol and words together: colour is never the only signal.
    private func stateNotice(_ text: String, symbol: String, tint: ColorRole,
                             action: (() -> Void)? = nil) -> some View {
        let row = HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            Image(systemName: symbol)
                .font(.footnote)
                .foregroundStyle(tint.color)
                .accessibilityHidden(true)
            Text(text)
                .typeRole(.supporting)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if action != nil {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(ColorRole.inkTertiary.color)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, Spacing.pageMargin)
        .padding(.bottom, Spacing.xs)
        return Group {
            if let action {
                Button(action: action) { row.frame(minHeight: Spacing.minTap).contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .accessibilityHint("Opens Blockey\u{2019}s Settings")
            } else {
                row.accessibilityElement(children: .combine)
            }
        }
    }

    private var allDayBanner: some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: "calendar").font(.footnote)
            Text(contents.allDay.map(\.title).joined(separator: " · "))
                .typeRole(.supporting)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
            Spacer()
        }
        .foregroundStyle(ColorRole.inkSecondary.color)
        // One element: "All day, Holiday and Exam week". The icon says nothing a listener needs.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(TimelineSpeech.allDayLabel)
        .accessibilityValue(TimelineSpeech.allDayValue(titles: contents.allDay.map(\.title)))
        .padding(.horizontal, Spacing.pageMargin)
        .padding(.bottom, Spacing.xs)
    }

    // MARK: Timeline

    private var timeline: some View {
        TimelineCanvas(
            // At accessibility sizes the notices scroll away with the day instead of being pinned.
            header: typeSize.isAccessibilitySize ? AnyView(stateNotices.padding(.top, Spacing.xs)) : nil,
            visible: visibleRange,
            window: window,
            blocks: contents.blocks,
            fixed: contents.fixed,
            blockingFixed: contents.blockingFixed,
            day: selectedDate,
            candidateGaps: candidateGaps,
            // The candidate slots speak for themselves while armed.
            openGaps: armedTask == nil && !isPastDay ? openGaps : [],
            armedDuration: armedTask?.duration,
            armedTitle: armedTask?.title,
            now: now,
            snapMinutes: snapMinutes,
            calendar: calendar,
            onSelectBlock: { if armedTask == nil { selectedBlock = $0 } },
            onPlace: { place(armedTask, at: $0) },
            onTapFreeTime: tapFreeTime,
            onMove: { block, range in
                // The gate again, here at the write: a drag or a resize may overlap a meeting but
                // may not create a midnight crossing.
                guard !ManualEdit.crossesMidnightByEdit(original: block.range, proposed: range,
                                                        calendar: calendar) else { return false }
                // True only when the write happened: the canvas fires the drop haptic on that.
                return perform { try calendars.update(block, range: range) }
            }
        )
        // Canvas text and the geometry that holds it stop growing at accessibility1 (tokens section
        // 1, E4 owner decision). Applied once, here on the call, so the canvas reads the capped
        // size from the environment and the grid and the text cap together; past it the block
        // sheet and VoiceOver carry the reading. Before `emptyDayCard` on purpose: the card, the
        // sheets and the action area keep scaling to accessibility5.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .overlay { emptyDayCard }
    }

    /// Shown only when the day is genuinely blank. With meetings present the
    /// ruler is already doing useful work and a card would be in the way.
    @ViewBuilder
    private var emptyDayCard: some View {
        // Not on a day that has passed: the card sells actions the day no longer accepts.
        if contents.isEmpty && armedTask == nil && !isPastDay {
            VStack(spacing: Spacing.xs) {
                // Hidden at accessibility sizes so the card fits above the bar.
                if !typeSize.isAccessibilitySize {
                    EmojiIllustration(emoji: "\u{1F5D3}\u{FE0F}", symbolName: "calendar")
                        .padding(.bottom, Spacing.xxs)
                }
                if let template = templateForToday {
                    Text("Nothing planned yet")
                        .typeRole(.screenTitle)
                    Text("Add your \(template.name) for a ready-made day, then tap any free time to add more.")
                        .typeRole(.supporting)
                        .multilineTextAlignment(.center)
                    Button { sheet = .templates } label: {
                        Text("See what\u{2019}s in \(template.name)").typeRole(.control)
                    }
                        .buttonStyle(.secondary)
                        .padding(.top, Spacing.xxs)
                } else {
                    Text("No template for \(weekdayName)s yet")
                        .typeRole(.screenTitle)
                    Text("A template is your usual day. Set one up and every \(weekdayName) takes one tap.")
                        .typeRole(.supporting)
                        .multilineTextAlignment(.center)
                    Text("Or tap any free time to add a block.")
                        .typeRole(.supporting)
                        .multilineTextAlignment(.center)
                    Button { sheet = .templates } label: {
                        Text("Set up a template").typeRole(.control)
                    }
                        .buttonStyle(.secondary)
                        .padding(.top, Spacing.xxs)
                }
            }
            .padding(Spacing.lg)
            .frame(maxWidth: 320)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Radius.sheet))
            .cardEdge(radius: Radius.sheet)
            .padding(.horizontal, Spacing.xl)
        }
    }

    // MARK: Action area

    private var actionArea: some View {
        VStack(spacing: Spacing.xs) {
            if showsStarterCard { starterCard }
            // The inbox tray shows its own copy, so VoiceOver never meets two Undo buttons.
            if sheet != .inbox { bannerView }
            if let armedTask {
                armedBar(for: armedTask)
            } else {
                defaultBar
            }
        }
        .padding(.horizontal, Spacing.pageMargin)
        .padding(.vertical, Spacing.xs)
        .background(.bar)
    }

    private func armedBar(for task: TaskItem) -> some View {
        let fits = !candidateGaps.isEmpty
        // Two 44pt capsules plus the icon leave about 115pt for "Nowhere to put ..." in a 361pt bar,
        // so the no-fit variant, and everything at accessibility sizes, puts the buttons on a
        // second row. The fits variant has one button and keeps a single row.
        let stacked = !fits || typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xs))
            : AnyLayout(HStackLayout(spacing: Spacing.sm))
        return layout {
            HStack(spacing: Spacing.sm) {
                Image(systemName: fits ? "hand.tap.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle((fits ? ColorRole.accent : .warning).color)
                VStack(alignment: .leading, spacing: 0) {
                    Text(fits ? "Tap a slot for “\(task.title)”" : "Nowhere to put “\(task.title)”")
                        .typeRole(.control)
                        .lineLimit(stacked ? nil : 2)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(fits
                         ? "\(candidateGaps.count) slot\(candidateGaps.count == 1 ? "" : "s") fit \(task.estimatedMinutes) min"
                         : "The longest free stretch is \(Int(longestFreeStretch / 60)) min.")
                        .typeRole(.supporting)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !stacked { Spacer(minLength: Spacing.xxs) }
            }
            // At accessibility sizes two capsules no longer fit side by side ("Tomorrow" broke
            // mid-word), so they stack, trailing aligned.
            let buttons = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .trailing, spacing: Spacing.xs))
                : AnyLayout(HStackLayout(spacing: Spacing.xs))
            HStack(spacing: 0) {
                if stacked { Spacer(minLength: 0) }
                buttons {
                    // A dead end otherwise: the app knows the day is full and would
                    // offer nothing but retreat.
                    if !fits {
                        armedButton("Tomorrow") { shiftDay(1) }
                    }
                    armedButton("Cancel") { disarm() }
                }
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Radius.card))
        .cardEdge(radius: Radius.card)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func armedButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).typeRole(.control).lineLimit(1).capsuleMinimumTap()
        }
        .buttonStyle(.secondary)
        .controlSize(.small)
    }

    @ViewBuilder
    private var defaultBar: some View {
        if isPastDay { pastDayBar } else { plannableBar }
    }

    /// Add a block (the way in when you do not want to aim at the timeline) beside the template.
    /// Stacked at accessibility sizes, where the two buttons cannot share a line.
    @ViewBuilder
    private var plannableBar: some View {
        let slot = firstFreeSlot
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Spacing.xs))
            : AnyLayout(HStackLayout(spacing: Spacing.xs))
        VStack(spacing: Spacing.xs) {
            // With an unusable window there is no "free time" to run out of; the notice explains.
            if slot == nil && windowProblem == nil { noFreeTimeLine }
            layout {
                Button {
                    openNewBlockFromBar()
                } label: {
                    Label("Add a block", systemImage: "plus")
                        .typeRole(.control)
                        .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.primary)
                .disabled(slot == nil)
                .accessibilityHint(windowProblem != nil
                                   ? "Check the planning window in Blockey\u{2019}s Settings" : "")

                Button {
                    addTemplate()
                } label: {
                    // An HStack rather than a Label: a Label ignores `multilineTextAlignment`
                    // for its title, so the second line at AX sizes hung under the icon.
                    HStack(spacing: Spacing.xs) {
                        Image(systemName: "square.stack.3d.up.fill")
                            .accessibilityHidden(true)
                        Text(templateForToday.map { "Add my \($0.name)" } ?? "Set up a template")
                            .multilineTextAlignment(.center)
                    }
                    .typeRole(.control)
                    .lineLimit(typeSize.isAccessibilitySize ? 3 : 1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.secondary)
            }
        }
        .controlSize(.large)
    }

    /// Full day: no 15 minute gap is left. Today also gets a way forward, because the app knows
    /// the day is full and would otherwise offer nothing but a disabled button.
    private var noFreeTimeLine: some View {
        // Stacked at accessibility sizes, like the bar below it: the sentence and the button
        // cannot share a line there.
        let stacked = typeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xs))
            : AnyLayout(HStackLayout(spacing: Spacing.xs))
        return layout {
            Text(PlanCopy.noFreeTime(dayPhrase: dayPhrase))
                .typeRole(.supporting)
                .fixedSize(horizontal: false, vertical: true)
            if !stacked { Spacer(minLength: Spacing.xs) }
            if isToday {
                Button { shiftDay(1) } label: {
                    // A text-only button needs a symbol or shape (tokens 4.4).
                    HStack(spacing: Spacing.xxs) {
                        Text("Try tomorrow")
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .accessibilityHidden(true)
                    }
                    .typeRole(.control)
                    .foregroundStyle(ColorRole.inkPrimary.color)
                    .frame(minHeight: Spacing.minTap)
                    .contentShape(Rectangle())
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A day that has passed takes no new blocks. "Add my Workday" is hidden here on purpose,
    /// though no longer because it is the one path that could write into the past: the planner
    /// now refuses to stamp such a day (`StampRefusal.dayHasPassed`). A button that can only
    /// answer "nothing was added" is noise, so the view still does not offer it.
    private var pastDayBar: some View {
        VStack(spacing: Spacing.xs) {
            Text(PlanCopy.dayHasPassed).typeRole(.supporting)
            Button {
                goToToday()
            } label: {
                Text("Back to today")
                    .typeRole(.control)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.primary)
            .controlSize(.large)
        }
    }

    @ViewBuilder
    private var bannerView: some View {
        if let banner {
            PlanBannerView(banner: banner,
                           onUndo: undoBanner,
                           onDismiss: dismissBanner,
                           onAction: { openInboxFromBanner() })
        }
    }

    private var starterCard: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("We added a sample Workday for Mon\u{2013}Fri.")
                .typeRole(.chipTitle)
                .accessibilityAddTraits(.isHeader)
                .fixedSize(horizontal: false, vertical: true)
            Text("Add it to a day with one tap. Change it any time.")
                .typeRole(.supporting)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: Spacing.sm) {
                Button { hasSeenStarterNote = true } label: { Text("Keep").typeRole(.control) }
                    .buttonStyle(.secondary)
                    .controlSize(.large)
                    .accessibilityHint("Hides this note")
                Button {
                    hasSeenStarterNote = true
                    // The list, not the Workday editor (Q4): the editor needs a navigation
                    // push the sheet cannot be handed yet.
                    sheet = .templates
                } label: { Text("Edit").typeRole(.control) }
                .buttonStyle(.secondary)
                .controlSize(.large)
                .accessibilityHint("Opens your templates")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Spacing.md)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Radius.card))
        .cardEdge(radius: Radius.card)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        // Top left, directly under the status bar clock. Today only, and only when there is a
        // streak to show (`StreakCopy.badge` is nil for none or broken). Not a button, so it
        // takes no tap target from the bar.
        // The condition sits outside the item so a day with no streak adds no item at all, not an
        // empty glass capsule (only a device can confirm the capsule is gone).
        if isToday, let badge = streak.flatMap(StreakCopy.badge(for:)) {
            ToolbarItem(placement: .topBarLeading) {
                // A navigation bar shows a Label as its icon only. The words carry the state
                // (colour is never the only signal), so ask for both.
                streakLabel(badge).labelStyle(.titleAndIcon)
                    // The bar sizes a leading item for an icon and truncates the words to an
                    // ellipsis; let it take the width the text needs. At accessibility sizes
                    // shrink instead, so a long label cannot push the trailing buttons off.
                    .fixedSize(horizontal: true, vertical: true)
                    .minimumScaleFactor(typeSize.isAccessibilitySize ? 0.6 : 1)
                    // Capped with the header (tokens section 1, open question A3).
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
        }
        // Beside More, in the slot the old `+` left. In the bar and not in a menu, so the count
        // is always visible and "never opened it" can be judged by the badge alone.
        ToolbarItem(placement: .topBarTrailing) {
            Button {
                // Already open means inert: the tray is on top of this button anyway.
                guard sheet != .inbox else { return }
                inboxDetent = .medium
                sheet = .inbox
            } label: {
                HStack(spacing: Spacing.xxs) {
                    Image(systemName: InboxBadge.symbol(count: openTasks.count))
                    if let count = InboxBadge.countText(openTasks.count) {
                        Text(count).typeRole(.label)
                    }
                }
                .foregroundStyle(ColorRole.inkPrimary.color)
                .frame(minWidth: Spacing.minTap, minHeight: Spacing.minTap)
                .contentShape(Rectangle())
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
            .accessibilityLabel(InboxBadge.accessibilityLabel(count: openTasks.count))
            .accessibilityHint(InboxBadge.hint)
        }
        ToolbarItem(placement: .topBarTrailing) {
            Menu {
                Button { sheet = .templates } label: { Label("Templates", systemImage: "square.stack.3d.up") }
                Button { sheet = .settings } label: { Label("Settings", systemImage: "gearshape") }
                if !contents.blocks.isEmpty {
                    Divider()
                    Button(role: .destructive) { isConfirmingClear = true } label: {
                        Label("Clear the day", systemImage: "trash")
                    }
                }
                #if DEBUG && targetEnvironment(simulator)
                Divider()
                Button { calendars.seedDemoMeetings(on: selectedDate); reload() } label: {
                    Label("Seed demo meetings", systemImage: "ladybug")
                }
                #endif
            } label: {
                Image(systemName: "ellipsis.circle")
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
            .accessibilityLabel("More")
        }
    }

    // MARK: Actions

    private func shiftDay(_ delta: Int) {
        guard let next = calendar.date(byAdding: .day, value: delta, to: selectedDate) else { return }
        withAnimation { selectedDate = next }
    }

    private func goToToday() {
        withAnimation { selectedDate = .now }
    }

    private func reload() {
        seedStreakIfNeeded()
        contents = calendars.contents(for: selectedDate, ignoring: hiddenCalendarIDs, calendar: calendar)
        availability = calendars.availability(ignoring: hiddenCalendarIDs)
        refreshStreak()
    }

    /// One-time, flag-guarded: counts the days Blockey events were already created on (issue #7).
    /// Cheap after the first success. Retried while calendar access is not granted yet.
    private func seedStreakIfNeeded() {
        StreakStore(context: context, calendar: calendar)
            .seedIfNeeded(now: .now) { calendars.blockCreationDates(since: $0, calendar: calendar) }
    }

    private func disarm() {
        withAnimation {
            armedTask = nil
            inboxDetent = .medium
        }
    }

    @discardableResult
    private func perform(_ work: () throws -> Void) -> Bool {
        do {
            try work()
            reload()
            return true
        } catch {
            show(error.localizedDescription, warning: true)
            planFeedback.fire(.error)
            return false
        }
    }

    /// What the block sheet checks overlap against: the blocking events of every day the block
    /// covers, plus the viewed day. A block that crosses midnight can be opened from its second
    /// day, where `contents` holds only that day, and a meeting on the first day still overlaps
    /// the repaired block. Read through the same `CalendarService.contents` path as the timeline.
    /// A block inside the viewed day, the common case, costs no extra fetch.
    private func blockingFixed(forSheetOn block: Block) -> [Block] {
        ManualEdit.blockingEvents(
            covering: block.range, viewedDay: selectedDate, viewedEvents: contents.blockingFixed,
            calendar: calendar, eventsOn: sheetDayEvents, range: \.range, sameEvent: Self.sameEvent)
    }

    private func sheetDayEvents(_ day: Date) -> [Block] {
        calendars.contents(for: day, ignoring: hiddenCalendarIDs, calendar: calendar).blockingFixed
    }

    /// A recurring event shares one identifier across occurrences, so the range is part of the
    /// identity; a multi-day event read from two days is one event.
    private static func sameEvent(_ a: Block, _ b: Block) -> Bool { a.id == b.id && a.range == b.range }

    /// The block sheet's Save. The same gate as a drag: an edit may overlap a meeting (it buzzes a
    /// warning once the sheet is gone) but may not create a midnight crossing. An unchanged range
    /// always passes, so a block that already crosses can still be renamed.
    private func saveBlock(_ block: Block, title: String, range: TimeRange, category: String?) {
        guard !ManualEdit.crossesMidnightByEdit(original: block.range, proposed: range, calendar: calendar) else {
            show(OverlapCopy.pastMidnightRow, warning: true)
            planFeedback.fire(.error)
            return
        }
        // The same events the sheet's notice showed (`ManualEdit.blockingEvents` via the helper).
        let overlaps = ManualEdit.savedOverlapWarning(
            original: block.range, proposed: range, viewedDay: selectedDate,
            viewedEvents: contents.blockingFixed, calendar: calendar,
            eventsOn: sheetDayEvents, range: \.range, sameEvent: Self.sameEvent)
        let saved = perform { try calendars.update(block, title: title, range: range, categorySlug: category) }
        if saved, overlaps { savedOverlappingMeeting = true }
    }

    private func show(_ text: String, warning: Bool = false, advisory: Bool = false) {
        withAnimation { banner = PlanBanner(text: text, isWarning: warning, isAdvisory: advisory) }
    }

    private func dismissBanner() {
        withAnimation { banner = nil }
    }

    private func showPendingBanner() {
        planDraft = nil
        // Read and cleared before anything can return, so a plan sheet swiped down without
        // confirming (or any other dismissal) can never open the tray later.
        let opensInbox = opensInboxAfterPlanSheet
        opensInboxAfterPlanSheet = false
        guard let pending = pendingBanner else { return }
        pendingBanner = nil
        present(pending)
        if opensInbox { openInboxAfterStamp() }
    }

    /// Q7. Asked while the plan sheet may still be up, so the "another sheet" input excludes it.
    private func shouldOpenInbox(after result: StampResult) -> Bool {
        InboxAfterStamp.shouldOpen(result, openTaskCount: openTasks.count, isPastDay: isPastDay,
                                   isArmed: armedTask != nil,
                                   otherSheetUp: (sheet != nil && sheet != .plan)
                                       || selectedBlock != nil || newBlockRequest != nil)
    }

    /// The tray at `.medium`, the detent the banner action uses, with the banner (and its Undo)
    /// shown in it. Never from a sheet's own `onDismiss` before `present` has run.
    private func openInboxAfterStamp() {
        inboxDetent = .medium
        sheet = .inbox
    }

    /// Shows `incoming` unless it is advisory and a banner with an Undo is up (see
    /// `PlanBanner.keepingUndo`). Of the two ways to protect that Undo (keep it alive beside the
    /// new message, or let the new message wait) this one drops the advisory text, because it
    /// repeats what the screen already shows and a second row would crowd the bar. VoiceOver
    /// users still hear it: nothing else will say it, since no banner id changes.
    private func present(_ incoming: PlanBanner) {
        guard let shown = PlanBanner.presenting(incoming, over: banner) else {
            if voiceOverRunning { AccessibilityNotification.Announcement(incoming.text).post() }
            return
        }
        withAnimation { banner = shown }
    }

    private func openInboxFromBanner() {
        // The banner stays, and with it any Undo record: the tray shows the same banner
        // (`withoutAction`), and its timer keeps running because the inbox does not pause it.
        // At the armed detent the tray hides the banner, so one arriving there can expire
        // unseen; accepted, since arming is a deliberate move away from the message.
        inboxDetent = .medium
        sheet = .inbox
    }

    /// Reverses what the banner offered to. On failure nothing has changed, so the same
    /// record goes back on the banner for another try.
    private func undoBanner() {
        guard let record = banner?.undo else { return }
        do {
            let outcome = try planner.undo(record)
            reload()
            let message = outcome.message
            withAnimation {
                banner = PlanBanner(message, afterUndo: true)
            }
        } catch {
            withAnimation {
                banner = PlanBanner(text: "Couldn\u{2019}t undo. Nothing was changed. Try again.",
                                    isWarning: true, undo: record)
            }
        }
    }

    private func stampBanner(_ result: StampResult) -> PlanBanner {
        let message = result.message(day: dayPhrase)
        return PlanBanner(message, undo: result.undo, action: result.toInbox > 0 ? .openInbox : nil)
    }

    // MARK: New block

    /// "Add a block": the first free slot, or nothing. The button is disabled when there is none,
    /// so the guard is for the demo flag and a stale tap.
    private func openNewBlockFromBar() {
        guard canOpenNewBlock, !isPastDay, let slot = firstFreeSlot else { return }
        newBlockRequest = NewBlockRequest(start: slot.start, room: slot.room)
    }

    /// A tap on the timeline. `DaySchedule.resolveTap` decides where the block starts and how
    /// much room it has, or why not; this only routes the answer.
    private func tapFreeTime(at tapped: Date) {
        // `FreeTimeTap` checks the day first, then whether anything else owns the screen.
        switch FreeTimeTap.route(at: tapped, isPastDay: isPastDay, canOpenNewBlock: canOpenNewBlock,
                                 busy: contents.busy, window: window, plannableWindow: plannableWindow,
                                 snapMinutes: snapMinutes, calendar: calendar) {
        case .ignore:
            break
        case .openSheet(let start, let room):
            tapFeedback += 1
            newBlockRequest = NewBlockRequest(start: start, room: room)
        case .hint(let text):
            present(PlanBanner.tapHint(text))
        }
    }

    /// The sheet wrote the block. The banner waits for the sheet to finish dismissing, like the
    /// plan sheet's, and carries no Undo: deleting is two taps from the block sheet.
    private func newBlockAdded(title: String, start: Date) {
        reload()
        pendingBanner = PlanBanner.added(title: title, start: start, dayPhrase: dayPhrase)
        newBlockRequest = nil
    }

    /// Everything the planner needs to know about the selected day.
    private var planInputs: DayPlanInputs {
        DayPlanInputs(date: selectedDate,
                      now: now,
                      isToday: isToday,
                      window: window,
                      plannableWindow: plannableWindow,
                      alarmMinutesBefore: alarmEnabled ? alarmMinutesBefore : nil,
                      calendar: calendar,
                      hiddenCalendarIDs: hiddenCalendarIDs)
    }

    private var planner: DayPlanner {
        DayPlanner(writer: calendars, context: context)
    }

    private func fillDay() {
        let result = planner.fillDay(inputs: planInputs, openTasks: openTasks)
        reload()
        planFeedback.fire(PlanFeedback.kind(isWarning: result.message.isWarning))
        withAnimation {
            banner = PlanBanner(result.message, undo: result.undo)
        }
    }

    private func place(_ task: TaskItem?, at start: Date) {
        guard let task else { return }
        do {
            let result = try planner.place(task, at: start, inputs: planInputs)
            disarm()
            reload()
            showPlan(result.message)
            planFeedback.fire(PlanFeedback.kind(isWarning: result.message.isWarning))
        } catch {
            show(error.localizedDescription, warning: true)
            planFeedback.fire(.error)
        }
    }

    private func returnToInbox(_ block: Block) {
        do {
            let result = try planner.returnToInbox(block, openTasks: openTasks)
            reload()
            showPlan(result.message)
        } catch {
            show(error.localizedDescription, warning: true)
        }
    }

    private func showPlan(_ message: PlanMessage) {
        show(message.text, warning: message.isWarning, advisory: message.isAdvisory)
    }

    /// Asks the calendar to remind the user to re-sign before this build stops
    /// launching. A no-op on a build that does not expire, and on the simulator,
    /// where there is no provisioning profile to read.
    private func scheduleSigningReminder() {
        guard let expiry = ProvisioningProfile.expirationDate else { return }
        // Failing to write a reminder is not worth interrupting the user over;
        // they came here to plan their day.
        // `@discardableResult` does not survive `try?`, which wraps it in an Optional.
        _ = try? calendars.ensureSigningReminder(expiring: expiry, now: now)
    }

    private func clearDay() {
        do {
            let result = try planner.clear(inputs: planInputs, openTasks: openTasks)
            reload()
            showPlan(result.message)
        } catch {
            show(error.localizedDescription, warning: true)
        }
    }

    /// "Add my Workday". Opens the plan sheet, except when the user has opted out of the
    /// preview, the day has none of its own blocks, and something would actually be placed.
    /// Then it writes at once, still through the confirm-time guard, and a plan that moved
    /// since the preview opens the sheet instead.
    private func addTemplate() {
        guard let template = templateForToday else {
            sheet = .templates
            return
        }
        let stamp = StampTemplate(template)
        // One fetch for both, so skipping the sheet is decided from the day the plan was made on.
        let (preview, hasOwnBlocks) = planner.previewWithOwnBlocks(stamp, inputs: planInputs, mode: .keep)

        if skipPlanPreview, !hasOwnBlocks, preview.confirmCount > 0 {
            do {
                switch try planner.stamp(stamp, expecting: preview, mode: .keep,
                                         inputs: planInputs, openTasks: openTasks) {
                case .written(let result):
                    reload()
                    hasSeenStarterNote = true
                    let written = stampBanner(result)
                    planFeedback.fire(PlanFeedback.kind(isWarning: written.isWarning))
                    withAnimation { banner = written }
                    if shouldOpenInbox(after: result) { openInboxAfterStamp() }
                    return
                case .stale(let fresh):
                    planDraft = fresh
                    sheet = .plan
                    return
                }
            } catch {
                show(error.localizedDescription, warning: true)
                planFeedback.fire(.error)
                return
            }
        }
        planDraft = preview
        sheet = .plan
    }

    #if DEBUG && targetEnvironment(simulator)
    /// `-blockeyPlanSheet`: opens the sheet as a tap on "Add my Workday" would, for screenshots.
    private func demoOpenPlanSheet() {
        guard let template = templateForToday else { return }
        let mode: StampPreview.Mode = DemoScenario.wantsStartOver ? .startOver : .keep
        planDraft = planner.preview(StampTemplate(template), inputs: planInputs, mode: mode)
        sheet = .plan
    }

    /// The demo's `-blockeyStamp` flag: writes straight away, skipping the sheet, so a
    /// screenshot run needs no taps.
    private func demoStamp() {
        guard let template = templateForToday else { return }
        let result = planner.stamp(StampTemplate(template), inputs: planInputs, openTasks: openTasks)
        reload()
        withAnimation { banner = stampBanner(result) }
        // The same rule as the real paths (Q7), so the tray can be screenshotted without a tap.
        // `-blockeyNoAutoInbox` keeps the banner on Today for the screenshots that are about it.
        if !DemoScenario.suppressesAutoInbox, shouldOpenInbox(after: result) { openInboxAfterStamp() }
    }
    #endif
}
