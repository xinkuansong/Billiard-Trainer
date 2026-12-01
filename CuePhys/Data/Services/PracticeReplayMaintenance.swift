import Foundation
import SwiftData

/// One reader and one fresh writer per bounded batch. A persisted cursor is
/// derived maintenance metadata, never a user history row or a sync DTO.
actor PracticeReplayMaintenance: ModelActor {
    nonisolated let modelContainer: ModelContainer
    nonisolated let modelExecutor: any ModelExecutor
    enum Failure: Error { case stale }
    struct Cursor: Codable, Sendable {
        var after = ""
        var complete = false
        var heads: [String: PracticeReplayMigration.RecoveryHead] = [:]
        var discovering = true
        var retryActive = false
    }
    struct Item: Sendable {
        let id: UUID
        let original: Data
        let change: PracticeReplayMigration.Change
        var successor: PracticeReplayMigration.RecoveryHead? = nil
        var successorPayload: Data? = nil
    }
    struct Batch: Sendable {
        let ownerKey: String
        let generation: UInt64
        let previous: Data?
        let cursor: Cursor
        let items: [Item]
        let scanned: Int
        let rejected: Int
    }
    struct Result: Sendable {
        let complete: Bool
        let scanned: Int
        let changed: Int
        let bytesRemoved: Int
        let rejected: Int
    }
    static let entity = "PracticeReplayRetentionV2"
    static let markerID = UUID(uuid: (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1))
    private init(container: ModelContainer) {
        precondition(!Thread.isMainThread)
        modelContainer = container
        let context = ModelContext(container); context.autosaveEnabled = false
        modelExecutor = DefaultSerialModelExecutor(modelContext: context)
    }
    static func make(container: ModelContainer) async -> PracticeReplayMaintenance {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(returning: PracticeReplayMaintenance(container: container))
            }
        }
    }
    static func step(container: ModelContainer, lease: TrainingReadLease,
                     persist: @escaping @Sendable (ModelContext) throws -> Void = { try $0.save() }) async throws -> Result {
        let reader = await make(container: container)
        let batch = try await reader.prepare(lease: lease)
        if batch.cursor.complete && batch.scanned == 0 && batch.previous != nil {
            // A completed pass has zero source reads, decodes, writes or notifications.
            if let previous = batch.previous, try JSONDecoder().decode(Cursor.self, from: previous).complete {
                return .init(complete: true, scanned: 0, changed: 0, bytesRemoved: 0, rejected: 0)
            }
        }
        let writer = await make(container: container)
        return try await writer.commit(batch, lease: lease, persist: persist)
    }
    private func marker(owner: String) throws -> TrainingReadRecord? {
        let key = TrainingReadRecord.key(entity: Self.entity, owner: owner, id: Self.markerID)
        var request = FetchDescriptor<TrainingReadRecord>(predicate: #Predicate { $0.key == key })
        request.fetchLimit = 1; request.includePendingChanges = false
        return try modelContext.fetch(request).first
    }
    func prepare(lease: TrainingReadLease) throws -> Batch {
        precondition(!Thread.isMainThread)
        return try lease.readWhileActive {
            let generation = TrainingReadCommit.sourceGeneration(in: modelContainer)
            let owner = lease.ownerKey, previous = try marker(owner: owner)?.summary
            var cursor = try previous.map { try JSONDecoder().decode(Cursor.self, from: $0) } ?? Cursor()
            if cursor.complete && cursor.retryActive && !PracticeReplayUse.isProtected(container: modelContainer, owner: owner) {
                cursor = Cursor()
            }
            if cursor.complete { return .init(ownerKey: owner, generation: generation, previous: previous, cursor: cursor, items: [], scanned: 0, rejected: 0) }
            let prefix = TrainingReadRecord.keyPrefix(entity: "TrainingSession", owner: owner), upper = prefix + "~"
            let after = cursor.after.isEmpty ? prefix : cursor.after
            var query = FetchDescriptor<TrainingReadRecord>(predicate: #Predicate {
                $0.key > after && $0.key < upper
            }, sortBy: [SortDescriptor(\.key, comparator: .lexical)])
            query.fetchLimit = 16; query.includePendingChanges = false
            query.propertiesToFetch = [\.key, \.sourceID]
            let candidates = try modelContext.fetch(query).map { ($0.key, $0.sourceID) }
            let ids = candidates.map(\.1)
            var sources = FetchDescriptor<TrainingSession>(predicate: #Predicate { $0.ownerKey == owner && ids.contains($0.id) })
            sources.includePendingChanges = false
            // Only scalar identities are projected here. Fault one payload at a
            // time below, then release the entire reader at the batch boundary.
            sources.propertiesToFetch = [\.id]
            var references: [UUID: PersistentIdentifier] = [:], ambiguous = Set<UUID>()
            for row in try modelContext.fetch(sources) {
                if references[row.id] != nil || ambiguous.contains(row.id) {
                    ambiguous.insert(row.id); references.removeValue(forKey: row.id)
                } else { references[row.id] = row.persistentModelID }
            }
            // Corrupt duplicate business IDs are retained, never arbitrarily picked.
            var items: [Item] = [], bytes = 0, scanned = 0, rejected = ambiguous.count
            let started = Date()
            for (key, id) in candidates {
                try lease.withActive { }
                if let identifier = references[id], let row = modelContext.model(for: identifier) as? TrainingSession,
                   TrainingReadKind(rawValue: row.kind)?.requiresPayloadValidation == true, row.kind != "simulatedAccuracy" {
                    let source = TrainingSummarySource(session: row, revision: UUID())
                    bytes += source.payload?.count ?? 0
                    do {
                        let head = Self.isRecoverySource(row) ? try PracticeReplayMigration.recoveryHead(source) : nil
                        if head == nil || !cursor.discovering,
                           let change = try PracticeReplayMigration.prepare(source), let original = source.payload {
                            items.append(.init(id: id, original: original, change: change))
                        }
                        if let head {
                            if PracticeReplayUse.isProtected(container: modelContainer, owner: owner, kind: row.kind) {
                                cursor.retryActive = true
                            } else if cursor.discovering {
                                if cursor.heads[head.group].map({ $0.updatedAt < head.updatedAt }) ?? true {
                                    cursor.heads[head.group] = head
                                }
                            } else if let successor = cursor.heads[head.group], successor.id != id,
                                      successor.updatedAt > head.updatedAt,
                                      let newer = try recoverySource(id: successor.id, owner: owner),
                                      try PracticeReplayMigration.recoveryHead(newer) == successor,
                                      let change = try PracticeReplayMigration.prepare(source, retiringSupersededActive: true),
                                      let original = source.payload {
                                items.removeAll { $0.id == id }
                                items.append(.init(id: id, original: original, change: change, successor: successor, successorPayload: newer.payload))
                            } // Equal timestamps are deliberately not guessed.
                        }
                    } catch PracticeReplayMigration.Failure.inconsistentSummary {
                        throw PracticeReplayMigration.Failure.inconsistentSummary
                    } catch {
                        rejected += 1
                        // Unknown/corrupt source remains byte-for-byte intact.
                        print("[ReplayRetention] Kept an unreadable legacy payload: \(type(of: error))")
                    }
                }
                scanned += 1; cursor.after = key
                if bytes >= 2 * 1_024 * 1_024 || Date().timeIntervalSince(started) >= 0.020 { break }
            }
            cursor.complete = candidates.count < 16 && scanned == candidates.count
            if cursor.complete && cursor.discovering && !cursor.heads.isEmpty {
                cursor.discovering = false; cursor.after = ""; cursor.complete = false
            }
            guard generation == TrainingReadCommit.sourceGeneration(in: modelContainer) else { throw Failure.stale }
            return .init(ownerKey: owner, generation: generation, previous: previous, cursor: cursor, items: items, scanned: scanned, rejected: rejected)
        }
    }
    func commit(_ batch: Batch, lease: TrainingReadLease,
                persist: @escaping @Sendable (ModelContext) throws -> Void = { try $0.save() }) async throws -> Result {
        try await TrainingWriteAdmission.performOnActor(in: modelContainer, actor: self, priority: .background,
            validate: { try lease.withActive { } }) { worker in
            precondition(!Thread.isMainThread)
            let owner = lease.ownerKey
            guard batch.ownerKey == owner else { throw CancellationError() }
            guard batch.generation == TrainingReadCommit.sourceGeneration(in: worker.modelContainer) else { throw Failure.stale }
            let marker = try worker.marker(owner: owner)
            guard marker?.summary == batch.previous else { throw Failure.stale }
            return try TrainingReadCommit.synchronized {
            do {
                var cursor = batch.cursor
                var simulations: [TrainingRecordKey: TrainingSimulationReadInput] = [:]
                var removed = 0, changed = 0
                for item in batch.items {
                    try lease.withActive { }
                    let id = item.id
                    var query = FetchDescriptor<TrainingSession>(predicate: #Predicate { $0.ownerKey == owner && $0.id == id })
                    query.fetchLimit = 1
                    guard let row = try worker.modelContext.fetch(query).first,
                          row.sourcePayloadSnapshot == item.original else { throw Failure.stale }
                    let entity = SyncEntityType.trainingSession, deletion = SyncOperation.delete
                    var deletes = FetchDescriptor<SyncPendingItem>(predicate: #Predicate {
                        $0.ownerKey == owner && $0.entityType == entity && $0.entityId == id && $0.operation == deletion
                    })
                    deletes.fetchLimit = 1
                    if !(try worker.modelContext.fetchIdentifiers(deletes)).isEmpty { continue }
                    if let successor = item.successor {
                        guard !PracticeReplayUse.isProtected(container: worker.modelContainer, owner: owner, kind: row.kind) else {
                            cursor.retryActive = true; continue
                        }
                        guard let newer = try worker.recoverySource(id: successor.id, owner: owner),
                              newer.payload == item.successorPayload else {
                            throw Failure.stale
                        }
                    }
                    row.sourcePayloadSnapshot = item.change.payload
                    simulations[item.change.summary.key] = item.change.summary
                    // Source and upload intent share the same transaction. The
                    // existing queue processor enforces account sync consent.
                    worker.modelContext.insert(SyncPendingItem(entityType: entity, entityId: id,
                        operation: SyncOperation.update, ownerKey: owner))
                    removed += item.change.bytesRemoved; changed += 1
                }
                let checkpoint = marker ?? TrainingReadRecord(sourceEntity: Self.entity, sourceID: Self.markerID, ownerKey: owner)
                if marker == nil { worker.modelContext.insert(checkpoint) }
                checkpoint.summary = try JSONEncoder().encode(cursor)
                try lease.withActive { }
                try TrainingReadCommit.save(worker.modelContext, origin: .maintenance, simulations: simulations, persist: persist)
                return .init(complete: batch.cursor.complete, scanned: batch.scanned, changed: changed,
                             bytesRemoved: removed, rejected: batch.rejected)
            } catch { worker.modelContext.rollback(); throw error }
            }
        }
    }
    private static func isRecoverySource(_ row: TrainingSession) -> Bool {
        if row.kind == "jumpPractice" || row.kind == "massePractice" { return row.sourceId == row.kind }
        return row.sourceId == row.kind + "2D" || row.sourceId == row.kind + "3D"
    }
    private func recoverySource(id: UUID, owner: String) throws -> TrainingSummarySource? {
        let entity = SyncEntityType.trainingSession, deletion = SyncOperation.delete
        var deletes = FetchDescriptor<SyncPendingItem>(predicate: #Predicate {
            $0.ownerKey == owner && $0.entityType == entity && $0.entityId == id && $0.operation == deletion
        })
        deletes.fetchLimit = 1; deletes.includePendingChanges = false
        guard try modelContext.fetchIdentifiers(deletes).isEmpty else { return nil }
        var request = FetchDescriptor<TrainingSession>(predicate: #Predicate { $0.ownerKey == owner && $0.id == id })
        request.includePendingChanges = false; request.fetchLimit = 2
        let rows = try modelContext.fetch(request)
        guard rows.count == 1, let row = rows.first, Self.isRecoverySource(row) else { return nil }
        return TrainingSummarySource(session: row, revision: UUID())
    }
}

/// Once a practice repository has been used in this process, background legacy
/// retirement must not invalidate a live controller's recovery value. The
/// existing transaction lock makes registration atomic with the final save.
enum PracticeReplayUse {
    private final class Use {
        weak var container: ModelContainer?
        var owners: Set<String> = []
        init(_ container: ModelContainer) { self.container = container }
    }
    private static var uses: [ObjectIdentifier: Use] = [:]
    static func protect(container: ModelContainer, owner: String, kind: String? = nil) {
        TrainingReadCommit.synchronized {
            uses = uses.filter { $0.value.container != nil }
            let key = ObjectIdentifier(container)
            let use = uses[key] ?? Use(container)
            use.owners.insert(owner + "\u{1f}" + (kind ?? "*")); uses[key] = use
        }
    }
    static func isProtected(container: ModelContainer, owner: String, kind: String? = nil) -> Bool {
        TrainingReadCommit.synchronized {
            let use = uses[ObjectIdentifier(container)]
            guard use?.container === container, let use else { return false }
            let prefix = owner + "\u{1f}"
            if let kind { return use.owners.contains(prefix + kind) || use.owners.contains(prefix + "*") }
            return use.owners.contains { $0.hasPrefix(prefix) }
        }
    }
}
