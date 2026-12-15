import SwiftUI
import SwiftData

@main
struct BlockeyApp: App {
    @State private var calendarService = CalendarService()

    /// Built here, not by the `.modelContainer(for:)` modifier, so the starter templates exist
    /// before the first frame (ADR 009 decision 4). Nil only when the store cannot be opened.
    private let container: ModelContainer?

    init() {
        // The default configuration and exactly these six types, as the modifier used. Do NOT pass
        // a `ModelConfiguration` (a name, URL or group): that points at a new, empty store, and
        // every existing user would appear to lose their tasks and templates.
        do {
            let made = try ModelContainer(for:
                TaskItem.self,
                DayTemplate.self,
                TemplateRow.self,
                TemplateAssignment.self,
                ActivityDay.self,
                CategoryDefinition.self)
            StarterData.seedIfNeeded(context: made.mainContext)
            try? made.mainContext.save()
            container = made
        } catch {
            container = nil
        }
    }

    var body: some Scene {
        WindowGroup {
            if let container {
                CategoryCatalogProvider {
                    RootView()
                        .environment(calendarService)
                }
                .modelContainer(container)
            } else {
                StoreUnavailableView()
            }
        }
    }
}

/// Shown instead of the app when the saved-data store cannot be opened. Nothing is deleted:
/// a later launch (or an OS update) may open it again.
private struct StoreUnavailableView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.md) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(.largeTitle, weight: .light))
                    .foregroundStyle(ColorRole.warning.color)
                    .accessibilityHidden(true)
                Text("Blockey could not open your saved tasks")
                    .typeRole(.stateTitle)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text("Your calendar events are safe, so blocks already on your calendar are not affected. Close Blockey and open it again. If this keeps happening, restart your iPhone.")
                    .typeRole(.rowTitle)
                    .foregroundStyle(ColorRole.inkSecondary.color)
                    .multilineTextAlignment(.center)
            }
            .padding(Spacing.xl)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(ColorRole.canvas.color)
    }
}

/// User preferences. Small and scalar, so `@AppStorage` rather than a
/// single-row SwiftData model — there is no relational shape here to earn one.
enum SettingsKey {
    static let dayStartMinute = "dayStartMinute"
    static let dayEndMinute = "dayEndMinute"
    static let snapMinutes = "snapMinutes"
    static let hiddenCalendarIDs = "hiddenCalendarIDs"
    static let alarmEnabled = "blockAlarmEnabled"
    static let alarmMinutesBefore = "blockAlarmMinutesBefore"
    static let hasSeededTemplates = "hasSeededStarterTemplates"
    /// Skips the "Plan <day>" preview for a one-tap add on an empty day. Off by default. Carried in
    /// backup v2 (ADR 005); a backup without it leaves the safe default in place.
    static let skipPlanPreview = "skipPlanPreview"
    /// Set once the first-launch card has been answered. Never reset. Not backed up either, so
    /// a delete and reinstall shows the card again, which is harmless.
    static let hasSeenStarterTemplatesNote = "hasSeenStarterTemplatesNote"
    /// Set once the streak has been seeded from existing Blockey events (issue #7). Never reset.
    /// A one-time flag, deliberately not backed up (see `BlockeyBackup.Settings`): a reinstall re-seeds, which merges and so is harmless.
    static let hasSeededStreak = "hasSeededStreakHistory"

    /// Set when the user taps the welcome slides' last button. Never reset. A one-time flag,
    /// deliberately not backed up (see `BlockeyBackup.Settings`): a restore cannot change calendar
    /// access, and a reinstall resets both, so the slides correctly show again.
    static let hasSeenWelcome = "hasSeenWelcome"

    static let defaultDayStart = 7 * 60
    static let defaultDayEnd = 22 * 60
    static let defaultSnap = 15
}
