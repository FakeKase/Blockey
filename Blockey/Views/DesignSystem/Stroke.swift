import CoreGraphics

/// Line widths from `docs/design-tokens.md` section 3. Where the code disagrees today (the spine
/// is 3pt, the swatch selection ring 3pt) these are the target values, applied by the story that
/// owns each file.
enum Stroke {
    /// Borders, hour rules, dividers.
    static let hairline: CGFloat = 1
    /// The now-line and dashed wells.
    static let emphasis: CGFloat = 1.5
    /// Selected swatch and emoji rings.
    static let selection: CGFloat = 2
    /// The category spine's width (the epic specifies 4; the code draws 3).
    static let spineWidth: CGFloat = 4
}
