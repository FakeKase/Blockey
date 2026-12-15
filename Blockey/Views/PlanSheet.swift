import SwiftUI
import SwiftData

/// "Plan <day>": what adding a template would do, shown before anything is written.
///
/// All the deciding happens in `DayPlanner.preview` and `DayPlanner.stamp(expecting:...)`; this
/// view lays out the values and holds the Keep / Start over choice. Confirming recomputes
/// against a fresh fetch, so a plan that went stale while the sheet was open is shown again
/// rather than written.
struct PlanSheet: View {
    /// The template for this day, or `nil` when none is assigned (it previews as empty).
    let template: StampTemplate?
    let inputs: DayPlanInputs
    let openTasks: [TaskItem]
    /// The day's own blocks, which is what Keep / Start over is about.
    let ownBlocks: [Block]
    var onWritten: (StampResult) -> Void
    var onEditTemplate: () -> Void
    var onTryTomorrow: () -> Void

    @Environment(CalendarService.self) private var calendars
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    @State private var mode: StampPreview.Mode = .keep
    @State private var shown: StampPreview
    @State private var isStale = false
    @State private var errorText: String?
    @State private var detent: PresentationDetent = .medium
    @AccessibilityFocusState private var staleFocused: Bool

    init(initial: StampPreview, template: StampTemplate?, inputs: DayPlanInputs,
         openTasks: [TaskItem], ownBlocks: [Block],
         onWritten: @escaping (StampResult) -> Void,
         onEditTemplate: @escaping () -> Void,
         onTryTomorrow: @escaping () -> Void) {
        self.template = template
        self.inputs = inputs
        self.openTasks = openTasks
        self.ownBlocks = ownBlocks
        self.onWritten = onWritten
        self.onEditTemplate = onEditTemplate
        self.onTryTomorrow = onTryTomorrow
        _shown = State(initialValue: initial)
        _mode = State(initialValue: initial.mode)
    }

    private var planner: DayPlanner { DayPlanner(writer: calendars, context: context) }

    // MARK: Derived

    private var dayPhrase: String {
        StampPreview.dayPhrase(for: inputs.date, now: inputs.now, calendar: inputs.calendar)
    }

    private var editable: [Block] { ownBlocks.filter(\.isEditable) }
    private var hasOwnBlocks: Bool { !editable.isEmpty }
    private var keptCount: Int { ownBlocks.filter { !$0.isEditable }.count }
    private var untaggedCount: Int { editable.filter { $0.token == nil }.count }
    /// Keep / Start over only means something when there is something to start over.
    private var activeMode: StampPreview.Mode { hasOwnBlocks ? mode : .keep }

    private var placedRows: [StampPreview.Row] {
        shown.rows.filter { $0.kind != .inbox }.sorted {
            ($0.kind.range?.start ?? .distantFuture) < ($1.kind.range?.start ?? .distantFuture)
        }
    }
    private var inboxRows: [StampPreview.Row] { shown.rows.filter { $0.kind == .inbox } }

    private func format(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }

    // MARK: Body

    var body: some View {
        NavigationStack {
            Group {
                if shown.hasNoRows {
                    emptyTemplate
                } else {
                    planList
                }
            }
            .navigationTitle("Plan \(dayPhrase)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !shown.hasNoRows { confirmBar }
            }
        }
        .presentationDetents([.medium, .large], selection: $detent)
        // Opaque, so the timeline cannot bleed through at the medium detent.
        .presentationBackground(ColorRole.canvas.color)
        .onAppear {
            if shown.rows.count > 6 || typeSize.isAccessibilitySize { detent = .large }
        }
        // Live refresh (Q5). The confirm-time guard is the real protection; this just keeps
        // the sheet honest while it is open.
        .onChange(of: calendars.revision) { _, _ in refresh(announce: true) }
        .onChange(of: inputs.now) { _, _ in refresh(announce: true) }
        .onChange(of: inputs.date) { _, _ in
            // A different day is a different plan, not a change to this one: start from Keep
            // with no stale note or error carried over, and say so.
            mode = .keep
            isStale = false
            errorText = nil
            refresh(announce: false)
            AccessibilityNotification.Announcement("Now planning \(dayPhrase)").post()
        }
        .onChange(of: mode) { _, _ in
            isStale = false
            errorText = nil
            refresh(announce: false)
        }
    }

