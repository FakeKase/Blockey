import CoreGraphics

/// The spacing scale from `docs/design-tokens.md` section 2: 4, 8, 12, 16, 24, 32. Applies to
/// padding, stack spacing and the gaps between siblings. Nothing applies these yet (Story 1 adds
/// tokens and changes no view); Stories 3, 6, 7 and 8 do, in the files each owns.
///
/// Named by step, not by value, so a later retune of one step does not leave a lie like
/// `Spacing.eight == 9` in every call site.
enum Spacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32

    /// The one horizontal margin for the day header, action bar, banner and every sheet.
    static let pageMargin: CGFloat = 16

    /// Every step, ascending. Exists so the test can pin the whole scale and so a view that wants
    /// to assert "on the scale" has something to ask.
    static let scale: [CGFloat] = [xxs, xs, sm, md, lg, xl]

    /// Smallest comfortable tap target. A size, not a space: it is not on the scale and never
    /// shrinks to land on it.
    static let minTap: CGFloat = 44
}
