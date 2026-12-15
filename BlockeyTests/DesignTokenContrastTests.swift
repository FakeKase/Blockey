import Testing
import Foundation
import UIKit
@testable import Blockey

/// Story 1 (#11): the contrast table of `docs/design-tokens.md` section 5, recomputed from the
/// real tokens. Targets are the doc's (epic section 2, plus the 4.5 sheet-text floor). The
/// designer's reference is the scratchpad script `token_contrast.py`; this is its test form, but it
/// reads `ColorRole` and `CategoryPalette` instead of its own copy of the bytes, so a token change
/// that breaks a pair fails here.
@Suite("Design tokens: contrast")
struct DesignTokenContrastTests {

    private typealias M = CategoryColorMath

    private func c(_ role: ColorRole, _ dark: Bool) -> SRGB { role.pair.resolved(isDark: dark) }

    private func ratio(_ fg: ColorRole, on bg: ColorRole, dark: Bool) -> Double {
        M.contrastRatio(c(fg, dark), c(bg, dark))
    }

    private func check(_ fg: ColorRole, on bg: ColorRole, atLeast target: Double, dark: Bool) {
        let r = ratio(fg, on: bg, dark: dark)
        #expect(r >= target, "\(fg) on \(bg) \(dark ? "dark" : "light"): \(r) < \(target)")
    }

    @Test(arguments: [false, true])
    func inkOnTheSurfacesItSitsOn(dark: Bool) {
        // Aim 7 for primary ink on the three page-level surfaces and the meeting chip.
        for bg in [ColorRole.canvas, .timelineIn, .raised, .meetingFill] {
            check(.inkPrimary, on: bg, atLeast: 7, dark: dark)
        }
        // Secondary ink: 4.5, on every surface it can meet (hour labels, summary lines, meetings).
        for bg in [ColorRole.canvas, .timelineIn, .timelineOut, .raised, .meetingFill] {
            check(.inkSecondary, on: bg, atLeast: 4.5, dark: dark)
        }
        // Tertiary ink carries no words: 3:1 as a non-text mark.
        for bg in [ColorRole.canvas, .raised] {
            check(.inkTertiary, on: bg, atLeast: 3, dark: dark)
        }
    }

    @Test(arguments: [false, true])
    func rulesAndEdges(dark: Bool) {
        // Hour rules are quiet but must be visible: 1.2 in light, 1.5 in dark.
        let floor = dark ? 1.5 : 1.2
        for bg in [ColorRole.canvas, .timelineIn, .timelineOut] {
            check(.hairline, on: bg, atLeast: floor, dark: dark)
        }
        // The meeting edge is deliberately quieter than a block's 3:1 border, but not invisible.
        for bg in [ColorRole.canvas, .meetingFill] {
            let r = ratio(.meetingEdge, on: bg, dark: dark)
            #expect(r >= 1.5 && r < 3, "meetingEdge on \(bg): \(r)")
        }
    }

    @Test(arguments: [false, true])
    func buttonLabelsAndSignals(dark: Bool) {
        check(.onAccent, on: .inkPrimary, atLeast: 4.5, dark: dark)     // accent is ink
        check(.onAccent, on: .destructive, atLeast: 4.5, dark: dark)
        for bg in [ColorRole.canvas, .raised] {
            check(.destructive, on: bg, atLeast: 4.5, dark: dark)
            check(.warning, on: bg, atLeast: 4.5, dark: dark)
        }
        // The now-line is destructive and needs only 3:1, on both timeline zones.
        for bg in [ColorRole.timelineIn, .timelineOut] {
            check(.destructive, on: bg, atLeast: 3, dark: dark)
        }
    }

    @Test(arguments: [false, true], [false, true])
    func primaryButtonLabelClearsItsFill(dark: Bool, destructive: Bool) {
        // Reads the roles the style really draws, so swapping them back to a white label fails.
        let roles = PrimaryButtonStyle.roles(isDestructive: destructive)
        check(roles.label, on: roles.fill, atLeast: 4.5, dark: dark)
    }

