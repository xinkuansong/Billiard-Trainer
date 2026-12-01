import Foundation
import SwiftData

/// Rebuildable local projection. Never included in user-data sync DTOs.
@Model final class TrainingReadRecord {
    @Attribute(.unique) var key: String
    var sourceEntity: String
    var sourceID: UUID
    var ownerKey: String
    var sourceRevision: UUID
    var summaryVersion: Int
    var state: String
    var kind: String
    var sourceDate: Date
    var historyDay: Date
    var historySort: Date
    var summary: Data?

    init(sourceEntity: String, sourceID: UUID, ownerKey: String) {
        key = Self.key(entity: sourceEntity, owner: ownerKey, id: sourceID)
        self.sourceEntity = sourceEntity
        self.sourceID = sourceID
        self.ownerKey = ownerKey
        sourceRevision = UUID()
        summaryVersion = TrainingRecordSummary.formatVersion
        state = TrainingSummaryState.pending.rawValue
        kind = ""
        sourceDate = .distantPast
        historyDay = .distantPast
        historySort = .distantPast
    }

    static func key(entity: String, owner: String, id: UUID) -> String {
        // Length-prefix owner to avoid ambiguity if future identifiers contain separators.
        keyPrefix(entity: entity, owner: owner) + id.uuidString
    }

    /// Existing keys end in an uppercase ASCII UUID. These non-persisted helpers
    /// let indexed readers seek directly into one owner/entity's key range.
    static func keyPrefix(entity: String, owner: String) -> String {
        entity + ":" + String(owner.utf8.count) + ":" + owner + ":"
    }
}
