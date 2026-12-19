import SwiftUI

/// The thirteen type roles from `docs/design-tokens.md` section 1.
///
/// Every role is an SF text style, so Dynamic Type works with no extra code and none uses a fixed
/// point size. The canvas cap (`...accessibility1`) is applied once, on the `TimelineCanvas(...)` call in
/// `TodayView` (E4), so the canvas geometry caps with the text. It is not per role.
///
/// The old small text style is retired: every view maps to one of these roles (E7 finished the sweep).
enum TypeRole: CaseIterable, Sendable {
    case dayTitle, stateTitle, screenTitle, rowTitle
    case chipTitle, chipTitleCompact, control
    case paragraph, label, supporting
    case time, micro, glyph

    /// The resolved description of a role. Plain values, so a test can pin the table without
    /// rendering anything (a `Font` cannot be inspected).
    struct Spec: Equatable, Sendable {
        var style: Font.TextStyle
        /// `nil` means the style's own default weight (`.headline` is already semibold, which is
        /// why `screenTitle` is `nil` and not `.semibold`).
        var weight: Font.Weight?
        var rounded: Bool = false
        var monospacedDigits: Bool = false
        /// The doc's "Other" column: these two roles are secondary ink, not just a size.
        var secondaryInk: Bool = false
    }

    var spec: Spec {
        switch self {
        case .dayTitle:         return Spec(style: .title3, weight: .semibold, rounded: true)
        case .stateTitle:       return Spec(style: .title3, weight: .semibold)
        case .screenTitle:      return Spec(style: .headline, weight: nil)
        case .rowTitle:         return Spec(style: .body, weight: .regular)
        case .chipTitle:        return Spec(style: .subheadline, weight: .semibold)
        case .chipTitleCompact: return Spec(style: .caption2, weight: .semibold)
        case .control:          return Spec(style: .subheadline, weight: .medium)
        case .paragraph:        return Spec(style: .subheadline, weight: .regular, secondaryInk: true)
        case .label:            return Spec(style: .footnote, weight: .medium)
        case .supporting:       return Spec(style: .footnote, weight: .regular, secondaryInk: true)
        // Rounded plus tabular figures has not been rendered by anyone yet (open decision D6);
        // check it on the device. Thai falls back silently to the system Thai face, which is fine.
        case .time:             return Spec(style: .footnote, weight: .regular, rounded: true, monospacedDigits: true)
        case .micro:            return Spec(style: .caption2, weight: .regular, rounded: true, monospacedDigits: true)
        // An emoji or symbol used as an icon, never as text.
        case .glyph:            return Spec(style: .title2, weight: .regular)
        }
    }

    /// The `Font` for this role. `Font.system(_:design:weight:)` keeps the text style, so it still
    /// scales with Dynamic Type. A `nil` weight takes the other overload so the style's own default
    /// weight survives (there is no way to pass "no weight" to the one that takes it).
    var font: Font {
        let s = spec
        var font: Font
        if let weight = s.weight {
            font = .system(s.style, design: s.rounded ? .rounded : .default, weight: weight)
        } else {
            font = .system(s.style, design: s.rounded ? .rounded : .default)
        }
        if s.monospacedDigits { font = font.monospacedDigit() }
        return font
    }
}

private struct TypeRoleModifier: ViewModifier {
    let role: TypeRole

    func body(content: Content) -> some View {
        if role.spec.secondaryInk {
            content.font(role.font).foregroundStyle(ColorRole.inkSecondary.color)
        } else {
            content.font(role.font)
        }
    }
}

extension View {
    /// Apply a type role. The two secondary-ink roles (`paragraph`, `supporting`) also set the
    /// foreground, as the token table specifies; every other role leaves colour to the caller.
    func typeRole(_ role: TypeRole) -> some View {
        modifier(TypeRoleModifier(role: role))
    }
}

extension View {
    /// A Form or List section footer. The system footer is `secondaryLabel`, about 3.2:1 on the
    /// light grouped background, under the 4.5 the sheets are held to; the role puts it on
    /// `inkSecondary`, which `DesignTokenContrastTests` measures on every surface a sheet uses.
    func sectionFooter() -> some View { typeRole(.supporting) }

    /// A Form or List section header, same reason as `sectionFooter`. Keeps the system's
    /// uppercasing (the caller does not strip it), so only size, weight and ink change.
    func sectionHeader() -> some View {
        typeRole(.label).foregroundStyle(ColorRole.inkSecondary.color)
    }
}
