import SwiftUI
import UIKit

/// One colour in both appearances. Pure data plus the two faces the UI needs.
struct ColorPair: Hashable, Sendable {
    var light: SRGB
    var dark: SRGB

    init(light: SRGB, dark: SRGB) {
        self.light = light
        self.dark = dark
    }

    init(light: UInt32, dark: UInt32) {
        self.init(light: SRGB(rgb: light), dark: SRGB(rgb: dark))
    }

    func resolved(isDark: Bool) -> SRGB { isDark ? dark : light }

    /// A dynamic colour: the system picks the side per trait collection, so a view never branches
    /// on the colour scheme. Never an alpha over `Color.primary` (design review M10: that is what
    /// put meetings in front of blocks in dark mode).
    var uiColor: UIColor {
        UIColor { traits in resolved(isDark: traits.userInterfaceStyle == .dark).uiColor }
    }
    var color: Color { Color(uiColor: uiColor) }
}

/// Every colour role in `docs/design-tokens.md` section 4, light and dark.
///
/// The hex values live here and nowhere else in app code. `canvas`, `meetingFill` and `onAccent`
/// are built from `ColorSurfaces.published` rather than re-typed, so the four bytes the category
/// palette was measured against have one copy (Views may read Catalog, never the reverse). The two
/// other places the doc says "equals canvas" (`timelineIn` dark, `timelineOut` light) do the same,
/// so a future canvas change cannot leave the timeline zones behind.
///
/// Views read these through `ColorRole` already (Today, the composer); the rest of the
/// screens still use system colours and move over in the later redesign stories.
enum ColorRole: CaseIterable, Sendable {
    // Surfaces (section 4.1)
    case canvas, timelineIn, timelineOut, raised, controlFill, hairline, meetingFill, meetingEdge
    // Ink (section 4.2)
    case inkPrimary, inkSecondary, onFillSecondary, inkTertiary, onAccent
    // Signal (section 4.3)
    case destructive, warning

    /// The accent is ink (owner question Q2, recommendation stands). An alias, not a case, so the
    /// two can never be given different bytes.
    static let accent = ColorRole.inkPrimary

    var pair: ColorPair {
        let s = ColorSurfaces.published
        switch self {
        case .canvas:
            return ColorPair(light: s.light.canvas, dark: s.dark.canvas)
        case .timelineIn:
            // Light is lifted to white; dark equals canvas.
            return ColorPair(light: SRGB(rgb: 0xFFFFFF), dark: s.dark.canvas)
        case .timelineOut:
            // Light equals canvas; dark is canvas under about 40 percent black.
            return ColorPair(light: s.light.canvas, dark: SRGB(rgb: 0x111112))
        case .raised:          return ColorPair(light: 0xFFFFFF, dark: 0x2C2C2E)
        case .controlFill:
            // Light is the meeting fill on purpose, so it is read from there, not re-typed. Dark is one
            // step above `raised`: at 0x2C2C2E it equalled `raised` and secondary buttons vanished.
            return ColorPair(light: s.light.meetingFill, dark: SRGB(rgb: 0x3A3A3C))
        case .hairline:        return ColorPair(light: 0xDFDCD8, dark: 0x3F3F41)
        case .meetingFill:
            return ColorPair(light: s.light.meetingFill, dark: s.dark.meetingFill)
        case .meetingEdge:     return ColorPair(light: 0xB9B5B0, dark: 0x5A5A5C)
        case .inkPrimary:      return ColorPair(light: InkPrimary.light, dark: InkPrimary.dark)
        case .inkSecondary:    return ColorPair(light: 0x4D4A47, dark: 0xA8A5A0)
        case .onFillSecondary: return ColorPair(light: 0x4D4A47, dark: 0xC9C6C1)
        case .inkTertiary:     return ColorPair(light: 0x86827E, dark: 0x7A7773)
        case .onAccent:
            // = canvas, by definition in the doc.
            return ColorPair(light: s.light.canvas, dark: s.dark.canvas)
        case .destructive:     return ColorPair(light: 0xB3261E, dark: 0xFF6B61)
        case .warning:         return ColorPair(light: 0xA85200, dark: 0xFFB340)
        }
    }

    var color: Color { pair.color }
    var uiColor: UIColor { pair.uiColor }
}

/// The armed-slot and selected-row fill: the accent at 8 percent in light, 12 percent in dark.
/// It is translucent by design, so it has no byte pair; what is pinned is the base ink and the
/// two opacities, and the contrast test composites it over `timelineIn`.
enum AccentWash {
    static let lightOpacity = 0.08
    static let darkOpacity = 0.12

    static func opacity(isDark: Bool) -> Double { isDark ? darkOpacity : lightOpacity }

    static var uiColor: UIColor {
        UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            return ColorRole.accent.pair.resolved(isDark: isDark).uiColor
                .withAlphaComponent(opacity(isDark: isDark))
        }
    }
    static var color: Color { Color(uiColor: uiColor) }
}
