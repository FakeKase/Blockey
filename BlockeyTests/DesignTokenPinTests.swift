import Testing
import SwiftUI
import UIKit
@testable import Blockey

/// Story 1 (#11): every token byte pinned to `docs/design-tokens.md`. The literals below are typed
/// out from the doc on purpose and are not read from `ColorRole`, so a changed byte in the code
/// fails here instead of being compared with itself. Change the doc and this file together.
@Suite("Design tokens: pinned to docs/design-tokens.md")
struct DesignTokenPinTests {

    // Section 4.1, 4.2 and 4.3, light then dark.
    private static let table: [(ColorRole, String, String)] = [
        (.canvas,          "#FAF8F5", "#1C1C1E"),
        (.timelineIn,      "#FFFFFF", "#1C1C1E"),
        (.timelineOut,     "#FAF8F5", "#111112"),
        (.raised,          "#FFFFFF", "#2C2C2E"),
        (.controlFill,     "#EEECE9", "#2C2C2E"),
        (.hairline,        "#DFDCD8", "#3F3F41"),
        (.meetingFill,     "#EEECE9", "#2A2A2C"),
        (.meetingEdge,     "#B9B5B0", "#5A5A5C"),
        (.inkPrimary,      "#1A1917", "#F5F3F0"),
        (.inkSecondary,    "#4D4A47", "#A8A5A0"),
        (.onFillSecondary, "#4D4A47", "#C9C6C1"),
        (.inkTertiary,     "#86827E", "#7A7773"),
        (.onAccent,        "#FAF8F5", "#1C1C1E"),
        (.destructive,     "#B3261E", "#FF6B61"),
        (.warning,         "#A85200", "#FFB340")
    ]

    @Test func tableCoversEveryRole() {
        // A role added to the enum without a pin here fails, rather than going unpinned.
        #expect(Self.table.count == ColorRole.allCases.count)
        for role in ColorRole.allCases {
            #expect(Self.table.contains { $0.0 == role }, "\(role) has no pin")
        }
    }

    @Test(arguments: table.map { $0.0 })
    func pairBytesMatchTheDoc(role: ColorRole) throws {
        let row = try #require(Self.table.first { $0.0 == role })
        #expect(role.pair.light.hex == row.1, "\(role) light")
        #expect(role.pair.dark.hex == row.2, "\(role) dark")
    }

    @Test func accentIsInkPrimary() {
        #expect(ColorRole.accent == .inkPrimary)
    }

    @Test func accentWashOpacities() {
        #expect(AccentWash.lightOpacity == 0.08)
        #expect(AccentWash.darkOpacity == 0.12)
        #expect(AccentWash.opacity(isDark: false) == 0.08)
        #expect(AccentWash.opacity(isDark: true) == 0.12)
    }

    // MARK: One copy of the palette's surface bytes

    @Test func publishedSurfacesAreTheDocumentedBytes() {
        let s = ColorSurfaces.published
        #expect(s.light.canvas.hex == "#FAF8F5")
        #expect(s.dark.canvas.hex == "#1C1C1E")
        #expect(s.light.meetingFill.hex == "#EEECE9")
        #expect(s.dark.meetingFill.hex == "#2A2A2C")
    }

    @Test func canvasMeetingFillAndOnAccentAreBuiltFromThePublishedSurfaces() {
        let s = ColorSurfaces.published
        #expect(ColorRole.canvas.pair == ColorPair(light: s.light.canvas, dark: s.dark.canvas))
        #expect(ColorRole.meetingFill.pair == ColorPair(light: s.light.meetingFill, dark: s.dark.meetingFill))
        #expect(ColorRole.onAccent.pair == ColorRole.canvas.pair)
        // The two other "equals canvas" cells in the doc.
        #expect(ColorRole.timelineIn.pair.dark == s.dark.canvas)
        #expect(ColorRole.timelineOut.pair.light == s.light.canvas)
    }

    // MARK: Dynamic resolution

