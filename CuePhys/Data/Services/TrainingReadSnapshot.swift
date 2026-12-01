import Foundation

// Call these only on the executor that owns the input model's ModelContext.
// After copying, only the returned values may cross the executor boundary.
extension TrainingSummarySource {
    init(session: TrainingSession, revision: UUID, answers: [TrainingCognitiveAnswer] = []) {
        key = .init(ownerKey: session.ownerKey, id: session.id)
        self.revision = revision
        kind = session.kind
        date = session.date
        durationMinutes = session.totalDurationMinutes
        note = session.note
        payloadVersion = session.sourcePayloadVersion
        payload = session.sourcePayloadSnapshot
        cognitiveAnswers = answers
        origin = .init(planID: session.planId, scheduleItemID: session.scheduleItemId,
            sourceKind: session.sourceKind, sourceID: session.sourceId,
            sourceParentID: session.sourceParentId, sourceTitle: session.sourceTitleSnapshot,
            sourceSubtitle: session.sourceSubtitleSnapshot, progressRole: session.progressRole, lessonID: session.lessonId)
        drills = session.drillEntries.map { entry in
            let sets = entry.sets
            let first = sets.first
            return .init(id: entry.id, drillID: entry.drillId, title: entry.drillNameZh, orderIndex: entry.orderIndex,
                sets: sets.count, made: sets.reduce(0) { $0 + $1.madeBalls },
                target: sets.reduce(0) { $0 + $1.targetBalls }, units: Set(sets.map(\.unitLabel)),
                hasPositiveTarget: sets.contains { $0.targetBalls > 0 },
                uniformTarget: first.flatMap { initial in
                    sets.allSatisfy { $0.targetBalls == initial.targetBalls } ? initial.targetBalls : nil
                }, firstUnit: first?.unitLabel)
        }
    }
}

extension TrainingCognitiveAnswer {
    init(result: AngleTestResult) {
        // Decode metadata once instead of once for each score/cohort accessor.
        let metadata = result.trainingMetadata
        let isMM = result.quizType.hasPrefix("aimPoint")
        key = .init(ownerKey: result.ownerKey, id: result.id)
        sessionID = result.sessionId
        date = result.date
        quizType = result.quizType
        firstAnswer = metadata?.firstAttempt ?? true
        if let metadata, metadata.unit == "mm" { measurementError = metadata.score?.millimetres.map(abs) }
        else { measurementError = isMM ? abs(result.errorMM) : abs(result.actualAngle - result.userAngle) }
        measurementUnit = isMM ? "mm" : "°"
        measurementThreshold = isMM ? 2 : 3
        let version = metadata?.scoringVersion ?? "legacy"
        let mode = metadata.map { $0.firstAttempt ? ($0.independent ? "独立" : "辅助") : "复练" } ?? "辅助状态未知"
        let source = metadata?.project?.title ?? result.quizType
        let view = metadata?.viewLabel.map { " · " + $0 } ?? ""
        cohort = source + view + " · " + version + " · " + mode
        pocketType = result.pocketType
        angle = metadata?.angle ?? result.actualAngle
        hasMetadata = metadata != nil
        projectTitle = metadata?.project?.title
        observedViews = Set((metadata?.observedViews ?? []).map(\.rawValue))
    }
}
