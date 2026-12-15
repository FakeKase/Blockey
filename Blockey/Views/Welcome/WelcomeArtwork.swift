import SwiftUI

/// The decorative drawings on the welcome slides (docs/ui-spec-onboarding.md 3.1). Shapes and one
/// SF Symbol only: no bitmap, no emoji, no text, no animation. Every colour comes from `ColorRole`
/// or the category catalog, so light and dark follow with no branching. The caller hides all of it
/// from VoiceOver; the headline and body carry every meaning.

/// One chip on a `MiniTimeline`, placed by fractions of the card's height.
struct MiniChipSpec: Identifiable {
    enum Kind {
        case block(String)   // a category slug
        case meeting
        case freeSlot
    }
    let id = UUID()
    let kind: Kind
    let start: Double
    let length: Double
}

/// A block chip drawn like the real one on the timeline: 8 pt radius, category fill, 1 pt border
/// and a 4 pt spine on the leading edge. Meetings and the free slot use the app's own recipes.
struct MiniChip: View {
    @Environment(\.categoryCatalog) private var catalog
    let kind: MiniChipSpec.Kind

    var body: some View {
        switch kind {
        case .block(let slug):
            let style = catalog.style(slug)
            RoundedRectangle(cornerRadius: Radius.chip)
                .fill(style.fill)
                .overlay(RoundedRectangle(cornerRadius: Radius.chip)
                    .strokeBorder(style.border, lineWidth: Stroke.hairline))
                .overlay(alignment: .leading) {
                    RoundedRectangle(cornerRadius: Radius.spine)
                        .fill(style.spine)
                        .frame(width: Stroke.spineWidth)
                        .padding(.vertical, Stroke.hairline)
                        .padding(.leading, Stroke.hairline)
                }
                // The spine's inset corners would otherwise poke past the chip's rounded corners.
                .clipShape(RoundedRectangle(cornerRadius: Radius.chip))
        case .meeting:
            // Quieter than any block by construction: no hue, no spine, a solid edge (only the free
            // slot is dashed, so dashed reads as "available").
            RoundedRectangle(cornerRadius: Radius.chip)
                .fill(ColorRole.meetingFill.color)
                .overlay(RoundedRectangle(cornerRadius: Radius.chip)
                    .strokeBorder(ColorRole.meetingEdge.color, lineWidth: Stroke.hairline))
        case .freeSlot:
            // The armed-slot recipe: wash, dashed accent edge, a plus.
            RoundedRectangle(cornerRadius: Radius.chip)
                .fill(AccentWash.color)
                .overlay(RoundedRectangle(cornerRadius: Radius.chip)
                    .strokeBorder(ColorRole.accent.color,
                                  style: StrokeStyle(lineWidth: Stroke.emphasis, dash: [4, 3])))
                .overlay(Image(systemName: "plus")
                    .font(.system(.footnote, weight: .semibold))
                    .foregroundStyle(ColorRole.inkPrimary.color))
        }
    }
}

/// A card with hour rules and chips positioned by fraction of its height.
struct MiniTimeline: View {
    let chips: [MiniChipSpec]
    var height: CGFloat
    var width: CGFloat = 280

    private let inset = Spacing.xs

    var body: some View {
        let inner = height - inset * 2
        ZStack(alignment: .topLeading) {
            ForEach(1..<4) { i in
                Rectangle()
                    .fill(ColorRole.hairline.color)
                    .frame(height: Stroke.hairline)
                    .offset(y: inner * CGFloat(i) / 4)
            }
            .padding(.horizontal, 0)
            ForEach(chips) { chip in
                MiniChip(kind: chip.kind)
                    .frame(height: max(inner * chip.length, 12))
                    .padding(.horizontal, Spacing.sm)
                    .offset(y: inner * chip.start)
            }
        }
        .padding(.vertical, inset)
        .frame(width: width, height: height, alignment: .topLeading)
        .background(ColorRole.raised.color, in: RoundedRectangle(cornerRadius: Radius.card))
        .overlay(RoundedRectangle(cornerRadius: Radius.card)
            .strokeBorder(ColorRole.hairline.color, lineWidth: Stroke.hairline))
        .clipShape(RoundedRectangle(cornerRadius: Radius.card))
    }
}

/// The artwork for one slide. Hidden from accessibility by the caller's container.
struct WelcomeArtwork: View {
    let page: Int

    /// Capped to 280 so the artwork never crowds the text at large (non-accessibility) sizes.
    @ScaledMetric(relativeTo: .title3) private var scaledHeight: CGFloat = 200
    @ScaledMetric(relativeTo: .title3) private var symbolSize: CGFloat = 56

    private var height: CGFloat { min(scaledHeight, 280) }

    var body: some View {
        Group {
            switch page {
            case 0: blocks
            case 1: meetings
            case 2: templates
            default: calendar
            }
        }
        .accessibilityHidden(true)
    }

    private var blocks: some View {
        MiniTimeline(chips: [
            MiniChipSpec(kind: .block("deep"), start: 0.03, length: 0.36),
            MiniChipSpec(kind: .block("admin"), start: 0.43, length: 0.2),
            MiniChipSpec(kind: .block("rest"), start: 0.67, length: 0.28),
        ], height: height)
    }

    private var meetings: some View {
        MiniTimeline(chips: [
            MiniChipSpec(kind: .block("deep"), start: 0.03, length: 0.2),
            MiniChipSpec(kind: .freeSlot, start: 0.27, length: 0.18),
            MiniChipSpec(kind: .meeting, start: 0.49, length: 0.24),
            MiniChipSpec(kind: .block("personal"), start: 0.77, length: 0.2),
        ], height: height)
    }

    private var templates: some View {
        VStack(spacing: Spacing.xs) {
            VStack(spacing: Spacing.xxs) {
                ForEach(["deep", "admin", "rest"], id: \.self) { slug in
                    MiniChip(kind: .block(slug)).frame(height: 18)
                }
            }
            .padding(Spacing.xs)
            .frame(width: 168)
            .background(ColorRole.raised.color, in: RoundedRectangle(cornerRadius: Radius.card))
            .overlay(RoundedRectangle(cornerRadius: Radius.card)
                .strokeBorder(ColorRole.hairline.color, lineWidth: Stroke.hairline))
            Image(systemName: "arrow.down")
                .font(.system(.body, weight: .medium))
                .foregroundStyle(ColorRole.inkTertiary.color)
            MiniTimeline(chips: [
                MiniChipSpec(kind: .block("deep"), start: 0.06, length: 0.34),
                MiniChipSpec(kind: .block("admin"), start: 0.45, length: 0.2),
                MiniChipSpec(kind: .block("rest"), start: 0.7, length: 0.25),
            ], height: min(height * 0.55, 120))
        }
    }

    private var calendar: some View {
        Image(systemName: "calendar.day.timeline.left")
            .font(.system(size: symbolSize, weight: .light))
            .foregroundStyle(ColorRole.inkPrimary.color)
            .frame(width: 128, height: 128)
            .background(Circle().fill(ColorRole.controlFill.color))
    }
}
