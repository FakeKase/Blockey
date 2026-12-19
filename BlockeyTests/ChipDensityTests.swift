import Testing
import Foundation
import CoreGraphics
import UIKit
@testable import Blockey

/// The rule that stops a block drawing outside its own time.
///
/// A chip that will not fit its slot used to overflow it: a flexible frame
/// sizes itself to its content when the content refuses to shrink, and the
/// rigid frame outside then centred the oversized chip, spilling it several
/// points into the blocks above and below. A 30-minute block was the smallest
/// one the stacked layout could not fit, which is why an evening of half-hour
/// blocks looked overlapped.
///
/// These pin the durations to the layout each one gets, in the units the
/// timeline actually uses: 64 points to the hour.
@Suite("Chip density")
struct ChipDensityTests {

    /// The sizes the canvas can show. It stops growing at accessibility1, so accessibility3 and 5
    /// are tested to prove they match it (the cap is applied by the view; the lines are measured
    /// here at each category regardless, and the cap is `cappedCategory`).
    static let categories: [UIContentSizeCategory] = [
        .large, .extraExtraExtraLarge, .accessibilityMedium, .accessibilityExtraExtraLarge,
        .accessibilityExtraExtraExtraLarge
    ]

    /// What the canvas renders at: nothing past accessibility1.
    static func capped(_ category: UIContentSizeCategory) -> UIContentSizeCategory {
        category.isAccessibilityCategory ? .accessibilityMedium : category
    }

    private let hourHeight: CGFloat = 64

    private func density(minutes: Int) -> ChipDensity {
        ChipDensity(height: CGFloat(minutes) / 60 * hourHeight)
    }

    @Test("An hour is roomy enough to stack the time under the title")
    func hourIsFull() {
        #expect(density(minutes: 60) == .full)
        #expect(density(minutes: 90) == .full)
        #expect(density(minutes: 45) == .full)
    }

    @Test("Half an hour puts the title and time on one line")
    func halfHourIsSingleLine() {
        // The regression: 30 minutes is 32pt, and the stacked layout needs 41.
        #expect(density(minutes: 30) == .single)
    }

    @Test("Thresholds sit where the measured line heights need them")
    func thresholds() {
        #expect(density(minutes: 30) == .single)   // 32pt
        #expect(density(minutes: 25) == .titleOnly)
        #expect(density(minutes: 45) == .full)     // 48pt
        #expect(ChipDensity(height: 29.9) == .titleOnly)
        #expect(ChipDensity(height: 30) == .single)
        #expect(ChipDensity(height: 45.9) == .single)
        #expect(ChipDensity(height: 46) == .full)
    }

    @Test("The formula: ceil(required + hairline - 0.001), at the recorded 20.9 and 16.1")
    func formula() {
        let lines = ChipLines.standard
        #expect(lines.fullThreshold == 46)    // 20.9 + 16.1 + 8 = 45.0, plus the hairline
        #expect(lines.singleThreshold == 30)  // 20.9 + 8 = 28.9, plus the hairline
        #expect(lines.twoLineTitleThreshold == 67)
        // No rounding to a tenth: 45.04 of content must ask for 47, not 46.
        #expect(ChipLines.threshold(45.04) == 47)
        #expect(ChipLines.threshold(45.0) == 46)
        // A whole-point requirement is not pushed up by float noise.
        #expect(ChipLines.threshold(29.0) == 30)
    }

    @Test("A second title line only when the time still fits under it")
    func titleLineLimit() {
        let lines = ChipLines.standard
        #expect(lines.titleLineLimit(height: 63) == 1)   // a 60 minute block
        #expect(lines.titleLineLimit(height: 66.9) == 1)
        #expect(lines.titleLineLimit(height: 67) == 2)
    }