    // MARK: Pieces

    private var planList: some View {
        List {
            Section {
                if isStale { staleNote }
                if let errorText { warningRow(errorText) }
                if hasOwnBlocks { keepOrStartOver }
            } header: {
                Text(subtitle)
                    .textCase(nil)
                    .typeRole(.paragraph)
                    .padding(.bottom, Spacing.xxs)
            }

            if !placedRows.isEmpty {
                Section {
                    ForEach(placedRows) { row in planRow(row) }
                } header: {
                    Text("On your day").sectionHeader().accessibilityAddTraits(.isHeader)
                }
            }
            if !inboxRows.isEmpty {
                Section {
                    ForEach(inboxRows) { row in planRow(row) }
                } header: {
                    Text("Goes to your inbox").sectionHeader().accessibilityAddTraits(.isHeader)
                }
            }
            if shown.droppedCount > 0 {
                Section { Text(PlanCopy.zeroLength(count: shown.droppedCount)).typeRole(.supporting) }
            }
        }
        .listStyle(.insetGrouped)
    }

    private var subtitle: String {
        "Your \(template?.name ?? "") template. Meetings stay where they are."
    }

    private func planRow(_ row: StampPreview.Row) -> some View {
        let symbol: String
        switch row.kind {
        case .placed: symbol = "clock"
        case .moved: symbol = "clock.arrow.circlepath"
        case .inbox: symbol = "tray"
        }
        let time = row.timeText(format)
        // `noteText` is the model's wording and is not reworded here.
        let note = row.noteText(format)
        return HStack(alignment: .top, spacing: Spacing.sm) {
            Image(systemName: symbol)
                .foregroundStyle(ColorRole.inkSecondary.color)
                // A minimum, not a width: the symbol scales with Dynamic Type and overran 24pt.
                .frame(minWidth: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text(row.title).typeRole(.rowTitle).foregroundStyle(ColorRole.inkPrimary.color)
                if let time { Text(time).typeRole(.time).foregroundStyle(ColorRole.inkSecondary.color) }
                if let note { Text(note).typeRole(.supporting) }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(rowLabel(row, time: time, note: note))
    }

    private func rowLabel(_ row: StampPreview.Row, time: String?, note: String?) -> String {
        // "&" is read as "and" by VoiceOver anyway, but say it so the label is plain text too.
        let title = row.title.replacingOccurrences(of: "&", with: "and")
        return [title, time, note].compactMap { $0 }.joined(separator: ", ")
    }

    private var keepOrStartOver: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            modePicker

            if mode == .startOver {
                ForEach(PlanCopy.startOverWarnings(deleting: editable.count,
                                                   untagged: untaggedCount,
                                                   kept: keptCount,
                                                   dayPhrase: dayPhrase), id: \.self) { line in
                    HStack(alignment: .top, spacing: Spacing.xs) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(ColorRole.warning.color)
                            .accessibilityHidden(true)
                        Text(line).typeRole(.label).foregroundStyle(ColorRole.inkPrimary.color)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: Spacing.xxs, leading: 0, bottom: Spacing.xxs, trailing: 0))
    }

    @ViewBuilder
    private var modePicker: some View {
        let picker = Picker("What to do with the blocks already on \(dayPhrase)", selection: $mode) {
            Text("Keep my \(ownBlocks.count) block\(ownBlocks.count == 1 ? "" : "s")")
                .tag(StampPreview.Mode.keep)
            Text("Start over").tag(StampPreview.Mode.startOver)
        }
        .accessibilityLabel("What to do with the blocks already on \(dayPhrase)")
        // Inline at accessibility sizes, where two segments no longer fit on a line.
        if typeSize.isAccessibilitySize {
            picker.pickerStyle(.inline)
        } else {
            picker.pickerStyle(.segmented)
        }
    }

    private var staleNote: some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: "arrow.triangle.2.circlepath").accessibilityHidden(true)
            Text("Your day changed, here\u{2019}s the new plan.").typeRole(.label)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityFocused($staleFocused)
        .listRowBackground(Rectangle().fill(.regularMaterial))
    }

    private func warningRow(_ text: String) -> some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(ColorRole.warning.color)
                .accessibilityHidden(true)
            Text(text).typeRole(.label)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var emptyTemplate: some View {
        VStack(spacing: Spacing.sm) {
            if let name = template?.name {
                Text("This template is empty").typeRole(.screenTitle)
                Text("Add a few rows to \(name), then come back.")
                    .typeRole(.supporting).multilineTextAlignment(.center)
                Button(action: onEditTemplate) { Text("Edit \(name)").capsuleMinimumTap() }
                    .buttonStyle(.secondary)
            } else {
                Text("No template for \(dayPhrase)").typeRole(.screenTitle)
                Text("Choose one in Templates, then come back.")
                    .typeRole(.supporting).multilineTextAlignment(.center)
                Button(action: onEditTemplate) { Text("Open Templates").capsuleMinimumTap() }
                    .buttonStyle(.secondary)
            }
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var confirmBar: some View {
        VStack(spacing: Spacing.xs) {
            if shown.nothingFits {
                Text(PlanCopy.nothingFits(isToday: inputs.isToday))
                    .typeRole(.supporting).multilineTextAlignment(.center)
                if inputs.isToday {
                    Button(action: onTryTomorrow) {
                        Text("Try tomorrow")
                            .typeRole(.control)
                            .frame(minHeight: Spacing.minTap)
                            .contentShape(Rectangle())
                    }
                }
            } else {
                Text(PlanCopy.countLine(for: shown))
                    .typeRole(.supporting)
            }
            Button(action: confirm) {
                Text(PlanCopy.confirmTitle(for: shown, deleting: editable.count, dayPhrase: dayPhrase))
                    .typeRole(.screenTitle)
                    .frame(maxWidth: .infinity, minHeight: 28)
            }
            .buttonStyle(.primary(destructive: shown.mode == .startOver))
            .disabled(shown.isConfirmDisabled)
            .accessibilityHint(shown.isConfirmDisabled ? "Nothing fits. Try another day." : "")
        }
        .padding(.horizontal, Spacing.pageMargin)
        .padding(.top, Spacing.sm)
        .padding(.bottom, Spacing.xs)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    // MARK: Actions

    /// Recomputes without writing. When the plan moved under the user, says so.
    private func refresh(announce: Bool) {
        let fresh = planner.preview(template, inputs: inputs, mode: activeMode)
        guard fresh != shown else { return }
        let changed = announce
        withAnimation { shown = fresh }
        if changed { flagStale() }
    }

    private func flagStale() {
        withAnimation { isStale = true }
        errorText = nil
        AccessibilityNotification.Announcement("Your day changed, here\u{2019}s the new plan.").post()
        staleFocused = true
    }

    private func confirm() {
        guard let template else { return }
        errorText = nil
        do {
            let outcome = try planner.stamp(template, expecting: shown, mode: activeMode,
                                            inputs: inputs, openTasks: openTasks)
            switch outcome {
            case .written(let result):
                onWritten(result)
            case .stale(let fresh):
                // Nothing was written. Show the new plan and wait for a second confirm.
                withAnimation { shown = fresh }
                flagStale()
            }
        } catch {
            // Two throws: the planner refusing a day that has passed (`StampRefusal`, nothing
            // touched), and Start over failing to clear the day. `StampFailureText` words each.
            let text = StampFailureText.text(for: error, dayPhrase: dayPhrase)
            errorText = text
            AccessibilityNotification.Announcement(text).post()
        }
    }
}
