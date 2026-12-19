import CoreGraphics
import UIKit

/// The two line heights a chip's layout is built from, measured at one Dynamic Type size
/// (`docs/ui-spec-timeline-accessibility.md` section 2.3).
///
/// Measured, not scaled from a constant: a ratio-scaled base can disagree with
/// `UIFont.lineHeight` by a point or more, and a chip must never be asked to hold more than it
/// was given. The runtime and the tests use the same measurement.
struct ChipLines: Equatable {
    /// One line of `chipTitle` (`.subheadline`, semibold).
    var title: CGFloat
    /// One line of `micro` and `chipTitleCompact` (`.caption2`).
    var micro: CGFloat

    /// What UIFont measured at the default size and the repo's comments recorded: 20.9 and 16.1.
    static let standard = ChipLines(title: 20.9, micro: 16.1)

    /// The measured lines at `category`.
    static func measured(at category: UIContentSizeCategory) -> ChipLines {
        func height(_ style: UIFont.TextStyle) -> CGFloat {
            UIFont.preferredFont(forTextStyle: style,
                                 compatibleWith: UITraitCollection(preferredContentSizeCategory: category)).lineHeight
        }
        return ChipLines(title: height(.subheadline), micro: height(.caption2))
    }

    /// The smallest chip height that holds `required` points: a chip draws one hairline short of
    /// the height it earns, and the 0.001 only absorbs float noise. No rounding to a tenth: 46.04
    /// must become 47, not 46.
    static func threshold(_ required: CGFloat) -> CGFloat {
        (required + Stroke.hairline - 0.001).rounded(.up)
    }

    /// Title over time.
    var fullThreshold: CGFloat { Self.threshold(title + micro + 2 * Spacing.xxs) }
    /// Title and time on one line.
    var singleThreshold: CGFloat { Self.threshold(title + 2 * Spacing.xxs) }
    /// A second title line is allowed only when it fits above the time.
    var twoLineTitleThreshold: CGFloat { Self.threshold(2 * title + micro + 2 * Spacing.xxs) }
    /// What a `titleOnly` chip needs, hairline excluded.
    var titleOnlyRequired: CGFloat { micro + 2 * ChipDensity.titleOnly.verticalInset }

    /// Title lines a chip of this height may show: 2 only when the time still fits beneath them.
    func titleLineLimit(height: CGFloat) -> Int { height >= twoLineTitleThreshold ? 2 : 1 }
}

/// How wide the hour-label gutter is, chosen from measured label widths so no label truncates
/// (`docs/ui-spec-timeline-accessibility.md` section 2.4). Pure: the view measures, this decides.
enum GutterMetrics {
    static let floorWidth: CGFloat = 52
    static let ceilingWidth: CGFloat = 72
    static let minimumScale: CGFloat = 0.6

    /// The 8 pt gap to the rule and 4 pt of padding.
    private static let labelPadding: CGFloat = 12

    enum Form: Equatable {
        case single
        case stacked
        case scaled(factor: CGFloat)
    }

    /// `single` holds the measured width of all 24 labels on one line; `stacked` the same in two
    /// lines (nil for a 24 hour locale); `pill` is the widest now-pill string. In order: one line
    /// if it fits in 72, else stacked, else the one-line form scaled down (never under 0.6).
    static func choose(single: [CGFloat], stacked: [CGFloat]?, pill: CGFloat) -> (width: CGFloat, form: Form) {
        func need(_ w: CGFloat) -> CGFloat { w.rounded(.up) + labelPadding }
        let pillNeed = pill + labelPadding   // 8 + 4 either way
        let singleMax = single.max() ?? 0

        let singleNeed = Swift.max(need(singleMax), pillNeed)
        if singleNeed <= ceilingWidth { return (Swift.max(floorWidth, singleNeed), .single) }

        if let stacked {
            let stackedNeed = Swift.max(need(stacked.max() ?? 0), pillNeed)
            if stackedNeed <= ceilingWidth { return (Swift.max(floorWidth, stackedNeed), .stacked) }
        }

        let factor = singleMax > 0
            ? Swift.min(1, Swift.max(minimumScale, (ceilingWidth - labelPadding) / singleMax))
            : 1
        return (ceilingWidth, .scaled(factor: factor))
    }

    /// Room above the first hour so the now pill is never clipped: half the pill, rounded up,
    /// and never under `Spacing.sm` (the 12 pt E5b specifies at default size).
    static func topInset(pillHeight: CGFloat) -> CGFloat {
        Swift.max(Spacing.sm, (pillHeight / 2).rounded(.up))
    }
}
