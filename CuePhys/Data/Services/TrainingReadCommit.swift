import Foundation
import SwiftData

/// Serializes the final revision check and save. Models never cross executors;
/// callers hold the lock only while using their own context synchronously.
enum TrainingReadCommit {
    static let didCommit = Notification.Name("TrainingReadCommit.didCommit")
    private static let lock = NSRecursiveLock()
    // Revision reads must not wait behind a background SQLite transaction.
    private static let revisionLock = NSLock()
    private static var contexts: [ObjectIdentifier: ContextState] = [:]
    private static var containers: [ObjectIdentifier: ContainerState] = [:]

    private final class ContextState {
        weak var context: ModelContext?
        var touched: Set<SourceKey> = []
        init(_ context: ModelContext) { self.context = context }
    }
    private final class ContainerState {
        weak var container: ModelContainer?
        var generation: UInt64 = 0
        var sourceGeneration: UInt64 = 0
        var localSourceGeneration: UInt64 = 0
        var transactionEpoch: UInt64 = 0
        var transactionDepth = 0
        init(_ container: ModelContainer) { self.container = container }
    }
    struct SourceKey: Hashable, Sendable {
        let entity: String
        let owner: String
        let id: UUID
    }

    static func synchronized<T>(_ body: () throws -> T) rethrows -> T {
        lock.lock(); defer { lock.unlock() }
        return try body()
    }

    struct ReadStamp: Equatable, Sendable {
        let generation: UInt64
        let epoch: UInt64
        let writing: Bool
    }
    static func readStamp(in container: ModelContainer) -> ReadStamp {
        revisionLock.lock(); defer { revisionLock.unlock() }
        let state = containerState(container)
        return .init(generation: state.generation, epoch: state.transactionEpoch,
                     writing: state.transactionDepth != 0)
    }

    /// Readers detect even a transaction that starts and ends between their two
    /// checks, including the gap between SQLite save and revision publication.
    static func transaction<T>(in container: ModelContainer, _ body: () throws -> T) rethrows -> T {
        try synchronized {
            revisionLock.lock()
            let state = containerState(container)
            state.transactionEpoch &+= 1; state.transactionDepth += 1
            revisionLock.unlock()
            defer {
                revisionLock.lock()
                state.transactionDepth -= 1; state.transactionEpoch &+= 1
                revisionLock.unlock()
            }
            return try body()
        }
    }

    static func generation(in container: ModelContainer) -> UInt64 {
        revisionLock.lock(); defer { revisionLock.unlock() }
        return containerState(container).generation
    }

    static func sourceGeneration(in container: ModelContainer) -> UInt64 {
        revisionLock.lock(); defer { revisionLock.unlock() }
        return containerState(container).sourceGeneration
    }

    enum Origin { case local, remoteRestore, maintenance }
    enum Failure: Error { case maintenanceChangedSummary }
    static func localSourceGeneration(in container: ModelContainer) -> UInt64 {
        revisionLock.lock(); defer { revisionLock.unlock() }
        return containerState(container).localSourceGeneration
    }

    /// Called within the same serialized boundary, after a derived-only save.
    static func publishDerived(in container: ModelContainer) {
        synchronized {
            publish(in: container, sourceChanged: false)
        }
    }

    private static func publish(in container: ModelContainer, sourceChanged: Bool, origin: Origin = .local) {
        revisionLock.lock()
        let revision = containerState(container)
        if origin == .maintenance {
            // The save path proved every retained summary exactly equal. Keep
            // conflict fencing for source writers, without invalidating business
            // caches or repeatedly repainting visible statistics during cleanup.
            if sourceChanged { revision.sourceGeneration += 1 }
            revisionLock.unlock()
            return
        }
        revision.generation += 1
        if sourceChanged {
            revision.sourceGeneration += 1
            if origin == .local { revision.localSourceGeneration += 1 }
        }
        let generation = revision.generation
        revisionLock.unlock()
        NotificationCenter.default.post(name: didCommit, object: container,
            userInfo: ["generation": generation, "localSourceChanged": sourceChanged && origin == .local])
    }

    static func saveAsync(_ context: ModelContext,
                          simulations: [TrainingRecordKey: TrainingSimulationReadInput] = [:],
                          priority: TrainingWriteAdmission.Priority = .foreground,
                          isolation: isolated (any Actor)? = #isolation,
                          persist: (ModelContext) throws -> Void = { try $0.save() }) async throws {
        try await TrainingWriteAdmission.perform(in: context.container, priority: priority) {
            try save(context, simulations: simulations, persist: persist)
        }
    }

