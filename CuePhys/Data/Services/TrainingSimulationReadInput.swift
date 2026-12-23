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
    var facts: TrainingSimulationFacts? = nil
    var scoredCount: Int? = nil
}

extension TrainingSimulationReadInput {
    init(_ record: AccuracyPracticeRecord) {
        key = .init(ownerKey: record.ownerKey, id: record.id)
        kind = "simulatedAccuracy"
        compatible = record.version == AccuracyPracticeRecord.payloadVersion
        hasAnswers = !record.attempts.isEmpty
        startedAt = record.startedAt; title = record.displayName
        detail = "\(record.validAttempts.count)题 · 进球 \(record.successCount)"; activeMinutes = nil
        facts = TrainingSimulationFacts(record)
    }
    init(_ record: SeparationPracticeRecord) {
        key = .init(ownerKey: record.ownerKey, id: record.id)
        kind = "separationPractice"
        compatible = record.version == SeparationPracticeRecord.payloadVersion
        hasAnswers = !record.attempts.isEmpty
        startedAt = record.startedAt; title = record.displayName
        detail = record.historyDetail; activeMinutes = nil
        facts = TrainingSimulationFacts(record)
    }
    init(_ record: TwoBallPracticeRecord) {
        key = .init(ownerKey: record.ownerKey, id: record.id)
        kind = "twoBallPractice"
        compatible = record.version == TwoBallPracticeRecord.payloadVersion
        hasAnswers = !record.attempts.isEmpty
        startedAt = record.startedAt; title = record.displayName
        detail = record.historyDetail; activeMinutes = nil
        facts = TrainingSimulationFacts(record)
        scoredCount = record.mode == .trajectory ? record.scoredQuestionValues.count : nil
    }
    init(_ record: ThreeBallPracticeRecord) {
        key = .init(ownerKey: record.ownerKey, id: record.id)
        kind = "threeBallPractice"
        compatible = record.isCompatible
        hasAnswers = !record.attempts.isEmpty
        startedAt = record.startedAt; title = record.displayName
        detail = record.historyDetail; activeMinutes = nil
        facts = TrainingSimulationFacts(record)
        scoredCount = record.previousScoreCount + record.firstAnswerScores.count
    }
    init(_ record: KBallPracticeRecord) {
        key = .init(ownerKey: record.ownerKey, id: record.id)
        kind = "kBallPractice"
        compatible = record.version == KBallPracticeRecord.payloadVersion
        hasAnswers = !record.attempts.isEmpty
        startedAt = record.startedAt; title = record.displayName
        detail = record.historyDetail; activeMinutes = nil
        facts = TrainingSimulationFacts(record)
    }
    init(_ record: KickPracticeRecord) {
        key = .init(ownerKey: record.ownerKey, id: record.id)
        kind = "kickPractice"
        compatible = record.version == KickPracticeRecord.payloadVersion
        hasAnswers = !record.attempts.isEmpty
        startedAt = record.startedAt; title = record.displayName
        detail = record.historyDetail; activeMinutes = nil
        facts = TrainingSimulationFacts(record)
    }
    init(_ record: BankPracticeRecord) {
        key = .init(ownerKey: record.ownerKey, id: record.id)
        kind = "bankPractice"
        compatible = record.version == BankPracticeRecord.payloadVersion
        hasAnswers = !record.attempts.isEmpty
        startedAt = record.startedAt; title = record.displayName
        detail = record.historyDetail; activeMinutes = nil
        facts = TrainingSimulationFacts(record)
    }
    init(_ record: DefensePracticeRecord) {
        key = .init(ownerKey: record.ownerKey, id: record.id)
        kind = "defensePractice"
        compatible = record.version == DefensePracticeRecord.payloadVersion
        hasAnswers = !record.attempts.isEmpty
        startedAt = record.startedAt; title = record.displayName
        detail = record.historyDetail; activeMinutes = nil
        facts = TrainingSimulationFacts(record)
        scoredCount = record.scoredCount
    }
    init(_ record: SpatialQuizRecord) {
        key = .init(ownerKey: record.ownerKey, id: record.id)
        kind = record.mode.kind; compatible = record.isCurrentCompatible
        hasAnswers = !record.firstAnswers.isEmpty
        startedAt = record.startedAt; title = record.displayName
        detail = record.historyDetail; activeMinutes = Int(record.activeSeconds / 60)
        facts = TrainingSimulationFacts(record)
    }
}

/// Numeric inputs from the same validated attempt as the compact history row.
/// No trajectory, user text, localization, or reference to the current drill catalog.
enum TrainingSimulationFacts: Codable, Equatable, Sendable {
    case accuracy(Int, made: Int)
    case separation(Int, scored: Int, mean: Double?)
    case trajectory(Int, skipped: Int, mean: Double?)
    case comfort(Int, mean: Double)
    case difficulty(Int, valid: Int, mean: Double?)
    case threeBall(Int, mean: Double?)
    case rate(Int, successful: Int)
    case defense(Int, mean: Double?)
    case spatial(Int, successful: Int)

    init(_ r: AccuracyPracticeRecord) {
        self = .accuracy(r.validAttempts.count, made: r.successCount)
    }

    init(_ r: SeparationPracticeRecord) {
        self = .separation(r.attempts.count, scored: r.scoredAttempts.count, mean: r.segmentAverageScore)
    }