    @Test(arguments: [false, true])
    func secondaryButtonLabelClearsItsFill(dark: Bool) {
        // The pair the secondary style really draws (E6), so a role swap fails here.
        let roles = SecondaryButtonStyle.roles
        check(roles.label, on: roles.fill, atLeast: 4.5, dark: dark)
    }

    @Test(arguments: [false, true])
    func armedSlotTextOnTheAccentWash(dark: Bool) {
        // "Tap to place": ink on the wash composited over the window band. Was 3.44 / 4.08 before.
        let wash = M.composite(c(.accent, dark), alpha: AccentWash.opacity(isDark: dark),
                               over: c(.timelineIn, dark))
        let r = M.contrastRatio(c(.inkPrimary, dark), wash)
        #expect(r >= 4.5, "inkPrimary on accentWash \(dark ? "dark" : "light"): \(r)")
    }

    @Test(arguments: [false, true])
    func inkOnEveryCategoryFill(dark: Bool) {
        // The doc measures title ink as inkPrimary (open decision D1). onFill now is inkPrimary
        // (E1), so this is also the floor for every category record.
        // Floor 4.5, aim 7 (dark Gold is the thin one, about 7.3).
        for swatch in CategoryPalette.swatches {
            let fill = swatch.colors.record(isDark: dark).fill
            let title = M.contrastRatio(c(.inkPrimary, dark), fill)
            let secondary = M.contrastRatio(c(.onFillSecondary, dark), fill)
            #expect(title >= 7, "\(swatch.name) inkPrimary \(dark ? "dark" : "light"): \(title)")
            #expect(secondary >= 4.5, "\(swatch.name) onFillSecondary \(dark ? "dark" : "light"): \(secondary)")
        }
    }

    @Test(arguments: [false, true])
    func theZonesNeverMakeABlockHarderToSeeThanTheMeasuredCanvas(dark: Bool) {
        // Doc 5.2: a block can sit on timelineIn or timelineOut, and the palette was measured on
        // canvas. Every fill must clear the same 1.3 floor against all three, and neither zone may
        // be worse than canvas for any fill.
        for swatch in CategoryPalette.swatches {
            let fill = swatch.colors.record(isDark: dark).fill
            let onCanvas = M.contrastRatio(fill, c(.canvas, dark))
            for zone in [ColorRole.timelineIn, .timelineOut] {
                let r = M.contrastRatio(fill, c(zone, dark))
                #expect(r >= ColorFloors.fillOnCanvasRatio, "\(swatch.name) on \(zone): \(r)")
                #expect(r >= onCanvas - 1e-9, "\(swatch.name) on \(zone) \(r) is worse than canvas \(onCanvas)")
            }
        }
    }

    @Test(arguments: [false, true])
    func surfaceStepsAreVisible(dark: Bool) {
        // Section 5.1: no hard target, only "visible". The light window lift is the faint one
        // (1.06, open decision D3), so the bar here is "not zero", not a design judgement.
        #expect(M.contrastRatio(c(.timelineIn, dark), c(.timelineOut, dark)) > 1.05)
        #expect(M.contrastRatio(c(.raised, dark), c(.canvas, dark)) > 1.05)
    }

    // MARK: E7 (#17): the surfaces the sheets and Settings really draw on

    /// What sits behind sheet text that is not a `ColorRole`: Form and List use the system grouped
    /// colours, and a sheet's own page is the system background. Resolved from the real `UIColor`
    /// for each appearance and for the base and elevated levels (a sheet is elevated), so the test
    /// measures what ships and follows Apple if it retunes them. Nothing is typed from memory.
    private static let systemSurfaces: [(name: String, color: UIColor)] = [
        ("systemGroupedBackground", .systemGroupedBackground),
        ("secondarySystemGroupedBackground", .secondarySystemGroupedBackground),
        ("systemBackground", .systemBackground),
    ]

