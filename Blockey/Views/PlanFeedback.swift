import SwiftUI

/// One haptic channel for the outcome of a plan action: place a task, Add my Workday, Place all,
/// and a sheet Save that overlaps a meeting. View layer, because it exists to feed
/// `.sensoryFeedback` (`docs/ui-spec-timeline-touch.md` section 8, addendum R1).
///
/// `id` is bumped on every outcome, so the same outcome twice in a row fires twice. A background
/// `reload()` never touches it, so a calendar change cannot buzz the phone.
struct PlanFeedback: Equatable {
    enum Kind: Equatable {
        case success, warning, error
    }

    private(set) var id = 0
    private(set) var kind: Kind = .success

    mutating func fire(_ kind: Kind) {
        id += 1
        self.kind = kind
    }

    /// The kind comes from the message the user is about to read, so the buzz and the banner agree.
    static func kind(isWarning: Bool) -> Kind { isWarning ? .warning : .success }
}

extension PlanFeedback.Kind {
    var feedback: SensoryFeedback {
        switch self {
        case .success: return .success
        case .warning: return .warning
        case .error:   return .error
        }
    }
}