    init(_ r: TwoBallPracticeRecord) {
        func mean(_ numbers: [Double]) -> Double? {
            numbers.isEmpty ? nil : numbers.reduce(0, +) / Double(numbers.count)
        }
        if r.mode == .trajectory {
            let played = Set(r.attempts.filter { !$0.skipped }.map(\.questionID)).count
            self = .trajectory(played, skipped: r.attempts.filter(\.skipped).count, mean: mean(r.scoredQuestionValues))
        } else if let score = mean(r.comfortValues) {
            self = .comfort(r.comfortValues.count, mean: score)
        } else {
            let values = r.attempts.compactMap(\.difficulty)
            self = .difficulty(r.attempts.count, valid: values.count, mean: mean(values))
        }
    }

    init(_ r: ThreeBallPracticeRecord) {
        self = .threeBall(r.consumed.count, mean: r.averageScore)
    }

    init(_ r: KBallPracticeRecord) {
        self = .rate(r.attempts.count, successful: r.attempts.filter { $0.failure == nil }.count)
    }

    init(_ r: KickPracticeRecord) {
        self = .rate(r.attempts.count, successful: r.attempts.filter { $0.failure == nil }.count)
    }

    init(_ r: BankPracticeRecord) {
        self = .rate(r.attempts.count, successful: r.attempts.filter { $0.failure == nil }.count)
    }

    init(_ r: DefensePracticeRecord) {
        self = .defense(r.totalProcessed, mean: r.scoredCount == 0 ? nil : r.scoreSum / Double(r.scoredCount))
    }

    init(_ r: SpatialQuizRecord) {
        self = .spatial(r.firstAnswers.count, successful: r.firstAnswers.filter { $0.outcome.succeeded }.count)
    }
}

extension TrainingSimulationFacts {
    /// Prove that the optional display inputs describe this exact frozen detail.
    /// Never parse historical prose, infer a missing score, or load a replay in a list.
    func validated(against detail: String, kind: String) -> Self? {
        let expected: String
        func score(_ value: Double?) -> String {
            value.map { String(format: "%.1f", $0) } ?? "—"
        }
        switch (TrainingReadKind(rawValue: kind), self) {
        case (.simulatedAccuracy, .accuracy(let count, let made)):
            guard count >= 0, made >= 0, made <= count else { return nil }
            expected = "\(count)题 · 进球 \(made)"
        case (.separationPractice, .separation(let count, let scored, let mean)):
            guard count >= 0, scored >= 0, scored <= count, (scored > 0) == (mean != nil), mean?.isFinite != false else { return nil }
            let value = mean == nil ? "未评分" : "首杆均分 " + score(mean)
            let coverage = count == scored ? "" : " · 已评分 \(scored)题"
            expected = "已练 \(count) 题 · " + value + coverage
        case (.twoBallPractice, .trajectory(let count, let skipped, let mean)):
            guard count >= 0, skipped >= 0, mean?.isFinite != false else { return nil }
            expected = "轨迹走位 · 已练\(count)题 · 首答均分 " + score(mean) + " · 跳过\(skipped)条"
        case (.twoBallPractice, .comfort(let scored, let mean)):
            guard scored > 0, mean.isFinite else { return nil }
            expected = "自由走位 · 已评分\(scored)题 · 首答均分 " + score(mean)
        case (.twoBallPractice, .difficulty(let count, let valid, let mean)):
            guard count >= 0, valid >= 0, valid <= count, (valid > 0) == (mean != nil), mean?.isFinite != false else { return nil }
            let value = mean.map { String(format: "%.3f", $0) } ?? "—"
            expected = "自由走位 · 有效\(valid)/\(count)题 · 旧版难度 " + value + "（越低越好）"
        case (.threeBallPractice, .threeBall(let count, let mean)):
            guard count >= 0, mean?.isFinite != false else { return nil }
            expected = "已练\(count)题 · 首答均分 " + score(mean)
        case (.defensePractice, .defense(let count, let mean)):
            guard count >= 0, mean?.isFinite != false else { return nil }
            expected = "已练\(count)题 · 防守均分 " + score(mean)
        case (.bankPractice, .rate(let count, let wins)), (.kickPractice, .rate(let count, let wins)),
             (.kBallPractice, .rate(let count, let wins)):
            guard count >= 0, wins >= 0, wins <= count else { return nil }
            expected = "已练\(count)题 · 成功率 " + SceneTrainingMetrics.percentage(wins, of: count)
        case (.jumpPractice, .spatial(let count, let wins)), (.massePractice, .spatial(let count, let wins)):
            guard count >= 0, wins >= 0, wins <= count else { return nil }
            expected = "已练\(count)题 · 成功\(wins)题 · 成功率 " + SceneTrainingMetrics.percentage(wins, of: count)
        default: return nil
        }
        guard expected == detail else { return nil }
        // Store only the precision the immutable summary actually displays. The order
        // of dictionary groups must not affect replay maintenance equality.
        func rounded(_ value: Double?) -> Double? { value.flatMap { Double(score($0)) } }
        switch self {
        case .separation(let count, let scored, let mean):
            return .separation(count, scored: scored, mean: rounded(mean))
        case .trajectory(let count, let skipped, let mean):
            return .trajectory(count, skipped: skipped, mean: rounded(mean))
        case .comfort(let count, let mean):
            guard let value = rounded(mean) else { return nil }
            return .comfort(count, mean: value)
        case .difficulty(let count, let valid, let mean):
            return .difficulty(count, valid: valid, mean: mean.flatMap { Double(String(format: "%.3f", $0)) })
        case .threeBall(let count, let mean): return .threeBall(count, mean: rounded(mean))
        case .defense(let count, let mean): return .defense(count, mean: rounded(mean))
        default: return self
        }
    }
}