    /// Preserve the previous owner/parent identity before an in-place reassignment.
    static func willChangeIdentity(_ model: any PersistentModel, in context: ModelContext) {
        synchronized {
            if supports(context) { contextState(context).touched.formUnion(keys(for: model)) }
        }
    }

    private static func containerState(_ container: ModelContainer) -> ContainerState {
        containers = containers.filter { $0.value.container != nil }
        let id = ObjectIdentifier(container)
        if let state = containers[id] { return state }
        let state = ContainerState(container); containers[id] = state
        return state
    }

    private static func contextState(_ context: ModelContext) -> ContextState {
        contexts = contexts.filter { $0.value.context != nil }
        let id = ObjectIdentifier(context)
        if let state = contexts[id] { return state }
        let state = ContextState(context); contexts[id] = state
        return state
    }

    /// Legacy migration and explicitly reduced test schemas do not have projections.
    /// The production factory separately requires this entity in its current schema.
    static func supports(_ context: ModelContext) -> Bool {
        context.container.schema.entities.contains { $0.name == "TrainingReadRecord" }
    }

    private static func keys(for model: any PersistentModel) -> Set<SourceKey> {
        if let session = model as? TrainingSession {
            return [.init(entity: "TrainingSession", owner: session.ownerKey, id: session.id)]
        }
        if let answer = model as? AngleTestResult {
            var values: Set<SourceKey> = [.init(entity: "AngleTestResult", owner: answer.ownerKey, id: answer.id)]
            if let id = answer.sessionId { values.insert(.init(entity: "TrainingSession", owner: answer.ownerKey, id: id)) }
            return values
        }
        if let entry = model as? DrillEntry, let parent = entry.session { return keys(for: parent) }
        if let set = model as? DrillSet, let parent = set.entry { return keys(for: parent) }
        return []
    }

    /// Capture logical IDs before SwiftData invalidates deleted model properties.
    static func delete<T: PersistentModel>(_ model: T, in context: ModelContext) {
        synchronized {
            if supports(context) { contextState(context).touched.formUnion(keys(for: model)) }
            context.delete(model)
        }
    }

