import SwiftUI

/// What Today's bottom bar (To do, Add, Plan) shows and allows. Pure, so a test pins it and the
/// view only routes the answers, in the style of `TodayFirstRules`.
enum TodayBottomBarRules {
    // MARK: To do

    /// Nil at zero: no badge at all. Shares the 99 cap with `InboxBadge`, whose accessibility
    /// label ("To do, N tasks") the bar keeps.
    static func badgeText(openTaskCount: Int) -> String? { InboxBadge.countText(openTaskCount) }

    // MARK: Enabled state

    struct Enabled: Equatable {
        var todo: Bool
        var add: Bool
        var plan: Bool
    }

    /// To do is always available (it was in the toolbar on every day). Add needs a free slot,
    /// exactly as the old "Add a block" button did. Both Add and Plan are off on a day that has
    /// passed, where the old bar hid them: they stay in place and dim here so the three items
    /// keep their spacing and To do stays reachable.
    static func enabled(isPastDay: Bool, hasFreeSlot: Bool) -> Enabled {
        Enabled(todo: true, add: !isPastDay && hasFreeSlot, plan: !isPastDay)
    }

    // MARK: Type size

    /// The icons and hit areas stay 56 and 64 pt at every size. The words under them follow the
    /// chrome type scale up to accessibility1 and are hidden above it (E4), because three
    /// labels no longer fit 393 pt wide there; the icons keep their VoiceOver labels.
    static func showsLabels(_ size: DynamicTypeSize) -> Bool { size <= .accessibility1 }

    // MARK: VoiceOver

    static let addLabel = "Add a block"
    static let planLabel = "Plan the day"

    /// Plan opens the same thing "Add my <template>" did: the preview of today's template, or the
    /// template list when none exists for this weekday (or the preview is switched off in Settings,
    /// in which case it writes at once; "adds" is true on both paths).
    static func planHint(templateName: String?) -> String {
        templateName.map { "Adds your \($0) to this day" } ?? "Opens your templates"
    }

    static func addHint(windowProblem: Bool) -> String {
        windowProblem ? "Check the planning window in Blockey\u{2019}s Settings" : ""
    }
}
