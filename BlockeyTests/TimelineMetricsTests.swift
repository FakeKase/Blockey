import Testing
import Foundation
import SwiftUI
import UIKit
@testable import Blockey

/// E4 (#14) view-half pure pieces: the size mapping, the runtime metrics, the gutter fit, stable keys.
@Suite("Timeline metrics")
struct TimelineMetricsTests {

    static let sizes: [DynamicTypeSize] = [
        .xSmall, .small, .medium, .large, .xLarge, .xxLarge, .xxxLarge,
        .accessibility1, .accessibility2, .accessibility3, .accessibility4, .accessibility5
    ]

    /// The canvas renders at the environment size after `TodayView` caps it.
    static func capped(_ size: DynamicTypeSize) -> DynamicTypeSize { min(size, .accessibility1) }

    @Test("Every DynamicTypeSize maps to its own UIContentSizeCategory", arguments: sizes)
    func mapping(size: DynamicTypeSize) {
        let category = TimelineMetrics.category(for: size)
        #expect(category.isAccessibilityCategory == size.isAccessibilitySize)
        #expect(Set(Self.sizes.map(TimelineMetrics.category(for:))).count == Self.sizes.count)
        #expect(TimelineMetrics.category(for: .large) == .large)
        #expect(TimelineMetrics.category(for: .accessibility1) == .accessibilityMedium)
    }

    @Test("Density by length, from the runtime metrics, at every size the canvas can show", arguments: sizes)
    func density(size: DynamicTypeSize) {
        let m = TimelineMetrics.make(category: TimelineMetrics.category(for: Self.capped(size)))
        func chip(_ minutes: CGFloat) -> ChipDensity {
            ChipDensity(height: Swift.max(m.minimumBlockHeight, minutes / 60 * m.hourHeight), lines: m.lines)
        }
        #expect(chip(15) == .titleOnly)
        #expect(chip(30) == .single)
        #expect(chip(45) == .full)
        #expect(chip(60) == .full)
    }

    @Test("A 15 minute chip's floor holds a titleOnly line, at every size", arguments: sizes)
    func titleOnlyFits(size: DynamicTypeSize) {
        let m = TimelineMetrics.make(category: TimelineMetrics.category(for: Self.capped(size)))
        #expect(m.minimumBlockHeight - Stroke.hairline >= m.lines.titleOnlyRequired)
        #expect(m.pillHeight >= m.lines.micro)
    }

    @Test("Past accessibility1 the capped metrics are the accessibility1 metrics")
    func capIsIdentity() {
        let one = TimelineMetrics.make(category: TimelineMetrics.category(for: .accessibility1))
        for size in [DynamicTypeSize.accessibility3, .accessibility5] {
            #expect(TimelineMetrics.make(category: TimelineMetrics.category(for: Self.capped(size))) == one)
        }
        #expect(one.hourHeight > TimelineMetrics.baseHourHeight)
    }

    @Test("The default size keeps the 64 pt hour and the 20 pt floor")
    func defaults() {
        let m = TimelineMetrics.make(category: .large)
        #expect(m.hourHeight == 64)
        #expect(m.minimumBlockHeight == 20)
        #expect(m.topInset == 12)
    }

    @Test("The pill rule scales with the pill and keeps its meaning at default")
    func scaledPill() {
        #expect(TimelineCanvas.pillCoversLabel(hourY: 100, nowY: 109, pillHeight: 36, clearance: 9))
        #expect(!TimelineCanvas.pillCoversLabel(hourY: 100, nowY: 127, pillHeight: 36, clearance: 9))
        #expect(TimelineCanvas.pillCoversLabel(hourY: 640, nowY: 655.9))
    }

    // MARK: Gutter

    private func locale(_ id: String, twelve: Bool) -> Locale {
        let base = Locale(identifier: id)
        return Locale(languageCode: base.language.languageCode, script: nil, languageRegion: base.region)
            .withHourCycle(twelve ? .oneToTwelve : .zeroToTwentyThree)
    }

