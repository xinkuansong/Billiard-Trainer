import Foundation

/// Compact facts extracted from an already validated in-memory recording.
/// No encoded trajectory is retained or decoded a second time during save.
struct TrainingSimulationReadInput: Sendable {
    let key: TrainingRecordKey
    let kind: String
    let compatible: Bool
    let hasAnswers: Bool
    let startedAt: Date
    let title: String
    let detail: String
    let activeMinutes: Int?
}

extension TrainingSimulationReadInput {
    init(_ record: AccuracyPracticeRecord) {
        key = .init(ownerKey: record.ownerKey, id: record.id)
        kind = "simulatedAccuracy"
        compatible = record.version == AccuracyPracticeRecord.payloadVersion
        hasAnswers = !record.attempts.isEmpty
        startedAt = record.startedAt; title = record.displayName
        detail = "\(record.validAttempts.count)题 · 进球 \(record.successCount)"; activeMinutes = nil
    }
    init(_ record: SeparationPracticeRecord) {
        key = .init(ownerKey: record.ownerKey, id: record.id)
        kind = "separationPractice"
        compatible = record.version == SeparationPracticeRecord.payloadVersion
        hasAnswers = !record.attempts.isEmpty
        startedAt = record.startedAt; title = record.displayName
        detail = record.historyDetail; activeMinutes = nil
    }
    init(_ record: TwoBallPracticeRecord) {
        key = .init(ownerKey: record.ownerKey, id: record.id)
        kind = "twoBallPractice"
        compatible = record.version == TwoBallPracticeRecord.payloadVersion
        hasAnswers = !record.attempts.isEmpty
        startedAt = record.startedAt; title = record.displayName
        detail = record.historyDetail; activeMinutes = nil
    }
    init(_ record: ThreeBallPracticeRecord) {
        key = .init(ownerKey: record.ownerKey, id: record.id)
        kind = "threeBallPractice"
        compatible = record.isCompatible
        hasAnswers = !record.attempts.isEmpty
        startedAt = record.startedAt; title = record.displayName
        detail = record.historyDetail; activeMinutes = nil
    }
    init(_ record: KBallPracticeRecord) {
        key = .init(ownerKey: record.ownerKey, id: record.id)
        kind = "kBallPractice"
        compatible = record.version == KBallPracticeRecord.payloadVersion
        hasAnswers = !record.attempts.isEmpty
        startedAt = record.startedAt; title = record.displayName
        detail = record.historyDetail; activeMinutes = nil
    }
    init(_ record: KickPracticeRecord) {
        key = .init(ownerKey: record.ownerKey, id: record.id)
        kind = "kickPractice"
        compatible = record.version == KickPracticeRecord.payloadVersion
        hasAnswers = !record.attempts.isEmpty
        startedAt = record.startedAt; title = record.displayName
        detail = record.historyDetail; activeMinutes = nil
    }
    init(_ record: BankPracticeRecord) {
        key = .init(ownerKey: record.ownerKey, id: record.id)
        kind = "bankPractice"
        compatible = record.version == BankPracticeRecord.payloadVersion
        hasAnswers = !record.attempts.isEmpty
        startedAt = record.startedAt; title = record.displayName
        detail = record.historyDetail; activeMinutes = nil
    }
    init(_ record: DefensePracticeRecord) {
        key = .init(ownerKey: record.ownerKey, id: record.id)
        kind = "defensePractice"
        compatible = record.version == DefensePracticeRecord.payloadVersion
        hasAnswers = !record.attempts.isEmpty
        startedAt = record.startedAt; title = record.displayName
        detail = record.historyDetail; activeMinutes = nil
    }
    init(_ record: SpatialQuizRecord) {
        key = .init(ownerKey: record.ownerKey, id: record.id)
        kind = record.mode.kind; compatible = record.isCurrentCompatible
        hasAnswers = !record.firstAnswers.isEmpty
        startedAt = record.startedAt; title = record.displayName
        detail = record.historyDetail; activeMinutes = Int(record.activeSeconds / 60)
    }
}
