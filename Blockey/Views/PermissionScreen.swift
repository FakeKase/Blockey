import SwiftUI

/// The full-screen states that stand in for Today when calendar access is not usable: the first
/// ask (a fallback once E10's welcome slides exist) and the three blocked reasons (ADR 009).
///
/// Built on the design tokens: canvas, ink and the primary button. The icon, title and message
/// scroll, so at the largest Dynamic Type sizes nothing is clipped. The button does not: it is
/// pinned in a bottom inset, so it is always on screen, never something to scroll to.
struct PermissionScreen: View {
    enum Kind {
        /// Access has not been asked yet; the closure runs the system request.
        case asking(() async -> Void)
        /// Access is decided and unusable. The copy says why; a nil button means the user
        /// cannot fix it in Settings (restricted), so there is no dead-end button.
        case blocked(PermissionCopy.Screen)
    }

    let kind: Kind

    @State private var isRequesting = false

    private var title: String {
        switch kind {
        case .asking: return "Blockey plans around your real day"
        case .blocked(let screen): return screen.title
        }
    }

    private var message: String {
        switch kind {
        case .asking:
            return "It needs access to your calendar to see your meetings, and to save your time blocks where the rest of your devices can see them."
        case .blocked(let screen): return screen.message
        }
    }

    private var symbol: String {
        switch kind {
        case .asking: return "calendar.day.timeline.left"
        case .blocked: return "calendar.badge.exclamationmark"
        }
    }

    var body: some View {
        // The minimum height keeps the content centred when it is short, and the scroll view
        // takes over when it is not.
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: Spacing.lg) {
                    Image(systemName: symbol)
                        .font(.system(.largeTitle, weight: .light))
                        .foregroundStyle(ColorRole.inkPrimary.color)
                        .accessibilityHidden(true)

                    Text(title)
                        .typeRole(.stateTitle)
                        .foregroundStyle(ColorRole.inkPrimary.color)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)

                    Text(message)
                        .typeRole(.rowTitle)
                        .foregroundStyle(ColorRole.inkSecondary.color)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, Spacing.xs)
                }
                .padding(Spacing.xl)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(ColorRole.canvas.color)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Only when there is a button: a restricted screen has none, and an empty inset would
            // still reserve its padding.
            if hasButton {
                button
                    .padding(Spacing.xl)
                    .frame(maxWidth: .infinity)
                    .background(ColorRole.canvas.color)
            }
        }
    }

    private var hasButton: Bool {
        switch kind {
        case .asking: return true
        case .blocked(let screen): return screen.buttonTitle != nil
        }
    }

    @ViewBuilder
    private var button: some View {
        switch kind {
        case .asking(let action):
            Button {
                isRequesting = true
                _Concurrency.Task { await action(); isRequesting = false }
            } label: {
                Text(isRequesting ? "Requesting\u{2026}" : "Continue")
                    .typeRole(.control)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.primary)
            .controlSize(.large)
            .disabled(isRequesting)
        case .blocked(let screen):
            if let buttonTitle = screen.buttonTitle {
                Button {
                    openSettings()
                } label: {
                    Text(buttonTitle).typeRole(.control).frame(maxWidth: .infinity)
                }
                .buttonStyle(.primary)
                .controlSize(.large)
            }
        }
    }

    private func openSettings() { SystemSettings.open() }
}

/// Opens Blockey's own page in the Settings app. The copy names only the steps after that page,
/// so it does not depend on where iOS files the app list (ADR 009 decision 1.5, device check D2).
enum SystemSettings {
    static func open() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}
