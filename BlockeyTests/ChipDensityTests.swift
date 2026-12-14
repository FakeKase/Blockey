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
        #expect(ChipDensity(height: 46.9) == .single)
        #expect(ChipDensity(height: 47) == .full)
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

    @Test("At accessibility1 the title-only chip is held at default size, because it would not fit")
    func titleOnlyIsCappedBecauseAccessibility1DoesNotFit() {
        // The reason for the cap, pinned: at accessibility1 the line alone is taller than the chip.
        #expect(Self.lineHeight(.caption2, .accessibilityMedium) > 19)
        #expect(ChipDensity.titleOnly.maxTypeSize == .large)
        #expect(ChipDensity.single.maxTypeSize == .accessibility1)
        #expect(ChipDensity.full.maxTypeSize == .accessibility1)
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
