import Foundation
import SwiftData

/// One bounded transaction per fresh actor/context. Only DTOs and scalar metrics
/// cross the executor. Construction and SQLite work are both asserted off-main.
actor SyncRestoreWorker: ModelActor {
    nonisolated let modelContainer: ModelContainer
    nonisolated let modelExecutor: any ModelExecutor
    enum Failure: Error { case stalePreparation }
    struct Limits: Sendable {
        var records = 32
        var bytes = 2 * 1_024 * 1_024
        var seconds: TimeInterval = 0.008
    }
    struct Result: Sendable {
        var processed = 0, inserted = 0, skipped = 0, bytes = 0
        var preparationSeconds: TimeInterval = 0
        var seconds: TimeInterval = 0
        var queries = 0
    }
    private init(container: ModelContainer) {
        precondition(!Thread.isMainThread)
        modelContainer = container
        let context = ModelContext(container); context.autosaveEnabled = false
        modelExecutor = DefaultSerialModelExecutor(modelContext: context)
    }
    static func make(container: ModelContainer) async -> SyncRestoreWorker {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(returning: SyncRestoreWorker(container: container))
            }
        }
    }

    func sessions(_ records: ArraySlice<SyncedRecord<TrainingSessionDTO>>, limits: Limits,
                  lease: TrainingReadLease, authorize: @escaping @MainActor @Sendable () throws -> Void,
                  persist: @escaping @Sendable (ModelContext) throws -> Void) async throws -> Result {
        let preparationStarted = Date()
        try await authorize()
        let preparedBatch = bounded(records, limits: limits, bytes: { $0.payload.estimatedRestoreBytes })
        let prepared = try await offMain { worker in
            try await worker.prepareSessions(preparedBatch, lease: lease)
        }
        let preparedGeneration = prepared.generation, known = prepared.known, replacements = prepared.compacted
        try await authorize() // Recheck before joining the write queue after preparation.
        let preparationSeconds = Date().timeIntervalSince(preparationStarted)
        return try await TrainingWriteAdmission.performOnActor(in: modelContainer, actor: self, priority: .background, validate: {
            try await authorize()
        }) { worker in
            precondition(!Thread.isMainThread)
            try lease.withActive { }
            guard preparedGeneration == TrainingReadCommit.sourceGeneration(in: worker.modelContainer) else {
                throw Failure.stalePreparation
            }
            let started = Date(), owner = lease.ownerKey
            let batch = preparedBatch
            let ids = batch.compactMap { UUID(uuidString: $0.payload.clientId) }
            var result = Result()
            result.queries = 1; result.preparationSeconds = preparationSeconds
            do {
                // This ID snapshot was read off the write gate. The source
                // generation check above proves it still describes this store.
                var seen = known
                let entity = SyncEntityType.trainingSession, operation = SyncOperation.delete
                var deletions = FetchDescriptor<SyncPendingItem>(predicate: #Predicate {
                    $0.ownerKey == owner && $0.entityType == entity && $0.operation == operation && ids.contains($0.entityId)
                })
                deletions.propertiesToFetch = [\.entityId]; deletions.includePendingChanges = false
                let deleted = Set(try worker.modelContext.fetch(deletions).map(\.entityId)); result.queries += 1
                for record in batch {
                    try lease.withActive { }
                    let dto = record.payload
                    if let id = UUID(uuidString: dto.clientId), !deleted.contains(id), seen.insert(id).inserted {
                        worker.insertSession(from: dto, id: id, ownerKey: owner, context: worker.modelContext, compactReplay: replacements[id])
                        result.inserted += 1
                    } else { result.skipped += 1 }
                    result.processed += 1; result.bytes += dto.estimatedRestoreBytes
                    if Date().timeIntervalSince(started) >= limits.seconds { break }
                }
                try lease.withActive { }
                if result.inserted > 0 { try TrainingReadCommit.save(worker.modelContext, origin: .remoteRestore, persist: persist) }
                result.seconds = Date().timeIntervalSince(started)
                return result
            } catch { worker.modelContext.rollback(); throw error }
        }
    }

    func angles(_ records: ArraySlice<SyncedRecord<AngleTestDTO>>, limits: Limits,
                lease: TrainingReadLease, authorize: @escaping @MainActor @Sendable () throws -> Void,
                persist: @escaping @Sendable (ModelContext) throws -> Void) async throws -> Result {
        let preparationStarted = Date()
        try await authorize()
        let batch = bounded(records, limits: limits, bytes: { $0.payload.estimatedRestoreBytes })
        let prepared = try await offMain { worker in
            try await worker.prepareAngles(batch, lease: lease)
        }
        let preparedGeneration = prepared.generation, known = prepared.known
        try await authorize()
        let preparationSeconds = Date().timeIntervalSince(preparationStarted)
        return try await TrainingWriteAdmission.performOnActor(in: modelContainer, actor: self, priority: .background, validate: {
            try await authorize()
        }) { worker in
            precondition(!Thread.isMainThread)
            try lease.withActive { }
            guard preparedGeneration == TrainingReadCommit.sourceGeneration(in: worker.modelContainer) else {
                throw Failure.stalePreparation
            }
            let started = Date(), owner = lease.ownerKey
            var result = Result()
            result.queries = 1; result.preparationSeconds = preparationSeconds
            do {
                var seen = known
                for record in batch {
                    try lease.withActive { }
                    let dto = record.payload
                    if let id = UUID(uuidString: dto.clientId), seen.insert(id).inserted {
                        worker.modelContext.insert(worker.makeAngleTest(from: dto, id: id, ownerKey: owner))
                        result.inserted += 1
                    } else { result.skipped += 1 }
                    result.processed += 1; result.bytes += dto.estimatedRestoreBytes
                    if Date().timeIntervalSince(started) >= limits.seconds { break }
                }
                try lease.withActive { }
                if result.inserted > 0 { try TrainingReadCommit.save(worker.modelContext, origin: .remoteRestore, persist: persist) }
                result.seconds = Date().timeIntervalSince(started)
                return result
            } catch { worker.modelContext.rollback(); throw error }
        }
    }

    private struct Preparation: Sendable {
        let generation: UInt64
        let known: Set<UUID>
        var compacted: [UUID: Data] = [:]
    }

    // Core Data can execute a ModelActor continuation inline on the main caller
    // after authorization. Enter each synchronous preparation from an explicit
    // off-main task, then let its own actor access the context. Never send a model.
    private nonisolated func offMain<T: Sendable>(
        _ work: @escaping @Sendable (SyncRestoreWorker) async throws -> T
    ) async throws -> T {
        let task = Task.detached(priority: .utility) { try await work(self) }
        return try await withTaskCancellationHandler(operation: { try await task.value }, onCancel: { task.cancel() })
    }

    private func prepareSessions(_ preparedBatch: ArraySlice<SyncedRecord<TrainingSessionDTO>>,
                                 lease: TrainingReadLease) throws -> Preparation {
        precondition(!Thread.isMainThread)
        try lease.withActive { }
        let preparedGeneration = TrainingReadCommit.sourceGeneration(in: modelContainer)
        // Expensive legacy replay normalization runs before write admission.
        // Existing local IDs are not decoded again on a repeated restore.
        let preparedOwner = lease.ownerKey
        let preparedIDs = preparedBatch.compactMap { UUID(uuidString: $0.payload.clientId) }
        var knownQuery = FetchDescriptor<TrainingSession>(predicate: #Predicate {
            $0.ownerKey == preparedOwner && preparedIDs.contains($0.id)
        })
        knownQuery.propertiesToFetch = [\.id]; knownQuery.includePendingChanges = false
        let known = Set(try modelContext.fetch(knownQuery).map(\.id))
        var compacted: [UUID: Data] = [:]
        for record in preparedBatch {
            try lease.withActive { }
            let dto = record.payload
            guard let id = UUID(uuidString: dto.clientId), !known.contains(id) else { continue }
            let source = TrainingSummarySource(key: .init(ownerKey: preparedOwner, id: id), revision: UUID(),
                kind: dto.kind, date: dto.date, durationMinutes: dto.totalDurationMinutes, note: dto.note,
                payloadVersion: dto.sourcePayloadVersion, payload: dto.sourcePayloadSnapshot, cognitiveAnswers: [],
                origin: .init(sourceKind: dto.sourceKind), drills: [])
            do { compacted[id] = try PracticeReplayMigration.prepare(source)?.payload }
            catch PracticeReplayMigration.Failure.inconsistentSummary { throw PracticeReplayMigration.Failure.inconsistentSummary }
            catch { print("[ReplayRetention] Restored legacy payload unchanged: \(type(of: error))") }
        }
        try lease.withActive { }
        return .init(generation: preparedGeneration, known: known, compacted: compacted)
    }

    private func prepareAngles(_ batch: ArraySlice<SyncedRecord<AngleTestDTO>>,
                               lease: TrainingReadLease) throws -> Preparation {
        precondition(!Thread.isMainThread)
        try lease.withActive { }
        let preparedGeneration = TrainingReadCommit.sourceGeneration(in: modelContainer)
        let owner = lease.ownerKey, ids = batch.compactMap { UUID(uuidString: $0.payload.clientId) }
        var existing = FetchDescriptor<AngleTestResult>(predicate: #Predicate { $0.ownerKey == owner && ids.contains($0.id) })
        existing.propertiesToFetch = [\.id]; existing.includePendingChanges = false
        let known = Set(try modelContext.fetch(existing).map(\.id))
        try lease.withActive { }
        return .init(generation: preparedGeneration, known: known)
    }

    private func bounded<T>(_ records: ArraySlice<T>, limits: Limits, bytes: (T) -> Int) -> ArraySlice<T> {
        var end = records.startIndex, total = 0
        for record in records.prefix(max(1, limits.records)) {
            let size = bytes(record)
            if end > records.startIndex && size > max(1, limits.bytes) - total { break }
            total += size; end += 1
        }
        // A single large legal row runs alone; its payload is never truncated.
        return records[..<end]
    }
    /// DTO → 实体重建。9 个 v36 W1 新字段全部还原，`unitLabel` 尤其不能丢：
    /// 「局/次」被当「球」是语义错误（契约 §5.2）。
    /// `DrillEntry`/`DrillSet` 的本地 id 是新生成的——服务端子文档 `_id: false`，
    /// 本就没有可还原的 id，且它们只被父对象引用，不参与任何跨端标识。
    private func insertSession(
        from dto: TrainingSessionDTO,
        id: UUID,
        ownerKey: String,
        context: ModelContext,
        compactReplay: Data? = nil
    ) {
        let session = TrainingSession(ballType: dto.ballType, kind: dto.kind, ownerKey: ownerKey)
        session.id = id
        session.date = dto.date
        session.totalDurationMinutes = dto.totalDurationMinutes
        session.note = dto.note
        session.planId = dto.planId
        session.scheduleItemId = dto.scheduleItemId.flatMap(UUID.init(uuidString:))
        session.sourceKind = dto.sourceKind
        session.sourceId = dto.sourceId
        session.sourceParentId = dto.sourceParentId
        session.sourceTitleSnapshot = dto.sourceTitleSnapshot
        session.sourceSubtitleSnapshot = dto.sourceSubtitleSnapshot
        session.sourcePayloadVersion = dto.sourcePayloadVersion
        session.sourcePayloadSnapshot = compactReplay ?? dto.sourcePayloadSnapshot
        if dto.progressRole != nil || dto.progressEffect != nil {
            session.setProgress(
                role: dto.progressRole ?? TodayScheduleProgressRole.neutral,
                effect: dto.progressEffect
            )
        }
        session.lessonId = dto.lessonId
        // iOS 17 can trap while persisting a relationship tree assembled from
        // unmanaged @Model instances. Register every node first, then connect
        // the inverse relationships explicitly.
        context.insert(session)
        if compactReplay != nil {
            context.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession, entityId: id,
                operation: SyncOperation.update, ownerKey: ownerKey))
        }
        for entryDTO in dto.drillEntries {
            let entry = DrillEntry(
                drillId: entryDTO.drillId,
                drillNameZh: entryDTO.drillNameZh,
                orderIndex: entryDTO.orderIndex,
                note: entryDTO.note,
                criteriaText: entryDTO.criteriaText
            )
            context.insert(entry)
            entry.session = session
            for setDTO in entryDTO.sets {
                let drillSet = DrillSet(
                    setNumber: setDTO.setNumber,
                    targetBalls: setDTO.targetBalls,
                    madeBalls: setDTO.madeBalls,
                    formationToken: setDTO.formationToken,
                    formationName: setDTO.formationName,
                    unitLabel: setDTO.unitLabel,
                    passMade: setDTO.passMade,
                    passTotal: setDTO.passTotal,
                    durationSeconds: setDTO.durationSeconds
                )
                context.insert(drillSet)
                drillSet.entry = entry
            }
        }
    }

    private func makeAngleTest(from dto: AngleTestDTO, id: UUID,
                               ownerKey: String) -> AngleTestResult {
        let result = AngleTestResult(
            actualAngle: dto.actualAngle,
            userAngle: dto.userAngle,
            pocketType: dto.pocketType,
            quizType: dto.quizType,
            errorMM: dto.errorMM,
            sessionId: dto.sessionId.flatMap(UUID.init(uuidString:)),
            ownerKey: ownerKey
        )
        result.id = id
        result.date = dto.date
        result.trainingMetadataJSON = dto.trainingMetadataJSON
        return result
    }

}

private extension TrainingSessionDTO {
    var estimatedRestoreBytes: Int {
        let strings = [clientId, ballType, note, planId, scheduleItemId, sourceKind, sourceId,
                       sourceParentId, sourceTitleSnapshot, sourceSubtitleSnapshot, progressRole, progressEffect, lessonId, kind]
        let stringBytes = strings.reduce(0) { $0 + ($1?.utf8.count ?? 0) }
        let entryBytes = drillEntries.reduce(0) { total, entry in
            let setBytes = entry.sets.reduce(0) {
                $0 + 128 + ($1.formationToken?.utf8.count ?? 0) + ($1.formationName?.utf8.count ?? 0) + $1.unitLabel.utf8.count
            }
            return total + 192 + entry.drillId.utf8.count + entry.drillNameZh.utf8.count
                + entry.note.utf8.count + entry.criteriaText.utf8.count + setBytes
        }
        return 512 + (sourcePayloadSnapshot?.count ?? 0) + stringBytes + entryBytes
    }
}
private extension AngleTestDTO {
    var estimatedRestoreBytes: Int { 256 + clientId.utf8.count + (trainingMetadataJSON?.utf8.count ?? 0) }
}
