import Foundation

/// The arithmetic behind the New block page's horizontal length ruler (`docs/ui-spec-new-block.md`
/// 2.8 and 4.1). The view draws ticks and reads a scroll offset; every conversion between that
/// offset and minutes, and every tick and label decision, is here so it is tested.
///
/// Pure: CoreGraphics' `CGFloat` only, no SwiftUI.
enum LengthRuler {
    /// One tick per 5 minutes, the same grid as the old Custom wheel.
    static let step = CustomLength.step
    static let minimum = CustomLength.minimum
    /// One ceiling for every length control (`ManualEdit.maxMinutes` is capped by it).
    static let maximum = ManualEdit.sheetCeilingMinutes
    /// Horizontal distance between two ticks.
    static let pointsPerStep: CGFloat = 8

    enum Tick: Equatable { case minor, medium, major }

    /// Every tick, ascending: 5, 10, ... 480.
    static var tickMinutes: [Int] { Array(stride(from: minimum, through: maximum, by: step)) }

    /// Scroll offset of the tick for `minutes`. The 5 minute tick sits at 0.
    static func offset(forMinutes minutes: Int) -> CGFloat {
        CGFloat(minutes - minimum) / CGFloat(step) * pointsPerStep
    }

    /// The length a scroll offset reads as: nearest tick, halves up, held to `5...limit`.
    /// `limit` is `ManualEdit.maxMinutes`, which can be under 5 late in the day; `5...0` would
    /// trap, so the floor wins (the same repair as `ManualEdit.stepperRange`).
    static func minutes(forOffset offset: CGFloat, limit: Int) -> Int {
        let steps = Int((offset / pointsPerStep).rounded(.toNearestOrAwayFromZero))
        let raw = minimum + steps * step
        return Swift.min(Swift.max(raw, minimum), Swift.max(minimum, Swift.min(limit, maximum)))
    }

    /// Where a scroll should come to rest: a whole tick, never past the limit.
    static func snappedOffset(_ proposed: CGFloat, limit: Int) -> CGFloat {
        offset(forMinutes: minutes(forOffset: proposed, limit: limit))
    }

    static func tick(forMinutes minutes: Int) -> Tick {
        if minutes % 60 == 0 { return .major }
        if minutes % 15 == 0 { return .medium }
        return .minor
    }

    /// Hours read `1h`..`8h`. In the first hour only, the quarter hours read `15`, `30`, `45`;
    /// after it `75` would read "15" and lie, and the row above the ruler carries the value.
    /// `showsSubHour` is false at accessibility sizes, where those labels collide.
    static func label(forMinutes minutes: Int, showsSubHour: Bool) -> String? {
        if minutes > 0, minutes % 60 == 0 { return "\(minutes / 60)h" }
        if showsSubHour, [15, 30, 45].contains(minutes) { return "\(minutes)" }
        return nil
    }
}