    @Test("The chosen gutter form fits every label, in four clocks, at three sizes")
    func gutterFits() {
        let cal = Calendar(identifier: .gregorian)
        let cases: [(String, Bool)] = [("en_US", true), ("en_GB", false), ("th_TH", false), ("th_TH", true)]
        for (id, twelve) in cases {
            for category in [UIContentSizeCategory.large, .extraExtraExtraLarge, .accessibilityMedium] {
                let loc = locale(id, twelve: twelve)
                let choice = GutterMeasure.choose(locale: loc, calendar: cal, category: category)
                #expect(choice.width >= 52 && choice.width <= 72, "\(id) \(twelve) \(category.rawValue)")
                #expect(choice.labels.count == 24)
                // One line of the micro font must fit the frame the canvas gives (width - 8), or the
                // form must be stacked or scaled, which are measured to fit by `choose`.
                if choice.form == .single {
                    let font = TypeRole.micro.uiFont(at: category)
                    for label in choice.labels {
                        let w = (label as NSString).size(withAttributes: [.font: font]).width
                        #expect(w <= choice.width - 8, "\(label) needs \(w) in \(choice.width - 8)")
                    }
                }
            }
        }
    }
}

private extension Locale {
    func withHourCycle(_ cycle: Locale.HourCycle) -> Locale {
        var c = Locale.Components(locale: self)
        c.hourCycle = cycle
        return Locale(components: c)
    }
}

@Suite("Block stable keys")
struct BlockStableKeysTests {
    private func block(_ id: String, uuid: UUID?, fixed: Bool = false) -> Block {
        let range = TimeRange(start: Date(timeIntervalSince1970: 1_800_000_000), duration: 1800)
        let kind: Block.Kind = fixed ? .fixed : .block(uuid.map { BlockToken(id: $0, categorySlug: "x", sourceTaskID: nil) })
        return Block(id: id, title: "t", range: range, kind: kind)
    }

    @Test("A lone token uses its uuid; a fixed or tokenless block uses its id")
    func lone() {
        let u = UUID()
        let keys = Block.stableKeys(for: [block("a", uuid: u), block("b", uuid: nil), block("c", uuid: nil, fixed: true)])
        #expect(keys == [u.uuidString, "b", "c"])
    }

    @Test("Two blocks sharing one uuid both fall back to their ids, so keys stay unique")
    func shared() {
        let u = UUID()
        let keys = Block.stableKeys(for: [block("a", uuid: u), block("b", uuid: u), block("c", uuid: UUID())])
        #expect(Array(keys.prefix(2)) == ["a", "b"])
        #expect(Set(keys).count == 3)
    }
}

extension BlockStableKeysTests {
    @Test("Repeating fixed events that share an identifier still get distinct keys")
    func repeatedFixedIds() {
        let range = TimeRange(start: Date(timeIntervalSince1970: 1_800_000_000), duration: 1800)
        let a = Block(id: "same", title: "t", range: range, kind: .fixed)
        let keys = Block.stableKeys(for: [a, a, a])
        #expect(Set(keys).count == 3)
        #expect(keys[0] == "same")
    }
}

@Suite("TimelineSpeech header and actions")
struct TimelineSpeechHeaderTests {
    @Test("The summary is spelled out for VoiceOver")
    func summary() {
        #expect(TimelineSpeech.spokenSummary("3 blocks · 4h free") == "3 blocks, 4 hours free")
        #expect(TimelineSpeech.spokenSummary("1 block · 1h free") == "1 block, 1 hour free")
        #expect(TimelineSpeech.spokenSummary("2 blocks · 45 min free") == "2 blocks, 45 minutes free")
        #expect(TimelineSpeech.spokenSummary("Nothing blocked") == "Nothing blocked")
    }

    @Test("All-day events read as one list")
    func allDay() {
        #expect(TimelineSpeech.allDayValue(titles: ["Holiday"]) == "Holiday")
        #expect(TimelineSpeech.allDayValue(titles: ["Holiday", "Exam week"]).contains("Exam week"))
    }

    @Test("The four rotor actions are named and ordered")
    func names() {
        #expect(AccessibilityNudge.allCases.map(TimelineSpeech.actionName) == [
            "Move 15 minutes earlier", "Move 15 minutes later",
            "Make 15 minutes longer", "Make 15 minutes shorter"
        ])
    }
}
