import SwiftUI

/// The app's quiet button: `controlFill` capsule, `inkPrimary` label (design tokens 4.4).
///
/// Why not `.bordered`: that style draws a system tint, which with an ink accent is a faint grey
/// that disappears on the `.bar` action area in light mode and ignores the token table. This
/// mirrors `PrimaryButtonStyle` (same padding, same 0.8 pressed and 0.4 disabled dimming) so the
/// two read as a pair. The 44pt minimum is NOT baked in: the sheets' buttons already meet it
/// through their own labels, and callers that sit at `.small` add it on the label.
struct SecondaryButtonStyle: ButtonStyle {
    /// The fill and label roles, exposed so a pure test can measure exactly what is drawn.
    static var roles: (fill: ColorRole, label: ColorRole) { (.controlFill, .inkPrimary) }

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlSize) private var controlSize

    func makeBody(configuration: Configuration) -> some View {
        let roles = Self.roles
        let large = controlSize == .large || controlSize == .extraLarge
        configuration.label
            .foregroundStyle(roles.label.color)
            .padding(.horizontal, large ? Spacing.lg : Spacing.md)
            .padding(.vertical, large ? Spacing.md : Spacing.xs)
            .background(Capsule().fill(roles.fill.color))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
            .contentShape(Capsule())
    }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var secondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

extension View {
    /// Brings a small capsule (`.controlSize(.small)`, 8pt of padding above and below) up to the
    /// 44pt tap minimum. Put it on the button's label: a frame outside the button would grow
    /// the hit area but not the drawn capsule, and padding is added to whatever the label measures.
    func capsuleMinimumTap() -> some View {
        frame(minHeight: Spacing.minTap - 2 * Spacing.xs)
    }
}
