import Testing
import Foundation
@testable import Blockey

/// The New block page's length ruler (docs/ui-spec-new-block.md, 4.1). Pure arithmetic: the
/// view holds no offsets of its own.
@Suite("Length ruler")
struct LengthRulerTests {

    @Test("Offsets are 8 points per 5 minutes from the 5 minute tick")
    func offsets() {
        #expect(LengthRuler.offset(forMinutes: 5) == 0)
        #expect(LengthRuler.offset(forMinutes: 10) == 8)
        #expect(LengthRuler.offset(forMinutes: 60) == 88)
        #expect(LengthRuler.offset(forMinutes: 480) == 760)
    }

    @Test("Offset to minutes at the ends and at an hour")
    func minutesAtKnownOffsets() {
        #expect(LengthRuler.minutes(forOffset: 0, limit: 480) == 5)
        #expect(LengthRuler.minutes(forOffset: 760, limit: 480) == 480)
        #expect(LengthRuler.minutes(forOffset: 88, limit: 480) == 60)
    }

    @Test("Every tick round trips")
    func roundTrip() {
        for m in LengthRuler.tickMinutes {
            #expect(LengthRuler.minutes(forOffset: LengthRuler.offset(forMinutes: m), limit: 480) == m)
        }
    }

    @Test("Halves round up")
    func halfStep() {
        #expect(LengthRuler.minutes(forOffset: 4, limit: 480) == 10)
        #expect(LengthRuler.minutes(forOffset: 3.9, limit: 480) == 5)
        #expect(LengthRuler.minutes(forOffset: 12, limit: 480) == 15)
    }

    @Test("Clamped to 5 and to the limit, and a limit under 5 never builds an empty range")
    func clamps() {
        #expect(LengthRuler.minutes(forOffset: -30, limit: 480) == 5)
        #expect(LengthRuler.minutes(forOffset: 10_000, limit: 480) == 480)
        #expect(LengthRuler.minutes(forOffset: 10_000, limit: 120) == 120)
        #expect(LengthRuler.minutes(forOffset: 10_000, limit: 0) == 5)
        #expect(LengthRuler.minutes(forOffset: 100, limit: 3) == 5)
    }

    @Test("The scroll target is a whole step, held at the limit")
    func snappedOffset() {
        #expect(LengthRuler.snappedOffset(13, limit: 480) == 16)
        #expect(LengthRuler.snappedOffset(9999, limit: 120) == LengthRuler.offset(forMinutes: 120))
        #expect(LengthRuler.snappedOffset(-5, limit: 480) == 0)
    }

    @Test("Ticks: 5 minor, quarter hours medium, hours major")
    func ticks() {
        #expect(LengthRuler.tick(forMinutes: 5) == .minor)
        #expect(LengthRuler.tick(forMinutes: 15) == .medium)
        #expect(LengthRuler.tick(forMinutes: 30) == .medium)
        #expect(LengthRuler.tick(forMinutes: 60) == .major)
        #expect(LengthRuler.tick(forMinutes: 75) == .medium)
        #expect(LengthRuler.tick(forMinutes: 120) == .major)
        #expect(LengthRuler.tick(forMinutes: 480) == .major)
    }

    @Test("Labels: hours always, 15, 30 and 45 only in the first hour and only when asked")
    func labels() {
        #expect(LengthRuler.label(forMinutes: 60, showsSubHour: false) == "1h")
        #expect(LengthRuler.label(forMinutes: 120, showsSubHour: true) == "2h")
        #expect(LengthRuler.label(forMinutes: 480, showsSubHour: true) == "8h")
        for m in [15, 30, 45] {
            #expect(LengthRuler.label(forMinutes: m, showsSubHour: true) == "\(m)")
            #expect(LengthRuler.label(forMinutes: m, showsSubHour: false) == nil)
        }
        // 75 would read "15" and lie: no label after the first hour.
        for m in [75, 90, 105, 135] { #expect(LengthRuler.label(forMinutes: m, showsSubHour: true) == nil) }
        #expect(LengthRuler.label(forMinutes: 5, showsSubHour: true) == nil)
    }

    @Test("96 ascending ticks on the 5 grid")
    func tickList() {
        let ticks = LengthRuler.tickMinutes
        #expect(ticks.count == 96)
        #expect(ticks.first == 5)
        #expect(ticks.last == 480)
        #expect(ticks == ticks.sorted())
        #expect(ticks.allSatisfy { $0 % 5 == 0 })
    }

    @Test("One source for the step, floor and ceiling")
    func sharedConstants() {
        #expect(LengthRuler.step == CustomLength.step)
        #expect(LengthRuler.minimum == CustomLength.minimum)
        #expect(LengthRuler.maximum == ManualEdit.sheetCeilingMinutes)
    }
}
