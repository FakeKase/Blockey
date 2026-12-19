import SwiftUI

/// What the glyph slot at the leading edge of a timeline chip shows.
///
/// One slot, three possible contents (`docs/ui-spec-chip-anatomy.md` 7.3), so the "done" state
/// A3a adds later is a new value here and not a new layout: the density layouts never change.
enum ChipMark: Equatable {
    /// A block: its category's emoji, or its symbol where emoji cannot render.
    case category(CategoryStyle)
    /// A fixed meeting. A shape, not a colour, because a meeting has no hue.
    case lock
    /// Reserved for A3a. Nothing produces it from data yet; only `isDone` on `BlockChip` does.
    case done

    /// The mark a block's chip shows. Pure, so the one rule `isDone` changes here is pinned by a
    /// test rather than by a screenshot.
    static func forBlock(style: CategoryStyle, isDone: Bool) -> ChipMark {
        isDone ? .done : .category(style)
    }
}

/// Draws a `ChipMark` into the fixed slot the spec gives each density.
///
/// The slot has a fixed size so titles line up between chips whether one shows an emoji or a
/// symbol; the two have different advances.
struct ChipMarkView: View {
    let mark: ChipMark
    let density: ChipDensity
    /// The slot scales with the text (`TimelineMetrics`), so a scaled emoji cannot overlap the title.
    let metrics: TimelineMetrics

    /// The lock is `.caption2` at every density (spec 1.4): it is a quiet mark, not a glyph that
    /// stands in for the category, so it does not grow with the title.
    private var font: Font {
        if mark == .lock || density == .titleOnly { return .caption2 }
        return .subheadline
    }
    private var slot: CGFloat { density == .titleOnly ? metrics.glyphSlotCompact : metrics.glyphSlot }

    var body: some View {
        content
            .font(font)
            .frame(width: slot, height: slot)
            // The meaning is carried by the chip's own label, so the mark is not a second stop.
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var content: some View {
        switch mark {
        case .category(let style):
            if Emoji.isSupported {
                Text(style.emoji)
            } else {
                // inkPrimary, not the spine tint: the spine on its own light fill is 2.4 to 2.6:1,
                // under the 3:1 a non-text glyph needs (spec 6.2). Emoji bring their own colour.
                Image(systemName: style.symbolName)
                    .foregroundStyle(ColorRole.inkPrimary.color)
            }
        case .lock:
            Image(systemName: "lock.fill")
                .foregroundStyle(ColorRole.inkSecondary.color)
        case .done:
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(ColorRole.inkPrimary.color)
        }
    }
}
