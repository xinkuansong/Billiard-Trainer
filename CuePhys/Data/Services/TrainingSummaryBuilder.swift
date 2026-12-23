import Foundation

/// One record's input, copied within the owning context. Readers bound the number
/// and total payload bytes of these inputs; they are never retained in page caches.
struct TrainingSummarySource: Sendable {
    let key: TrainingRecordKey
    let revision: UUID
    let kind: String
    let date: Date
    let durationMinutes: Int
    let note: String
    let payloadVersion: Int?
    let payload: Data?
    let cognitiveAnswers: [TrainingCognitiveAnswer]
    let origin: TrainingSessionOrigin
    let drills: [TrainingDrillReadSummary]
    var sourceKind: String? { origin.sourceKind }
}

struct TrainingCognitiveAnswer: Equatable, Codable, Sendable {
    let key: TrainingRecordKey
    let sessionID: UUID?
    let date: Date
    let quizType: String
    let firstAnswer: Bool
    let measurementError: Double?
    let measurementUnit: String
    let measurementThreshold: Double
    let cohort: String
    let pocketType: String
    let angle: Double
    let hasMetadata: Bool
    let projectTitle: String?
    let observedViews: Set<String>
}

enum TrainingSummaryBuilder {
    private enum Failure: Error { case invalid }
    private struct Simulation {
        let state: TrainingSummaryState
        let startedAt: Date
        let title: String
        let detail: String
        let activeMinutes: Int?
        let facts: TrainingSimulationFacts?
        let scoredCount: Int?
        init(hasAnswers: Bool, startedAt: Date, title: String, detail: String, activeMinutes: Int? = nil,
             facts: TrainingSimulationFacts?, scoredCount: Int? = nil) {
            state = hasAnswers ? .recorded : .draft
            self.startedAt = startedAt
            self.title = title
            self.detail = detail
            self.activeMinutes = activeMinutes
            self.facts = facts
            self.scoredCount = scoredCount
        }
    }

    static func build(_ source: TrainingSummarySource, simulation prepared: TrainingSimulationReadInput? = nil) -> TrainingRecordSummary {
        let reporting = reportingDate(source)
        var state = TrainingSummaryState.recorded
        var historyDay = reporting
        var historySort = reporting
        var title = source.note
        var usesToolTitleFallback: Bool?
        var measurement: TrainingMeasurementSummary?
        var simulation: TrainingSimulationSummary?
        switch TrainingReadKind(rawValue: source.kind) {
        case .cognitive:
            let answers = source.cognitiveAnswers.filter {
                $0.key.ownerKey == source.key.ownerKey && $0.sessionID == source.key.id
            }.sorted { $0.date < $1.date }
            let first = answers.filter(\.firstAnswer)
            let measured = first.compactMap(\.measurementError)
            measurement = .init(firstAnswerCount: first.count, measuredAnswerCount: measured.count,
                accurateAnswerCount: first.filter { ($0.measurementError ?? .infinity) <= $0.measurementThreshold }.count,
                errorSum: measured.reduce(0, +), bestError: measured.min(),
                unit: first.first?.measurementUnit ?? "°", quizType: answers.first?.quizType ?? "")
            historyDay = .instant(source.date)
            historySort = .instant(answers.last?.date ?? source.date)
            if title.isEmpty { title = AngleQuizType(rawValue: answers.first?.quizType ?? "").displayNameZh }
            if let project = answers.first?.projectTitle {
                let views = Set(answers.flatMap(\.observedViews))
                let label = views.count > 1 ? "2D+3D" : (views.first ?? "")
                title = project + (label.isEmpty ? "" : " · " + label)
            }
        case .tool:
            historyDay = .instant(source.date)
            historySort = historyDay
            if source.note.isEmpty {
                title = "工具使用"
                usesToolTitleFallback = true
            }
        case .drill, .none: break
        default:
            do {
                let value: Simulation
                if let prepared {
                    try check(source, id: prepared.key.id, owner: prepared.key.ownerKey,
                              compatible: prepared.compatible && prepared.kind == source.kind)
                    value = .init(hasAnswers: prepared.hasAnswers, startedAt: prepared.startedAt,
                                  title: prepared.title, detail: prepared.detail, activeMinutes: prepared.activeMinutes,
                                  facts: prepared.facts, scoredCount: prepared.scoredCount)
                } else { value = try decodeSimulation(source) }
                state = value.state
                historyDay = .instant(value.startedAt)
                historySort = historyDay
                title = value.title
                simulation = .init(detail: value.detail, activeMinutes: value.activeMinutes,
                                   facts: value.facts?.validated(against: value.detail, kind: source.kind), scoredCount: value.scoredCount)
            } catch { state = .unreadable }
        }
        return .init(key: source.key, sourceRevision: source.revision, kind: source.kind,
            state: state, sourceDate: source.date, reportingDate: reporting,
            historyDayDate: historyDay, historySortDate: historySort,
            durationMinutes: source.durationMinutes, title: title,
            measurement: measurement, simulation: simulation, origin: source.origin, drills: source.drills,
            usesToolTitleFallback: usesToolTitleFallback)
    }