    @Test("The measured default lines are pinned, so an OS change is noticed")
    func measuredDefault() {
        // These are NOT the 20.9 and 16.1 the repo's comments recorded and the E4 spec relies on:
        // on the iPhone 17 Pro simulator UIFont measures .subheadline at 17.9 and .caption2 at
        // 13.1 at `large`. `ChipLines.standard` keeps the larger recorded figures, which is the
        // safe side (a chip is asked to hold more, never less than it was given).
        let lines = ChipLines.measured(at: .large)
        #expect(abs(lines.title - 17.9) <= 0.1)
        #expect(abs(lines.micro - 13.13) <= 0.1)
        #expect(lines.title <= ChipLines.standard.title && lines.micro <= ChipLines.standard.micro)
    }

    @Test("A quarter of an hour has room for the title alone")
    func quarterHourIsTitleOnly() {
        #expect(density(minutes: 15) == .titleOnly)
    }

    @Test("Density never grows as a block gets shorter")
    func monotonic() {
        let order: [ChipDensity: Int] = [.titleOnly: 0, .single: 1, .full: 2]
        var previous = 0
        for minutes in stride(from: 5, through: 240, by: 5) {
            let rank = order[density(minutes: minutes)]!
            #expect(rank >= previous, "density went backwards at \(minutes) minutes")
            previous = rank
        }
    }

    @Test("A chip is only allowed a layout its own height can hold")
    func layoutFitsWithinTheSlot() {
        let title = ChipLineHeightTests.lineHeight(.subheadline, .large)
        let micro = ChipLineHeightTests.lineHeight(.caption2, .large)
        let required: [ChipDensity: CGFloat] = [
            .full: title + micro + 2 * ChipDensity.full.verticalInset,
            .single: title + 2 * ChipDensity.single.verticalInset,
            .titleOnly: micro + 2 * ChipDensity.titleOnly.verticalInset
        ]
        // 20pt is the floor the timeline gives even a very short block, and a chip draws one
        // hairline (1pt) less than it earns so that abutting borders do not double.
        for height in stride(from: CGFloat(20), through: 300, by: 1) {
            let chosen = ChipDensity(height: height)
            #expect(required[chosen]! <= height - 1,
                    "\(chosen) needs \(required[chosen]!)pt but draws \(height - 1)pt")
        }
    }
}

/// The line heights the density table in the spec assumed ("the system's approximate values").
@Suite("Chip line heights")
struct ChipLineHeightTests {

    static func lineHeight(_ style: UIFont.TextStyle, _ category: UIContentSizeCategory) -> CGFloat {
        UIFont.preferredFont(forTextStyle: style,
                             compatibleWith: UITraitCollection(preferredContentSizeCategory: category)).lineHeight
    }

    @Test("The title-only chip holds its title at default size in the 19pt a 15 minute block draws")
    func titleOnlyAtDefault() {
        let micro = Self.lineHeight(.caption2, .large)
        #expect(micro + 2 * ChipDensity.titleOnly.verticalInset <= 19)
    }

    @Test("At accessibility1 the title-only line fits the scaled floor, not the unscaled 19pt")
    func titleOnlyScalesAtAccessibility1() {
        // The old test pinned the line as taller than 19pt and held titleOnly at `large`. The hold
        // is gone (E4 2.1): the line still outgrows 19, so the minimum block height scales with
        // caption2 (20 x 29.6 / 16.1 is about 37) and carries it.
        let ax = Self.lineHeight(.caption2, .accessibilityMedium)
        let base = Self.lineHeight(.caption2, .large)
        #expect(ax > 19)
        let scaledFloor = 20 * ax / base
        #expect(scaledFloor - Stroke.hairline >= ax + 2 * ChipDensity.titleOnly.verticalInset)
    }
}

@Suite("Block time labels")
struct TimeRangeTextTests {

    /// Both ends of the range are shown — the end time is the whole point.
    ///
    /// The label is formatted for whoever is reading it, so the test builds its
    /// date in the same calendar the formatter will use. Pinning the date to
    /// UTC and the expectation to "21" would only be testing the machine's
    /// timezone.
    @Test("A range names its start and its end")
    func showsBothEnds() {
        let calendar = Calendar.current
        let start = calendar.date(bySettingHour: 21, minute: 0, second: 0, of: .now)!
        let range = TimeRange(start: start, duration: 30 * 60)
        let text = timeRangeText(range)

        let hour = calendar.component(.hour, from: start)
        #expect(text.contains("\(hour)") || text.contains("\(hour % 12)"))
        #expect(text.contains("30"), "the end time is missing from \(text)")
        // A separator, so the two times cannot be read as one.
        #expect(text.contains("–") || text.contains("-") || text.contains("—"))
    }
}

