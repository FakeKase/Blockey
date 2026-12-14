import SwiftUI

/// The app's one filled button: ink fill, `onAccent` label (design tokens 4.2 and 4.3).
///
/// Why not `.borderedProminent`: that style always draws a white label. With the accent now ink
/// (#F5F3F0 in dark), white on near-white is unreadable. This style takes both colours from
/// `ColorRole`, so the pair is the one `DesignTokenContrastTests` measures at 4.5:1 or better.
struct PrimaryButtonStyle: ButtonStyle {
    var isDestructive = false

    /// The fill and label roles, exposed so a pure test can measure exactly what is drawn.
    static func roles(isDestructive: Bool) -> (fill: ColorRole, label: ColorRole) {
        (isDestructive ? .destructive : ColorRole.accent, .onAccent)
    }

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlSize) private var controlSize

    func makeBody(configuration: Configuration) -> some View {
        let roles = Self.roles(isDestructive: isDestructive)
        let large = controlSize == .large || controlSize == .extraLarge
        configuration.label
            .foregroundStyle(roles.label.color)
            .padding(.horizontal, large ? Spacing.lg : Spacing.md)
            .padding(.vertical, large ? Spacing.md : Spacing.xs)
            .background(Capsule().fill(roles.fill.color))
            // Same dimming the system style applies, so disabled and pressed still read.
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
            .contentShape(Capsule())
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
    static func primary(destructive: Bool) -> PrimaryButtonStyle { PrimaryButtonStyle(isDestructive: destructive) }
}
