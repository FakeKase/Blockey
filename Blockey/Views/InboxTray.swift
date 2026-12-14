import SwiftUI
import SwiftData

/// Unscheduled work, and the fastest possible way to get it onto the day.
///
/// Tapping a task arms it rather than opening it. That is the primary gesture:
/// tap the task, tap a slot, done — two taps, one-handed, no dragging.
struct InboxTray: View {
    let tasks: [TaskItem]
    var onArm: (TaskItem) -> Void
    var onFillDay: () -> Void
    /// The same banner Today shows, because this sheet covers Today. Without a copy here the
    /// Undo for Fill day would be hidden behind the very sheet that caused it.
    var banner: PlanBanner?
    var onUndo: () -> Void
    var onDismissBanner: () -> Void
    /// At the short "armed" height there is no room for the button or the banner.
    var isCompact: Bool
    var placeAllTitle: String
    var canFill: Bool
    var fillReason: String

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize

    @Environment(CalendarService.self) private var calendars
    @Environment(\.categoryCatalog) private var catalog
    @State private var draft = ComposerDraft()
    @State private var suggestionRow = ComposerSuggestionRow()
    @FocusState private var titleFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                composer
                Divider()
                if tasks.isEmpty {
                    emptyState
                } else {
                    taskList
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !isCompact { bottomArea }
            }
            // Once per open: the tray is rebuilt each time the sheet presents, so this runs once
            // and never on `.EKEventStoreChanged` or `calendars.revision` (known gap 5).
            .task {
                draft.moveOffArchivedDefault(in: catalog)
                loadSuggestionSources()
            }
            .navigationTitle("Inbox")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private var bottomArea: some View {
        if banner != nil || !tasks.isEmpty {
            VStack(spacing: Spacing.xs) {
                if let banner {
                    PlanBannerView(banner: banner.withoutAction, onUndo: onUndo,
                                   onDismiss: onDismissBanner, onAction: onDismissBanner)
                }
                if !tasks.isEmpty {
                    Button(action: onFillDay) {
                        Text(placeAllTitle)
                            .typeRole(.screenTitle)
                            // Wraps instead of truncating at accessibility sizes.
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: 28)
                            // The two-line label was tight inside the style's own 8 pt.
                            .padding(.vertical, typeSize.isAccessibilitySize ? Spacing.xs : 0)
                    }
                    .buttonStyle(.primary)
                    // The whole button takes the label's wrapped height. Fixing only the Text let
                    // the capsule be sized for fewer lines than the label drew at AX3.
                    .fixedSize(horizontal: false, vertical: true)
                    .disabled(!canFill)
                    if !canFill {
                        Text(fillReason)
                            .typeRole(.supporting)
                    }
                }
            }
            .padding(.horizontal, Spacing.pageMargin)
            .padding(.top, Spacing.sm)
            .padding(.bottom, Spacing.xs)
            .frame(maxWidth: .infinity)
            .background(.bar)
        }
    }

    private var composer: some View {
        BlockComposerFields(
            draft: $draft,
            suggestions: $suggestionRow,
            titleFocus: $titleFocused,
            placeholder: "What needs a slot?",
            onSubmit: addTask,
            submitButtonLabel: "Add to inbox",
            isCompact: isCompact
        )
        .padding(.horizontal, Spacing.pageMargin)
        .padding(.vertical, Spacing.sm)
    }

    private func loadSuggestionSources() {
        #if DEBUG && targetEnvironment(simulator)
        if let text = DemoScenario.composerText { draft.title = text }
        #endif
        suggestionRow = ComposerSources.load(context: context, calendars: calendars, query: draft.title).row
    }

    private var taskList: some View {
        List {
            ForEach(tasks) { task in
                Button { onArm(task) } label: {
                    HStack(spacing: Spacing.sm) {
                        CategoryGlyph(style: catalog.style(task.categoryRaw))
                            .frame(width: 24)

                        VStack(alignment: .leading, spacing: Spacing.xxs) {
                            Text(task.title)
                                .typeRole(.rowTitle)
                                .foregroundStyle(ColorRole.inkPrimary.color)
                            HStack(spacing: Spacing.xxs) {
                                Text(durationLabel(task.estimatedMinutes))
                                if task.droppedFromTemplate {
                                    Text("\u{00B7}").accessibilityHidden(true)
                                    Image(systemName: "exclamationmark.circle")
                                        .foregroundStyle(ColorRole.warning.color)
                                        .accessibilityHidden(true)
                                    Text(PlanCopy.inboxNote(templateName: task.droppedFromTemplateName))
                                }
                            }
                            .typeRole(.supporting)
                        }
                        Spacer()
                        Image(systemName: "hand.tap")
                            .font(.footnote)
                            .foregroundStyle(ColorRole.inkTertiary.color)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityHint("Then tap a slot on the day")
                .swipeActions {
                    Button(role: .destructive) { context.delete(task) } label: {
                        Label("Delete", systemImage: "trash")
                    }
                }
            }
        }
        .listStyle(.plain)
    }

    private var emptyState: some View {
        VStack(spacing: Spacing.xs) {
            EmojiIllustration(emoji: "\u{1F4E5}", symbolName: "tray")
            Text("Inbox is empty")
                .typeRole(.screenTitle)
            Text("Things that did not fit your day wait here. Type one above to save it for later.")
                .typeRole(.supporting)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Spacing.xl)
    }

    private func durationLabel(_ minutes: Int) -> String { SuggestionChipText.duration(minutes) }

    private func addTask() {
        let title = ComposerTitle.forSubmit(draft.title)
        guard !title.isEmpty else { return }
        let task = TaskItem(title: title,
                            estimatedMinutes: draft.minutes,
                            categoryRaw: draft.category,
                            sortIndex: (tasks.map(\.sortIndex).max() ?? 0) + 1)
        context.insert(task)
        draft.resetTitle()
        suggestionRow.clear()
        titleFocused = true
    }
}
