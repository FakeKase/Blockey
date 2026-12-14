import Foundation

/// The rules behind the composer's "Custom" length chip: which lengths the picker offers, how a
/// value is snapped, and how it is worded. Pure, so the boundaries are tested and the view only
/// draws what this returns.
enum CustomLength {
    /// The picker moves in 5-minute steps. Finer than the 15-minute snap grid on purpose: the
    /// presets already cover the round numbers, and a custom length exists for the odd ones.
    static let step = 5
    static let minimum = 5
    /// The ceiling where there is no slot (the inbox). A task longer than a working day is
    /// almost certainly a typo, and a shorter wheel is quicker to scroll.
    static let inboxMaximum = 8 * 60

    /// The longest length the picker offers. Nil `availableMinutes` means no slot (the inbox).
    /// With a slot it is the free time rounded *down* to a step, so a custom length never claims
    /// time that is not free (fixed events always win). Nil when not even `minimum` fits.
    static func maximum(availableMinutes: Int?) -> Int? {
        guard let availableMinutes else { return inboxMaximum }
        let top = availableMinutes / step * step
        return top >= minimum ? top : nil
    }

    /// Every length the picker offers, ascending. Empty when nothing fits.
    static func options(availableMinutes: Int?) -> [Int] {
        guard let top = maximum(availableMinutes: availableMinutes) else { return [] }
        return Array(stride(from: minimum, through: top, by: step))
    }

    /// `wanted` brought onto the picker's grid: rounded to the nearest step, then limited to the
    /// range. The picker opens on the current length, which may be off the grid (a remembered
    /// 50 is fine, a suggestion's 47 is not) or longer than the free time. Nil when nothing fits.
    static func snapped(_ wanted: Int, availableMinutes: Int?) -> Int? {
        guard let top = maximum(availableMinutes: availableMinutes) else { return nil }
        let rounded = (wanted + step / 2) / step * step
        return Swift.min(Swift.max(rounded, minimum), top)
    }

    /// `50m`, `3h`, `3h 10m`. Unlike `SuggestionChipText.duration`, which writes `1.5h` for the
    /// presets, a custom length is spelled in hours and minutes so `3h 10m` is not `3.2h`.
    static func label(_ minutes: Int) -> String {
        let hours = minutes / 60
        let rest = minutes % 60
        if hours == 0 { return "\(rest)m" }
        return rest == 0 ? "\(hours)h" : "\(hours)h \(rest)m"
    }
}