    static func save(_ context: ModelContext,
                     origin: Origin = .local,
                     simulations: [TrainingRecordKey: TrainingSimulationReadInput] = [:],
                     persist: (ModelContext) throws -> Void = { try $0.save() }) throws {
        try transaction(in: context.container) {
            guard supports(context) else { try persist(context); return }
            context.processPendingChanges()
            let state = contextState(context)
            let deleted = Set(context.deletedModelsArray.map(\.persistentModelID))
            var affected = state.touched
            for model in context.insertedModelsArray + context.changedModelsArray
                where !deleted.contains(model.persistentModelID) {
                affected.formUnion(keys(for: model))
            }
            var undo: [() -> Void] = []
            do {
                // Resolve pending models once. SwiftData's default fetch merges
                // every pending model for each predicate, which made bulk imports
                // spend seconds repeatedly scanning the same unsaved objects.
                let pending = context.insertedModelsArray + context.changedModelsArray
                // New practice runs and restored legacy payloads can introduce
                // superseded active snapshots after the initial maintenance pass.
                // Reset only existing derived cursors, in this same transaction.
                if origin != .maintenance {
                    let candidates = origin == .remoteRestore ? pending : context.insertedModelsArray
                    let owners = Set(candidates.compactMap { model -> String? in
                        guard !deleted.contains(model.persistentModelID), let row = model as? TrainingSession,
                              TrainingReadKind(rawValue: row.kind)?.requiresPayloadValidation == true,
                              row.kind != "simulatedAccuracy" else { return nil }
                        // Live repositories already compact ended rows and save
                        // old/new runs atomically. Starting ordinary practice must
                        // not rescan years of history. Imports/raw legacy inserts
                        // still invalidate the persisted maintenance cursor.
                        if origin == .local && PracticeReplayUse.isProtected(container: context.container,
                            owner: row.ownerKey, kind: row.kind) { return nil }
                        return row.ownerKey
                    })
                    for owner in owners {
                        let markerKey = TrainingReadRecord.key(entity: PracticeReplayMaintenance.entity,
                            owner: owner, id: PracticeReplayMaintenance.markerID)
                        let request = FetchDescriptor<TrainingReadRecord>(predicate: #Predicate { $0.key == markerKey })
                        for marker in try context.fetch(request) {
                            let previous = marker.summary
                            marker.summary = try JSONEncoder().encode(PracticeReplayMaintenance.Cursor())
                            undo.append { marker.summary = previous }
                        }
                    }
                }
                let overlay = PendingOverlay(models: pending, deleted: deleted)
                let keys = Array(affected)
                for offset in stride(from: 0, to: keys.count, by: 128) {
                    let batch = Array(keys[offset..<min(offset + 128, keys.count)])
                    let resolved = try resolve(batch, in: context, overlay: overlay, deleted: deleted,
                                               deferImportedCognitiveParents: origin == .remoteRestore)
                    for key in batch {
                        try refresh(key, in: context, resolved: resolved,
                                    simulations: simulations, preservingSummary: origin == .maintenance, undo: &undo)
                    }
                }
                try persist(context)
            } catch {
                // Do not roll back unrelated training drafts or the caller's fields.
                for restore in undo.reversed() { restore() }
                throw error
            }
            state.touched.removeAll()
            if !affected.isEmpty {
                publish(in: context.container, sourceChanged: true, origin: origin)
            }
        }
    }

    private struct PendingOverlay {
        var sessions: [SourceKey: TrainingSession] = [:]
        var answers: [SourceKey: AngleTestResult] = [:]
        var answersBySession: [SourceKey: [AngleTestResult]] = [:]
        var rows: [SourceKey: TrainingReadRecord] = [:]
        var changedIDs: Set<PersistentIdentifier> = []
        init(models: [any PersistentModel], deleted: Set<PersistentIdentifier>) {
            for model in models where !deleted.contains(model.persistentModelID) {
                changedIDs.insert(model.persistentModelID)
                if let row = model as? TrainingSession {
                    sessions[.init(entity: "TrainingSession", owner: row.ownerKey, id: row.id)] = row
                } else if let row = model as? AngleTestResult {
                    let key = SourceKey(entity: "AngleTestResult", owner: row.ownerKey, id: row.id)
                    answers[key] = row
                } else if let row = model as? TrainingReadRecord {
                    rows[.init(entity: row.sourceEntity, owner: row.ownerKey, id: row.sourceID)] = row
                } else if let entry = model as? DrillEntry, let parent = entry.session,
                          !deleted.contains(parent.persistentModelID) {
                    sessions[.init(entity: "TrainingSession", owner: parent.ownerKey, id: parent.id)] = parent
                } else if let set = model as? DrillSet, let parent = set.entry?.session,
                          !deleted.contains(parent.persistentModelID) {
                    sessions[.init(entity: "TrainingSession", owner: parent.ownerKey, id: parent.id)] = parent
                }
            }
            // insertedModelsArray and changedModelsArray may overlap.
            for row in answers.values {
                if let parent = row.sessionId {
                    answersBySession[.init(entity: "TrainingSession", owner: row.ownerKey, id: parent), default: []].append(row)
                }
            }
        }
    }

    private struct Resolved {
        var rows: [SourceKey: TrainingReadRecord] = [:]
        var sessions: [SourceKey: TrainingSession] = [:]
        var answers: [SourceKey: AngleTestResult] = [:]
        var cognitive: [SourceKey: [TrainingCognitiveAnswer]] = [:]
        var deferredCognitiveParents: Set<SourceKey> = []
    }

    /// Persisted queries are bounded to this batch; overlay the caller's inserts,
    /// edits (including identity changes), and deletes before constructing summaries.
    /// Models remain on the caller's executor and are released after each batch.
    private static func resolve(_ keys: [SourceKey], in context: ModelContext,
                                overlay: PendingOverlay, deleted: Set<PersistentIdentifier>,
                                deferImportedCognitiveParents: Bool) throws -> Resolved {
        var result = Resolved()
        let excluded = overlay.changedIDs.union(deleted)
        // Fetch only persistent identifiers. A projected model fetch can refresh
        // registered dirty fields (FL-298); creating a second private-queue context
        // inside this executor is also unsafe on iOS 17. Identifiers keep all
        // model access on the caller's context and never refresh excluded drafts.
        for (owner, ownerKeys) in Dictionary(grouping: keys, by: \.owner) {
            for (entity, entityKeys) in Dictionary(grouping: ownerKeys, by: \.entity) {
                // key already has a unique SQLite index on every supported OS.
                // owner/sourceID predicates alone scan the entire derived table.
                let readKeys = entityKeys.map { TrainingReadRecord.key(entity: entity, owner: owner, id: $0.id) }
                var read = FetchDescriptor<TrainingReadRecord>(predicate: #Predicate {
                    readKeys.contains($0.key) && $0.ownerKey == owner && $0.sourceEntity == entity
                })
                read.includePendingChanges = false
                for identifier in try context.fetchIdentifiers(read) where !excluded.contains(identifier) {
                    guard let row = context.model(for: identifier) as? TrainingReadRecord else { continue }
                    result.rows[.init(entity: row.sourceEntity, owner: row.ownerKey, id: row.sourceID)] = row
                }
                if entity == "TrainingSession" {
                    // Importing many answer pages must not aggregate the same
                    // existing parent after every tiny write batch. Persist a new
                    // pending revision atomically with the answers instead. The
                    // normal reader validates/rebuilds it before publishing. A
                    // parent edited in this transaction still uses its full draft.
                    if deferImportedCognitiveParents {
                        for key in entityKeys where overlay.sessions[key] == nil
                            && !(overlay.answersBySession[key] ?? []).isEmpty
                            && (overlay.rows[key] ?? result.rows[key])?.kind == "cognitive" {
                            result.deferredCognitiveParents.insert(key)
                        }
                    }
                    // Pending sources (including relationship-only parent edits)
                    // are already available on this executor. Fetch only missing
                    // identities; refetching known drafts adds work and risks
                    // refreshing unsaved values on older SwiftData runtimes.
                    let ids = entityKeys.filter {
                        overlay.sessions[$0] == nil && !result.deferredCognitiveParents.contains($0)
                    }.map(\.id)
                    if !ids.isEmpty {
                        var request = FetchDescriptor<TrainingSession>(predicate: #Predicate {
                            $0.ownerKey == owner && ids.contains($0.id)
                        })
                        request.includePendingChanges = false
                        // Payload faults only if the summary actually needs it (e.g.
                        // a manual date). Imported simulation payloads stay pending.
                        request.propertiesToFetch = [\.id, \.ownerKey, \.kind, \.date,
                            \.totalDurationMinutes, \.note, \.sourcePayloadVersion, \.planId,
                            \.scheduleItemId, \.sourceKind, \.sourceId, \.sourceParentId,
                            \.sourceTitleSnapshot, \.sourceSubtitleSnapshot, \.progressRole, \.lessonId]
                        for identifier in try context.fetchIdentifiers(request) where !excluded.contains(identifier) {
                            guard let row = context.model(for: identifier) as? TrainingSession else { continue }
                            result.sessions[.init(entity: entity, owner: row.ownerKey, id: row.id)] = row
                        }
                    }
                } else {
                    let ids = entityKeys.filter { overlay.answers[$0] == nil }.map(\.id)
                    if !ids.isEmpty {
                        var request = FetchDescriptor<AngleTestResult>(predicate: #Predicate {
                            $0.ownerKey == owner && ids.contains($0.id)
                        })
                        request.includePendingChanges = false
                        for identifier in try context.fetchIdentifiers(request) where !excluded.contains(identifier) {
                            guard let row = context.model(for: identifier) as? AngleTestResult else { continue }
                            result.answers[.init(entity: entity, owner: row.ownerKey, id: row.id)] = row
                        }
                    }
                }
                for key in entityKeys {
                    if let row = overlay.rows[key] { result.rows[key] = row }
                    if let row = overlay.sessions[key] { result.sessions[key] = row }
                    if let row = overlay.answers[key] { result.answers[key] = row }
                }
            }
            let cognitiveIDs = ownerKeys.filter { result.sessions[$0]?.kind == "cognitive" }.map(\.id)
            if !cognitiveIDs.isEmpty {
                var request = FetchDescriptor<AngleTestResult>(predicate: #Predicate {
                    $0.ownerKey == owner && $0.sessionId.flatMap { cognitiveIDs.contains($0) } == true
                })
                request.includePendingChanges = false
                for identifier in try context.fetchIdentifiers(request) where !excluded.contains(identifier) {
                    guard let answer = context.model(for: identifier) as? AngleTestResult else { continue }
                    if let parent = answer.sessionId {
                        result.cognitive[.init(entity: "TrainingSession", owner: owner, id: parent), default: []]
                            .append(.init(result: answer))
                    }
                }
                for id in cognitiveIDs {
                    let key = SourceKey(entity: "TrainingSession", owner: owner, id: id)
                    result.cognitive[key, default: []] += (overlay.answersBySession[key] ?? []).map(TrainingCognitiveAnswer.init)
                }
            }
        }
        return result
    }

    private static func refresh(_ key: SourceKey, in context: ModelContext,
                                resolved: Resolved,
                                simulations: [TrainingRecordKey: TrainingSimulationReadInput],
                                preservingSummary: Bool,
                                undo: inout [() -> Void]) throws {
        let entity = key.entity, id = key.id, owner = key.owner
        let stored = resolved.rows[key]
        let session = resolved.sessions[key]
        let answer = resolved.answers[key]
        if preservingSummary {
            guard let stored, let session, answer == nil,
                  stored.summaryVersion == TrainingRecordSummary.formatVersion,
                  let data = stored.summary,
                  var simulation = simulations[.init(ownerKey: owner, id: id)] else {
                throw Failure.maintenanceChangedSummary
            }
            let previous = try JSONDecoder().decode(TrainingRecordSummary.self, from: data)
            // Replay compaction may not backfill optional fields into an older summary.
            // A summary which already has measurements must still match them exactly.
            if previous.simulation?.facts == nil { simulation.facts = nil }
            if previous.simulation?.scoredCount == nil { simulation.scoredCount = nil }
            let candidate = TrainingSummaryBuilder.build(.init(session: session, revision: stored.sourceRevision), simulation: simulation)
            guard previous == candidate else { throw Failure.maintenanceChangedSummary }
            // Leave the durable summary, indices and their revision byte-for-byte
            // unchanged. Only the source payload, cursor and upload intent save.
            return
        }
        let deferred = resolved.deferredCognitiveParents.contains(key)
        guard session != nil || answer != nil || deferred else {
            if let stored {
                context.delete(stored)
                // Keep the pending deletion aligned with the pending source
                // deletion if save fails. A caller rollback restores both; a retry
                // persists both. Re-inserting a deleted model does not undo it.
            }
            return
        }
        let row = stored ?? TrainingReadRecord(sourceEntity: entity, sourceID: id, ownerKey: owner)
        if stored == nil {
            context.insert(row)
            undo.append { context.delete(row) }
        } else {
            let revision = row.sourceRevision, version = row.summaryVersion, state = row.state
            let kind = row.kind, date = row.sourceDate, day = row.historyDay, sort = row.historySort, data = row.summary
            undo.append {
                row.sourceRevision = revision; row.summaryVersion = version; row.state = state
                row.kind = kind; row.sourceDate = date; row.historyDay = day; row.historySort = sort; row.summary = data
            }
        }
        row.sourceRevision = UUID()
        row.summaryVersion = TrainingRecordSummary.formatVersion
        row.summary = nil
        row.state = TrainingSummaryState.pending.rawValue
        if deferred { return }
        if let session {
            row.kind = session.kind; row.sourceDate = session.date
            row.historyDay = session.date; row.historySort = session.date
            let simulation = simulations[.init(ownerKey: owner, id: id)]
            // Imported/legacy large payloads are marked pending and decoded by W4.
            if TrainingReadKind(rawValue: session.kind)?.requiresPayloadValidation == true && simulation == nil { return }
            let answers = resolved.cognitive[key] ?? []
            let summary = TrainingSummaryBuilder.build(.init(session: session, revision: row.sourceRevision, answers: answers),
                                                       simulation: simulation)
            row.summary = try JSONEncoder().encode(summary)
            row.state = summary.state.rawValue
            // Civil manual dates stay in the encoded summary. Range readers resolve
            // them in the request timezone instead of treating this index as exact.
            row.historyDay = summary.historyDayDate.resolved(timeZone: TimeZone(secondsFromGMT: 0)!)
            row.historySort = summary.historySortDate.resolved(timeZone: TimeZone(secondsFromGMT: 0)!)
        } else if let answer {
            let summary = TrainingCognitiveAnswer(result: answer)
            row.kind = "cognitive"; row.sourceDate = answer.date
            row.historyDay = answer.date; row.historySort = answer.date
            row.summary = try JSONEncoder().encode(summary)
            row.state = TrainingSummaryState.recorded.rawValue
        }
    }
}

extension ModelContext {
    func saveTrainingChanges(simulations: [TrainingRecordKey: TrainingSimulationReadInput] = [:]) throws {
        try TrainingReadCommit.save(self, simulations: simulations)
    }
    func deleteTrainingModel<T: PersistentModel>(_ model: T) {
        TrainingReadCommit.delete(model, in: self)
    }
}