    private func bytes(_ c: UIColor, dark: Bool) -> (r: Int, g: Int, b: Int, a: CGFloat) {
        let traits = UITraitCollection(userInterfaceStyle: dark ? .dark : .light)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a)
        return (Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded()), a)
    }

    @Test(arguments: table.map { $0.0 })
    func uiColorResolvesPerAppearance(role: ColorRole) {
        for dark in [false, true] {
            let want = role.pair.resolved(isDark: dark)
            let got = bytes(role.uiColor, dark: dark)
            #expect(got.r == SRGB.byte(want.r) && got.g == SRGB.byte(want.g) && got.b == SRGB.byte(want.b),
                    "\(role) \(dark ? "dark" : "light")")
            #expect(got.a == 1, "\(role) must be opaque")
        }
    }

    @Test func lightAndDarkActuallyDifferWhereTheDocSaysTheyDo() {
        // Guards against a dynamic colour that always takes one branch (for example by reading the
        // trait collection at the wrong moment and freezing it).
        let ink = ColorRole.inkPrimary.uiColor
        let l = bytes(ink, dark: false), d = bytes(ink, dark: true)
        #expect(l.r == 0x1A && d.r == 0xF5)
    }

    @Test func accentWashResolvesToInkAtTheDocumentedOpacity() {
        let light = bytes(AccentWash.uiColor, dark: false)
        let dark = bytes(AccentWash.uiColor, dark: true)
        #expect((light.r, light.g, light.b) == (0x1A, 0x19, 0x17))
        #expect((dark.r, dark.g, dark.b) == (0xF5, 0xF3, 0xF0))
        #expect(abs(light.a - 0.08) < 0.005)
        #expect(abs(dark.a - 0.12) < 0.005)
    }

    // MARK: Spacing, radius, stroke

    @Test func spacingScaleIsFourEightTwelveSixteenTwentyFourThirtyTwo() {
        #expect(Spacing.scale == [4, 8, 12, 16, 24, 32])
        #expect(Spacing.xxs == 4 && Spacing.xs == 8 && Spacing.sm == 12)
        #expect(Spacing.md == 16 && Spacing.lg == 24 && Spacing.xl == 32)
        #expect(Spacing.pageMargin == 16)
        #expect(Spacing.minTap == 44)
        #expect(!Spacing.scale.contains(Spacing.minTap), "a tap target is a size, not a space")
    }

    @Test func radiiAreEightTwelveSixteenAndTheSpineHalfItsWidth() {
        #expect(Radius.chip == 8 && Radius.card == 12 && Radius.sheet == 16)
        #expect(Radius.spine == 2)
        #expect(Radius.spine * 2 == Stroke.spineWidth)
    }

    @Test func strokes() {
        #expect(Stroke.hairline == 1 && Stroke.emphasis == 1.5 && Stroke.selection == 2)
        #expect(Stroke.spineWidth == 4)
    }

    // MARK: Type roles

    @Test func thirteenRolesWithTheDocumentedStyles() {
        #expect(TypeRole.allCases.count == 13)
        typealias S = TypeRole.Spec
        let want: [(TypeRole, S)] = [
            (.dayTitle,         S(style: .title3, weight: .semibold, rounded: true)),
            (.stateTitle,       S(style: .title3, weight: .semibold)),
            (.screenTitle,      S(style: .headline, weight: nil)),
            (.rowTitle,         S(style: .body, weight: .regular)),
            (.chipTitle,        S(style: .subheadline, weight: .semibold)),
            (.chipTitleCompact, S(style: .caption2, weight: .semibold)),
            (.control,          S(style: .subheadline, weight: .medium)),
            (.paragraph,        S(style: .subheadline, weight: .regular, secondaryInk: true)),
            (.label,            S(style: .footnote, weight: .medium)),
            (.supporting,       S(style: .footnote, weight: .regular, secondaryInk: true)),
            (.time,             S(style: .footnote, weight: .regular, rounded: true, monospacedDigits: true)),
            (.micro,            S(style: .caption2, weight: .regular, rounded: true, monospacedDigits: true)),
            (.glyph,            S(style: .title2, weight: .regular))
        ]
        #expect(want.count == TypeRole.allCases.count)
        for (role, spec) in want {
            #expect(role.spec == spec, "\(role)")
        }
    }

    @Test func roundedAndTabularFiguresOnlyOnDayTitleTimeAndMicro() {
        let rounded = TypeRole.allCases.filter { $0.spec.rounded }
        #expect(Set(rounded) == [.dayTitle, .time, .micro])
        let mono = TypeRole.allCases.filter { $0.spec.monospacedDigits }
        #expect(Set(mono) == [.time, .micro])
    }

    @Test func noRoleUsesTheRetiredStyles() {
        // `.caption`, `.callout`, `.title` leave the vocabulary; `.title2` survives only as glyph.
        for role in TypeRole.allCases {
            let style = role.spec.style
            #expect(style != .caption && style != .callout && style != .title, "\(role)")
            if style == .title2 { #expect(role == .glyph) }
        }
    }

    @Test func onlyParagraphAndSupportingAreSecondaryInk() {
        #expect(Set(TypeRole.allCases.filter { $0.spec.secondaryInk }) == [.paragraph, .supporting])
    }

    @Test func fontsAreBuiltForEveryRole() {
        // A Font cannot be inspected, so this only proves each role builds without trapping.
        for role in TypeRole.allCases { _ = role.font }
    }
}
