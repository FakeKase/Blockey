import SwiftUI

/// Gates the app on calendar access, because without it there is no day to show.
struct RootView: View {
    @Environment(CalendarService.self) private var calendars
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(SettingsKey.hasSeenWelcome) private var hasSeenWelcome = false
    /// Latched when the last button is tapped. Writing `hasSeenWelcome` would otherwise flip the
    /// screen to the fallback ask while the system alert is up; the spec says nothing changes
    /// behind it. It only forces the slides while access is still undetermined, so it never needs
    /// resetting, and a failed request leaves the slides with the button re-enabled.
    @State private var isFinishingWelcome = false
    #if DEBUG && targetEnvironment(simulator)
    /// `-blockeyWelcome`: show the slides whatever the flag and access say (simulator only).
    @State private var forcesWelcome = DemoScenario.wantsWelcome
    #endif

    var body: some View {
        Group {
            switch screen {
            case .today:
                TodayView()
            case .welcome:
                welcome
            case .asking:
                // The fallback once the slides were seen: the app was killed over the system alert.
                PermissionScreen(kind: .asking {
                    await calendars.requestAccess()
                })
            case .blocked(let reason):
                PermissionScreen(kind: .blocked(PermissionCopy.screen(for: reason)))
            }
        }
        .onChange(of: scenePhase) { _, phase in
            // The user may have granted access in Settings while we were away.
            if phase == .active { calendars.refreshAccessStatus() }
        }
    }

    private var screen: RootScreen {
        #if DEBUG && targetEnvironment(simulator)
        if forcesWelcome { return .welcome }
        #endif
        if isFinishingWelcome && calendars.access == .undetermined { return .welcome }
        return RootScreen.screen(for: calendars.access, hasSeenWelcome: hasSeenWelcome)
    }

    private var welcome: some View {
        WelcomeView(mode: .firstRun) {
            // The flag first: if the app is killed over the system alert, the next launch must not
            // replay the slides (the fallback ask shows instead).
            isFinishingWelcome = true
            hasSeenWelcome = true
            await calendars.requestAccess()
            #if DEBUG && targetEnvironment(simulator)
            forcesWelcome = false
            #endif
        }
    }
}
