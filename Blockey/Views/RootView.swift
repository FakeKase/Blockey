import SwiftUI

/// Gates the app on calendar access, because without it there is no day to show.
struct RootView: View {
    @Environment(CalendarService.self) private var calendars
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch RootScreen.screen(for: calendars.access) {
            case .today:
                TodayView()
            case .asking:
                // E10 owns this branch later (welcome slides); this stays as the fallback.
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
}