    private static func resolved(_ color: UIColor, dark: Bool, elevated: Bool) -> SRGB {
        let traits = UITraitCollection(traitsFrom: [
            UITraitCollection(userInterfaceStyle: dark ? .dark : .light),
            UITraitCollection(userInterfaceLevel: elevated ? .elevated : .base),
        ])
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a)
        return SRGB(r: Double(r), g: Double(g), b: Double(b))
    }

    @Test(arguments: [false, true])
    func sheetTextClearsEverySurfaceItIsDrawnOn(dark: Bool) {
        // Section footers, headers and `supporting` text are inkSecondary; titles are inkPrimary.
        for (surface, elevated) in Self.systemSurfaces.flatMap({ s in [false, true].map { (s, $0) } }) {
            let bg = Self.resolved(surface.color, dark: dark, elevated: elevated)
            for fg in [ColorRole.inkPrimary, .inkSecondary] {
                let r = M.contrastRatio(c(fg, dark), bg)
                #expect(r >= 4.5, "\(fg) on \(surface.name) elevated=\(elevated) \(dark ? "dark" : "light"): \(r)")
            }
            // Signal ink the sheets use for an icon beside text, and the destructive row label.
            for fg in [ColorRole.destructive, .warning] {
                let r = M.contrastRatio(c(fg, dark), bg)
                #expect(r >= 4.5, "\(fg) on \(surface.name) elevated=\(elevated) \(dark ? "dark" : "light"): \(r)")
            }
        }
    }

    @Test(arguments: [false, true])
    func composerChipsAndTheTitleFieldAreReadableOnControlFill(dark: Bool) {
        // Title field, length chips, unselected category chips and the New chip all sit on
        // controlFill (or a page) with inkPrimary; placeholder and `supporting` on it need 4.5.
        for fg in [ColorRole.inkPrimary, .inkSecondary] {
            check(fg, on: .controlFill, atLeast: 4.5, dark: dark)
        }
        // The outline of an unfilled chip and the unselected-chip edge are a non-text mark.
        for bg in [ColorRole.canvas, .raised] {
            check(.inkTertiary, on: bg, atLeast: 3, dark: dark)
        }
    }

    @Test(arguments: [false, true])
    func selectedCategoryChipTextClearsItsFill(dark: Bool) {
        // The selected composer chip is the category's fill with inkPrimary text and a check mark.
        for swatch in CategoryPalette.swatches {
            let fill = swatch.colors.record(isDark: dark).fill
            let r = M.contrastRatio(c(.inkPrimary, dark), fill)
            #expect(r >= 4.5, "\(swatch.name) chip text \(dark ? "dark" : "light"): \(r)")
        }
    }
    // MARK: E5a (#15): the overlap marker

    /// The marker is a `canvas` disc with a `warning` ring and a `warning` "!", so the one pair is
    /// `warning` on `canvas`, whichever category fill the chip underneath has (the disc is why).
    /// Both colours are resolved from the real `UIColor`s the views use, per appearance, not
    /// typed from the doc. The floor is 4.5 (the "!" is a 10 pt glyph, so text, not 3:1 non-text).
    /// The band pins the measured ratio, 5.12 light and 9.54 dark: the timeline spec's hand
    /// figure of "about 9:1" for dark was a slip (design-tokens section 5 says 9.5, which is right).
    @Test(arguments: [false, true])
    func overlapMarkerPairClearsItsFloor(dark: Bool) {
        let fg = Self.resolved(ColorRole.warning.pair.uiColor, dark: dark, elevated: false)
        let bg = Self.resolved(ColorRole.canvas.pair.uiColor, dark: dark, elevated: false)
        let r = M.contrastRatio(fg, bg)
        #expect(r >= 4.5, "overlap marker \(dark ? "dark" : "light"): \(r)")
        let expected = dark ? 9.54 : 5.12
        #expect(abs(r - expected) < 0.05, "overlap marker \(dark ? "dark" : "light") moved: \(r), pinned \(expected)")
    }
}
