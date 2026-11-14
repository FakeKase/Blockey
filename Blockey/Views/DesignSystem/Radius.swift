import CoreGraphics

/// Corner radii from `docs/design-tokens.md` section 3: 8 / 12 / 16 plus capsule. This departs
/// from the epic's 10 / 14 (open decision D2): chips are 8 in the code today, and 8 stays under
/// half the 20pt minimum chip height, so the shortest chip does not turn into a pill.
///
/// There is deliberately no `capsule` constant. A capsule is `Capsule()`, a shape rather than a
/// number, and any control whose radius would exceed half its height should use it.
enum Radius {
    /// Half the 4pt category spine width.
    static let spine: CGFloat = 2
    /// Timeline chips (block and meeting), the armed-slot overlay, picker swatch tiles, previews.
    static let chip: CGFloat = 8
    /// Cards, composer field, banner, preview well, emoji well.
    static let card: CGFloat = 12
    /// The largest floating surface (the empty-day card).
    static let sheet: CGFloat = 16
}