@Suite("Chip density per size category")
struct ChipDensityPerSizeTests {

    /// 15 minutes is the floor, 30 a single line, 45 and 60 stacked, at every size the canvas
    /// shows. `hourHeight` scales with the text (E4 section 2.2); here it is the larger of the two
    /// style ratios times 64, which is what makes this hold by construction.
    @Test("Density by block length is the same at every size", arguments: ChipDensityTests.categories)
    func matrix(category: UIContentSizeCategory) {
        let size = ChipDensityTests.capped(category)
        let lines = ChipLines.measured(at: size)
        let base = ChipLines.measured(at: .large)
        let hourHeight = 64 * Swift.max(lines.micro / base.micro, lines.title / base.title)
        func density(_ minutes: CGFloat) -> ChipDensity {
            ChipDensity(height: minutes / 60 * hourHeight, lines: lines)
        }
        // The shortest chip is drawn at least the minimum block height, never less than its line.
        #expect(density(30) == .single)
        #expect(density(45) == .full)
        #expect(density(60) == .full)
        #expect(density(15) == .titleOnly)
    }

    @Test("The title-only floor holds one micro line at every size", arguments: ChipDensityTests.categories)
    func titleOnlyFit(category: UIContentSizeCategory) {
        let size = ChipDensityTests.capped(category)
        let lines = ChipLines.measured(at: size)
        let base = ChipLines.measured(at: .large)
        // The 20pt minimum block, scaled with caption2, must hold one title-only line on its own
        // (no max() with the line to rescue it): this is the fit inequality of E4 2.3.
        let scaledTwenty = 20 * lines.micro / base.micro
        #expect(scaledTwenty - Stroke.hairline >= lines.titleOnlyRequired,
                "\(scaledTwenty - Stroke.hairline) does not hold \(lines.titleOnlyRequired)")
    }

    @Test("Density never grows as a block gets shorter, at any size", arguments: ChipDensityTests.categories)
    func monotonic(category: UIContentSizeCategory) {
        let lines = ChipLines.measured(at: ChipDensityTests.capped(category))
        let order: [ChipDensity: Int] = [.titleOnly: 0, .single: 1, .full: 2]
        var previous = 0
        for height in stride(from: CGFloat(10), through: 400, by: 1) {
            let rank = order[ChipDensity(height: height, lines: lines)] ?? 0
            #expect(rank >= previous)
            previous = rank
        }
    }

    @Test("A chip is only given a layout its height can hold, at any size", arguments: ChipDensityTests.categories)
    func fits(category: UIContentSizeCategory) {
        let lines = ChipLines.measured(at: ChipDensityTests.capped(category))
        let required: [ChipDensity: CGFloat] = [
            .full: lines.title + lines.micro + 2 * ChipDensity.full.verticalInset,
            .single: lines.title + 2 * ChipDensity.single.verticalInset,
            .titleOnly: lines.titleOnlyRequired
        ]
        for height in stride(from: lines.titleOnlyRequired + 1, through: 400, by: 1) {
            let chosen = ChipDensity(height: height, lines: lines)
            #expect((required[chosen] ?? .infinity) <= height - Stroke.hairline)
        }
    }

    @Test("At accessibility1 the cap means accessibility3 and 5 measure the same")
    func capIsIdentity() {
        #expect(ChipDensityTests.capped(.accessibilityExtraExtraLarge) == .accessibilityMedium)
        #expect(ChipDensityTests.capped(.accessibilityExtraExtraExtraLarge) == .accessibilityMedium)
        #expect(ChipDensityTests.capped(.extraExtraExtraLarge) == .extraExtraExtraLarge)
    }
}
