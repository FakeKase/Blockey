import CoreGraphics
import SwiftUI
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

    /// The measured lines at `category`, of the fonts the chips actually draw: the title is
    /// `chipTitle` (subheadline, semibold) and the micro line is the taller of `micro` (caption2,
    /// rounded) and `chipTitleCompact` (caption2, semibold). Built from `TypeRole.spec`, so a
    /// change to a role changes the measurement with it.
    static func measured(at category: UIContentSizeCategory) -> ChipLines {
        ChipLines(title: TypeRole.chipTitle.uiFont(at: category).lineHeight,
                  micro: Swift.max(TypeRole.micro.uiFont(at: category).lineHeight,
                                   TypeRole.chipTitleCompact.uiFont(at: category).lineHeight))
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

// MARK: - Fonts and sizes

extension TypeRole {
    /// The `UIFont` this role draws at `category`, for measuring. Same style, weight and design as
    /// `font`; the monospaced-digit feature does not change a line's height.
    func uiFont(at category: UIContentSizeCategory) -> UIFont {
        let s = spec
        let traits = UITraitCollection(preferredContentSizeCategory: category)
        let base = UIFont.preferredFont(forTextStyle: Self.uiStyle(s.style), compatibleWith: traits)
        var descriptor = base.fontDescriptor
        if let weight = s.weight {
            descriptor = descriptor.addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: Self.uiWeight(weight)]])
        }
        if s.rounded, let rounded = descriptor.withDesign(.rounded) { descriptor = rounded }
        return UIFont(descriptor: descriptor, size: base.pointSize)
    }

    private static func uiStyle(_ style: Font.TextStyle) -> UIFont.TextStyle {
        switch style {
        case .largeTitle:  return .largeTitle
        case .title:       return .title1
        case .title2:      return .title2
        case .title3:      return .title3
        case .headline:    return .headline
        case .subheadline: return .subheadline
        case .body:        return .body
        case .callout:     return .callout
        case .footnote:    return .footnote
        case .caption:     return .caption1
        case .caption2:    return .caption2
        @unknown default:  return .body
        }
    }

    private static func uiWeight(_ weight: Font.Weight) -> UIFont.Weight {
        switch weight {
        case .ultraLight: return .ultraLight
        case .thin:       return .thin
        case .light:      return .light
        case .medium:     return .medium
        case .semibold:   return .semibold
        case .bold:       return .bold
        case .heavy:      return .heavy
        case .black:      return .black
        default:          return .regular
        }
    }
}

extension TimelineMetrics {
    /// The system's size category for a SwiftUI one. A pure `switch`, so every case is pinned by a
    /// test; the canvas reads `\.dynamicTypeSize`, which is already capped at accessibility1.
    static func category(for size: DynamicTypeSize) -> UIContentSizeCategory {
        switch size {
        case .xSmall:          return .extraSmall
        case .small:           return .small
        case .medium:          return .medium
        case .large:           return .large
        case .xLarge:          return .extraLarge
        case .xxLarge:         return .extraExtraLarge
        case .xxxLarge:        return .extraExtraExtraLarge
        case .accessibility1:  return .accessibilityMedium
        case .accessibility2:  return .accessibilityLarge
        case .accessibility3:  return .accessibilityExtraLarge
        case .accessibility4:  return .accessibilityExtraExtraLarge
        case .accessibility5:  return .accessibilityExtraExtraExtraLarge
        @unknown default:      return .large
        }
    }
}

/// Everything on the canvas that holds text, at one Dynamic Type size
/// (`docs/ui-spec-timeline-accessibility.md` section 2.2).
///
/// A pure function of the size category, built with `UIFontMetrics`, which is what `@ScaledMetric`
/// uses, so the view and the tests read the same numbers and the density matrix is tested against
/// the real runtime values. The canvas stops growing at accessibility1 because `TodayView` caps the
/// environment on the call; this value then reads the capped size.
struct TimelineMetrics: Equatable {
    var hourHeight: CGFloat
    var minimumBlockHeight: CGFloat
    var glyphSlot: CGFloat
    var glyphSlotCompact: CGFloat
    var pillHeight: CGFloat
    /// How far an hour label rises above its rule.
    var labelHang: CGFloat
    /// The gap `pillCoversLabel` adds around the pill.
    var pillClearance: CGFloat
    var topInset: CGFloat
    var lines: ChipLines

    static let baseHourHeight: CGFloat = 64
    static let baseMinimumBlockHeight: CGFloat = 20

    /// The metrics at `category`. Table-backed, because the canvas asks on every geometry call.
    static func make(category: UIContentSizeCategory) -> TimelineMetrics {
        table[category] ?? compute(category)
    }

