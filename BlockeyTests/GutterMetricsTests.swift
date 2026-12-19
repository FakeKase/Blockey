import Testing
import Foundation
import CoreGraphics
@testable import Blockey

/// E4 (#14) sections 2.4 and 2.6: the gutter is sized from the measured labels, never truncating.
@Suite("Gutter metrics")
struct GutterMetricsTests {

    @Test("Short labels keep the 52 floor")
    func floor() {
        let r = GutterMetrics.choose(single: [20, 28, 30], stacked: nil, pill: 30)
        #expect(r.form == .single)
        #expect(r.width == 52)
    }

    @Test("A wider label grows the gutter by its width plus 12")
    func grows() {
        let r = GutterMetrics.choose(single: [40, 58.2], stacked: nil, pill: 30)
        #expect(r.form == .single)
        #expect(r.width == 71)   // ceil(58.2) + 12
    }

    @Test("The pill alone can widen the gutter, by pill plus 8 and 4")
    func pillWidens() {
        let r = GutterMetrics.choose(single: [20], stacked: nil, pill: 58)
        #expect(r.form == .single)
        #expect(r.width == 70)
    }

    @Test("Exactly 72 still fits single; one point over does not")
    func ceiling() {
        #expect(GutterMetrics.choose(single: [60], stacked: nil, pill: 30).form == .single)
        #expect(GutterMetrics.choose(single: [60], stacked: nil, pill: 30).width == 72)
        #expect(GutterMetrics.choose(single: [60.5], stacked: [30], pill: 30).form == .stacked)
    }

    @Test("Too wide for one line, a 12 hour locale stacks, and the width never passes 72")
    func stacked() {
        let r = GutterMetrics.choose(single: [90], stacked: [40], pill: 30)
        #expect(r.form == .stacked)
        #expect(r.width == 52)
        let wide = GutterMetrics.choose(single: [90], stacked: [55], pill: 30)
        #expect(wide.form == .stacked)
        #expect(wide.width == 67)
    }

    @Test("Last resort scales the label to fit 72, never below 0.6")
    func scaled() {
        let r = GutterMetrics.choose(single: [100], stacked: nil, pill: 30)
        #expect(r.width == 72)
        #expect(r.form == .scaled(factor: 0.6))
        let huge = GutterMetrics.choose(single: [300], stacked: [200], pill: 30)
        #expect(huge.width == 72)
        #expect(huge.form == .scaled(factor: 0.6))
        let mild = GutterMetrics.choose(single: [80], stacked: nil, pill: 30)
        #expect(mild.form == .scaled(factor: 0.75))
    }

    @Test("A pill too wide for the stacked form falls through to scaling")
    func pillForcesScale() {
        let r = GutterMetrics.choose(single: [90], stacked: [40], pill: 65)
        #expect(r.width == 72)
        if case .scaled = r.form {} else { Issue.record("expected scaled, got \(r.form)") }
    }

    @Test("The top inset is half the pill, rounded up, never under 12")
    func topInset() {
        #expect(GutterMetrics.topInset(pillHeight: 20) == 12)
        #expect(GutterMetrics.topInset(pillHeight: 24) == 12)
        #expect(GutterMetrics.topInset(pillHeight: 37) == 19)
        #expect(GutterMetrics.topInset(pillHeight: 37.2) == 19)
    }
}
