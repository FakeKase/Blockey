import Foundation
import SwiftData

/// Retired: this was the streak's only stored fact, and nothing writes or reads it now. The class
/// stays in the schema so the store schema, existing on-device rows and Backup v2 stay compatible
/// (removing a model changes the store). Do not add readers; delete only with a planned migration.
@Model
final class ActivityDay {
    @Attribute(.unique) var key: String
    var recordedAt: Date

    init(key: String, recordedAt: Date = .now) {
        self.key = key
        self.recordedAt = recordedAt
    }
}