    private static let table: [UIContentSizeCategory: TimelineMetrics] = {
        let all: [UIContentSizeCategory] = [
            .extraSmall, .small, .medium, .large, .extraLarge, .extraExtraLarge, .extraExtraExtraLarge,
            .accessibilityMedium, .accessibilityLarge, .accessibilityExtraLarge,
            .accessibilityExtraExtraLarge, .accessibilityExtraExtraExtraLarge
        ]
        return Dictionary(uniqueKeysWithValues: all.map { ($0, compute($0)) })
    }()

    private static func compute(_ category: UIContentSizeCategory) -> TimelineMetrics {
        let traits = UITraitCollection(preferredContentSizeCategory: category)
        func scaled(_ base: CGFloat, _ style: UIFont.TextStyle) -> CGFloat {
            UIFontMetrics(forTextStyle: style).scaledValue(for: base, compatibleWith: traits)
        }
        let lines = ChipLines.measured(at: category)
        let reference = ChipLines.measured(at: .large)
        // The larger of the two styles' scalings and of the measured line ratio, so a quarter hour
        // always earns a caption2 line and a half hour a subheadline line whichever grows faster.
        let ratio = Swift.max(lines.micro / reference.micro, lines.title / reference.title)
        let hourHeight = Swift.max(scaled(baseHourHeight, .caption2), scaled(baseHourHeight, .subheadline),
                                   baseHourHeight * ratio)
        // The floor holds one titleOnly line by construction (spec 2.2).
        let minimum = Swift.max(scaled(baseMinimumBlockHeight, .caption2),
                                lines.titleOnlyRequired + Stroke.hairline)
        let pill = Swift.max(scaled(20, .caption2), lines.micro + 2 * Stroke.hairline)
        return TimelineMetrics(hourHeight: hourHeight,
                               minimumBlockHeight: minimum,
                               glyphSlot: scaled(20, .subheadline),
                               glyphSlotCompact: scaled(16, .caption2),
                               pillHeight: pill,
                               labelHang: scaled(5, .caption2),
                               pillClearance: scaled(6, .caption2),
                               topInset: GutterMetrics.topInset(pillHeight: pill),
                               lines: lines)
    }
}

// MARK: - Gutter measurement

/// Measures the 24 hour labels and the widest now-pill string at one size, then hands the widths
/// to the pure `GutterMetrics.choose`. The view and the tests share it (spec 2.4).
enum GutterMeasure {

    struct Choice: Equatable {
        var width: CGFloat
        var form: GutterMetrics.Form
        /// The 24 labels as drawn: one line, or two for the stacked form.
        var labels: [String]
    }

    private static let spaceLike = CharacterSet.whitespacesAndNewlines
        .union(CharacterSet(charactersIn: "\u{202F}\u{00A0}"))

    /// The label for one hour: the hour format the rest of the app uses, with the iOS 17 narrow
    /// no-break space kept (it never breaks a line).
    static func label(for date: Date, locale: Locale, calendar: Calendar) -> String {
        date.formatted(Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).hour())
    }

    private static let lock = NSLock()
    nonisolated(unsafe) private static var cache: [String: Choice] = [:]

    static func choose(locale: Locale, calendar: Calendar, category: UIContentSizeCategory) -> Choice {
        let key = "\(locale.identifier)|\(calendar.identifier)|\(category.rawValue)"
        lock.lock()
        defer { lock.unlock() }
        if let hit = cache[key] { return hit }
        let made = measure(locale: locale, calendar: calendar, category: category)
        cache[key] = made
        return made
    }

    private static func measure(locale: Locale, calendar: Calendar, category: UIContentSizeCategory) -> Choice {
        let font = TypeRole.micro.uiFont(at: category)
        func width(_ text: String) -> CGFloat {
            // 2 pt of tolerance per string (spec 2.4).
            (text as NSString).size(withAttributes: [.font: font]).width + 2
        }
        let midnight = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        let labels = (0..<24).compactMap { hour in
            calendar.date(byAdding: .hour, value: hour, to: midnight)
                .map { label(for: $0, locale: locale, calendar: calendar) }
        }
        let single = labels.map(width)
        // A 12 hour locale has a day period to drop to a second line. A label with no break point
        // (24 hour) has no stacked form.
        let parts = labels.map { $0.components(separatedBy: spaceLike).filter { !$0.isEmpty } }
        let stacked: [CGFloat]? = parts.contains(where: { $0.count > 1 })
            ? parts.map { $0.map(width).max() ?? 0 }
            : nil
        // The widest pill string: the same digits in both clocks.
        let pill = ["23:59", "12:59"].map(width).max() ?? 0
        let choice = GutterMetrics.choose(single: single, stacked: stacked, pill: pill + 2 * Spacing.xxs)
        let drawn: [String]
        if choice.form == .stacked {
            drawn = parts.map { $0.joined(separator: "\n") }
        } else {
            drawn = labels
        }
        return Choice(width: choice.width, form: choice.form, labels: drawn)
    }
}
