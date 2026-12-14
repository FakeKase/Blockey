import Foundation

/// Words on the Templates screen. Pure so the one rule that was wrong (`15.0h`) is pinned by a
/// test rather than found on a phone.
enum TemplateCopy {

    /// A total length in hours: `1.5h`, `15h`, `0.5h`. One decimal only when there is a
    /// fraction, so a whole number of hours never reads `15.0h`.
    ///
    /// Rounds to one decimal first and strips on the rounded value, so 59.97 minutes' worth of
    /// float noise cannot print as `1.0h` and then dodge the strip. `String(format:)` and not a
    /// `FormatStyle`: the separator stays a full stop, as the old string did, and the `h` is not
    /// localised away.
    static func hours(minutes: Int) -> String {
        let tenths = (Double(minutes) / 60 * 10).rounded()
        if tenths.truncatingRemainder(dividingBy: 10) == 0 { return "\(Int(tenths / 10))h" }
        return String(format: "%.1fh", tenths / 10)
    }

    /// The second line of a template row: `3 blocks · 6.5h`, or `Empty`.
    static func subtitle(blockCount: Int, totalMinutes: Int) -> String {
        if blockCount == 0 { return "Empty" }
        return "\(blockCount) block\(blockCount == 1 ? "" : "s") \u{00B7} \(hours(minutes: totalMinutes))"
    }
}