    private static func reportingDate(_ source: TrainingSummarySource) -> TrainingReportingDate {
        guard source.sourceKind == "manualTraining", source.payloadVersion == 1,
              let data = source.payload,
              let value = try? JSONDecoder().decode(ManualTrainingSource.self, from: data) else {
            return .instant(source.date)
        }
        return .manual(year: value.year, month: value.month, day: value.day, fallback: source.date)
    }

    private static func check(_ source: TrainingSummarySource, id: UUID, owner: String,
                              compatible: Bool) throws {
        guard id == source.key.id, owner == source.key.ownerKey, compatible else { throw Failure.invalid }
    }

    /// Exactly the existing history read rules; deliberately does not substitute
    /// stricter current write validation for a codec's legacy-read contract.
    private static func decodeSimulation(_ source: TrainingSummarySource) throws -> Simulation {
        guard let data = source.payload else { throw Failure.invalid }
        switch TrainingReadKind(rawValue: source.kind) {
        case .simulatedAccuracy:
            let r = try JSONDecoder().decode(AccuracyPracticeRecord.self, from: data)
            try check(source, id: r.id, owner: r.ownerKey, compatible: r.version == AccuracyPracticeRecord.payloadVersion)
            return .init(hasAnswers: !r.attempts.isEmpty, startedAt: r.startedAt, title: r.displayName,
                         detail: "\(r.validAttempts.count)题 · 进球 \(r.successCount)", facts: TrainingSimulationFacts(r))
        case .separationPractice:
            let r = try SeparationPracticeRecord.decodePayload(data)
            try check(source, id: r.id, owner: r.ownerKey, compatible: r.version == SeparationPracticeRecord.payloadVersion)
            return .init(hasAnswers: !r.attempts.isEmpty, startedAt: r.startedAt, title: r.displayName, detail: r.historyDetail,
                         facts: TrainingSimulationFacts(r))
        case .twoBallPractice:
            let r = try TwoBallPracticeRecord.decodePayload(data)
            try check(source, id: r.id, owner: r.ownerKey, compatible: r.version == TwoBallPracticeRecord.payloadVersion)
            return .init(hasAnswers: !r.attempts.isEmpty, startedAt: r.startedAt, title: r.displayName, detail: r.historyDetail,
                         facts: TrainingSimulationFacts(r), scoredCount: r.mode == .trajectory ? r.scoredQuestionValues.count : nil)
        case .threeBallPractice:
            let r = try ThreeBallPracticeRecord.decodePayload(data)
            try check(source, id: r.id, owner: r.ownerKey, compatible: r.isCompatible)
            return .init(hasAnswers: !r.attempts.isEmpty, startedAt: r.startedAt, title: r.displayName, detail: r.historyDetail,
                         facts: TrainingSimulationFacts(r), scoredCount: r.previousScoreCount + r.firstAnswerScores.count)
        case .kBallPractice:
            let r = try KBallPracticeRecord.decodePayload(data)
            try check(source, id: r.id, owner: r.ownerKey, compatible: r.version == KBallPracticeRecord.payloadVersion)
            return .init(hasAnswers: !r.attempts.isEmpty, startedAt: r.startedAt, title: r.displayName, detail: r.historyDetail,
                         facts: TrainingSimulationFacts(r))
        case .kickPractice:
            let r = try KickPracticeRecord.decodePayload(data)
            try check(source, id: r.id, owner: r.ownerKey, compatible: r.version == KickPracticeRecord.payloadVersion)
            return .init(hasAnswers: !r.attempts.isEmpty, startedAt: r.startedAt, title: r.displayName, detail: r.historyDetail,
                         facts: TrainingSimulationFacts(r))
        case .bankPractice:
            let r = try BankPracticeRecord.decodePayload(data)
            try check(source, id: r.id, owner: r.ownerKey, compatible: r.version == BankPracticeRecord.payloadVersion)
            return .init(hasAnswers: !r.attempts.isEmpty, startedAt: r.startedAt, title: r.displayName, detail: r.historyDetail,
                         facts: TrainingSimulationFacts(r))
        case .defensePractice:
            let r = try DefensePracticeRecord.decodePayload(data)
            try check(source, id: r.id, owner: r.ownerKey, compatible: r.version == DefensePracticeRecord.payloadVersion)
            return .init(hasAnswers: !r.attempts.isEmpty, startedAt: r.startedAt, title: r.displayName, detail: r.historyDetail,
                         facts: TrainingSimulationFacts(r), scoredCount: r.scoredCount)
        case .massePractice, .jumpPractice:
            let r = try SpatialQuizRecord.decodePayload(data)
            try check(source, id: r.id, owner: r.ownerKey, compatible: r.mode.kind == source.kind)
            return .init(hasAnswers: !r.firstAnswers.isEmpty, startedAt: r.startedAt, title: r.displayName,
                         detail: r.historyDetail, activeMinutes: Int(r.activeSeconds / 60),
                         facts: TrainingSimulationFacts(r))
        default: throw Failure.invalid
        }
    }
}
