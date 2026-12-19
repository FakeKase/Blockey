import SwiftUI

/// Editing one block. Deliberately small: title, when, how long, what kind,
/// and the two ways out — delete it, or put it back in the inbox.
struct BlockDetailSheet: View {
    let block: Block
    /// The day's fixed events that take time (`DayContents.blockingFixed`), the same list the
    /// timeline's overlap marker reads, so the sheet and the marker always agree.
    var blockingFixed: [Block] = []
    var calendar: Calendar = .current
    /// The category is nil unless it differs from the original (see `categoryToSave`).
    var onSave: (String, TimeRange, String?) -> Void
    var onDelete: () -> Void
    var onReturnToInbox: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var title: String
    @State private var start: Date
    @State private var minutes: Int
    /// The raw slug as the block carries it, nil when it has none. Kept raw (not resolved) so an
    /// untouched picker still saves nothing.
    @State private var category: String?

    init(block: Block,
         blockingFixed: [Block] = [],
         calendar: Calendar = .current,
         onSave: @escaping (String, TimeRange, String?) -> Void,
         onDelete: @escaping () -> Void,
         onReturnToInbox: @escaping () -> Void) {
        self.block = block
        self.blockingFixed = blockingFixed
        self.calendar = calendar
        self.onSave = onSave
        self.onDelete = onDelete
        self.onReturnToInbox = onReturnToInbox
        _title = State(initialValue: block.title)
        _start = State(initialValue: block.range.start)
        var initialMinutes = Int(block.range.duration / 60)
        #if DEBUG && targetEnvironment(simulator)
        // `-blockeySheetMinutes N` opens the sheet already edited to N minutes, so the past-midnight
        // error (which an unchanged range never shows) can be screenshotted without a tap.
        if let override = DemoScenario.sheetMinutes { initialMinutes = override }
        #endif
        _minutes = State(initialValue: initialMinutes)
        _category = State(initialValue: block.categorySlug)
    }

    /// Nil when the picker ends where it began, so a Save that changes nothing about the
    /// category never rewrites the slug, and picking away and back doesn't either. The rule is
    /// pure and lives in `CategorySelection`.
    static func slugToSave(initial: String?, current: String?) -> String? {
        CategorySelection.slugToSave(initial: initial, current: current)
    }

    // MARK: Derived

    /// The one range the overlap notice, the past-midnight check and Save all use. It keeps the
    /// stored duration exactly (stray seconds included) until the length changes.
    private var proposed: TimeRange {
        ManualEdit.effectiveRange(original: block.range, start: start, minutes: minutes)
    }

    /// Room to midnight capped at 480, not the free time: a manual edit may overlap a meeting, so
    /// a meeting must never disable a chip. May be 0 (23:58).
    private var maxMinutes: Int { ManualEdit.maxMinutes(start: start, calendar: calendar) }

    /// Save is disabled only for an edit that would *create* a midnight crossing. An unchanged
    /// range always saves, so a block that already crosses can still be renamed (addendum R0.2).
    private var crossesMidnight: Bool {
        ManualEdit.crossesMidnightByEdit(original: block.range, proposed: proposed, calendar: calendar)
    }

    private var overlaps: [OverlapCopy.Meeting] {
        ManualEdit.conflicts(proposed, with: blockingFixed, range: \.range)
            .map { OverlapCopy.Meeting(title: $0.title, range: $0.range) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Title", text: $title)
                    DatePicker("Starts", selection: $start, displayedComponents: .hourAndMinute)
                    // Chips first, the stepper under them as the fine control and the exact readout.
                    LengthChipRow(minutes: $minutes,
                                  maxMinutes: maxMinutes,
                                  disabledHint: OverlapCopy.pastMidnightChipHint,
                                  minHeight: Spacing.minTap,
                                  groupLabel: "Length")
                        .listRowInsets(EdgeInsets(top: Spacing.xxs, leading: Spacing.pageMargin,
                                                  bottom: Spacing.xxs, trailing: 0))
                    // `5...maxMinutes` traps when maxMinutes is under 5, so the range comes from
                    // the one tested helper; the notice row and the disabled Save carry the error.
                    Stepper("\(minutes) minutes", value: $minutes,
                            in: ManualEdit.stepperRange(maxMinutes: maxMinutes), step: 5)
                    notices
                }

                CategoryPickerSection(selection: $category)

                Section {
                    Button {
                        onReturnToInbox()
                        dismiss()
                    } label: {
                        Label("Return to To do", systemImage: "tray.and.arrow.down")
                    }
                    Button(role: .destructive) {
                        onDelete()
                        dismiss()
                    } label: {
                        // System red on white is 3.6:1; the role is the measured pair.
                        Label("Delete block", systemImage: "trash")
                            .foregroundStyle(ColorRole.destructive.color)
                    }
                } footer: {
                    Text("This block lives in your Blockey calendar, so changes show up in Calendar too.").sectionFooter()
                }
            }
            // The rows fade in over 0.15 s and simply appear under Reduce Motion (spec section 8).
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.15),
                       value: "\(crossesMidnight)|\(OverlapCopy.row(overlaps) ?? "")")
            // The block's own title (the saved one, not the field being typed in, so the bar does
            // not rewrite itself on every keystroke). "Block" only if the title is empty.
            // Once per transition into the error, so VoiceOver hears it without a re-read per render.
            .onChange(of: crossesMidnight) { _, crosses in
                if crosses {
                    AccessibilityNotification.Announcement(OverlapCopy.pastMidnightRow).post()
                }
            }
            .navigationTitle(block.title.isEmpty ? "Block" : block.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let trimmed = title.trimmingCharacters(in: .whitespaces)
                        onSave(trimmed.isEmpty ? block.title : trimmed,
                               ManualEdit.rangeToSave(original: block.range, proposed: proposed),
                               Self.slugToSave(initial: block.categorySlug, current: category))
                        dismiss()
                    }
                    .disabled(crossesMidnight)
                }
            }
        }
        // A fuller sheet for the notice row and the chips; accessibility sizes get the full height.
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.medium, .large])
    }

    // MARK: Notices

    /// The overlap row and the past-midnight error. Overlap never blocks Save and never disables a
    /// chip; the error disables Save and the chips that would cross. Symbol and words together:
    /// colour is never the only signal. The words stay in the `supporting` role (ink); only the
    /// symbol is tinted.
    @ViewBuilder
    private var notices: some View {
        if crossesMidnight {
            notice(OverlapCopy.pastMidnightRow, symbol: "exclamationmark.circle.fill", tint: .destructive)
                .transition(.opacity)
        }
        if let row = OverlapCopy.row(overlaps) {
            notice(row, symbol: "exclamationmark.triangle.fill", tint: .warning)
                .transition(.opacity)
        }
    }

    private func notice(_ text: String, symbol: String, tint: ColorRole) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            Image(systemName: symbol)
                .font(.footnote)
                .foregroundStyle(tint.color)
                .accessibilityHidden(true)
            Text(text)
                .typeRole(.supporting)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
