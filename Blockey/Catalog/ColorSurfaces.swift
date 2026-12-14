import Foundation

/// The two surfaces a chip is judged against in one appearance.
struct ModeSurfaces: Hashable, Sendable {
    var canvas: SRGB
    var meetingFill: SRGB
}

struct ColorSurfaces: Hashable, Sendable {
    var light: ModeSurfaces
    var dark: ModeSurfaces

    /// The published canvas and meeting fill (Story 1, #11, `docs/design-tokens.md` section 4.1).
    /// Story 1 kept the bytes `docs/category-palette.md` section 1 had assumed, so every category
    /// measurement made against them still stands; only the name changed. This is the one copy:
    /// `Views/DesignSystem/ColorRole` builds `canvas`, `meetingFill` and `onAccent` from it, and
    /// nothing else may hard-code a canvas or meeting colour.
    ///
    /// Meeting fill is `Color.primary` at 5 percent (light) and 6 percent (dark) over the canvas
    /// (`TimelineCanvas.swift:466`), composited in sRGB and rounded to bytes. Once Story 3 paints
    /// it from the token instead, that derivation is history and the bytes are the definition.
    static let published = ColorSurfaces(
        light: ModeSurfaces(canvas: SRGB(rgb: 0xFAF8F5), meetingFill: SRGB(rgb: 0xEEECE9)),
        dark: ModeSurfaces(canvas: SRGB(rgb: 0x1C1C1E), meetingFill: SRGB(rgb: 0x2A2A2C)))

    func mode(isDark: Bool) -> ModeSurfaces { isDark ? dark : light }
}

/// `inkPrimary` from `docs/design-tokens.md` section 4.2, which is also the accent and the text on
/// every category fill (decision D1). It lives here, not in `Views/DesignSystem/ColorRole`, because
/// the palette and the custom derivation are in Catalog and Catalog may not import Views. `ColorRole`
/// reads these two, so the bytes have one copy.
enum InkPrimary {
    static let light = SRGB(rgb: 0x1A1917)
    static let dark = SRGB(rgb: 0xF5F3F0)
}

/// The floors from ADR 005 (assessment table) and the redesign plan section 2. One place, so the
/// assessment and its tests cannot drift apart.
enum ColorFloors {
    static let spineOnCanvas = 3.0
    static let borderOnCanvas = 3.0
    static let onFillOnFill = 4.5
    static let fillOnCanvasRatio = 1.3
    static let fillFromCanvasDeltaE = 8.0
    static let fillFromMeetingDeltaE = 15.0
    static let fillFromOtherCategoryDeltaE = 10.0
}
