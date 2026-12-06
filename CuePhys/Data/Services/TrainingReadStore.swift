import Foundation
import SwiftData

/// Cancellation revokes future admission immediately, without waiting for SQLite.
/// An already authorized bounded commit may finish for its original owner; every
/// subsequent commit and UI publication must check this lease again.
final class TrainingReadLease: @unchecked Sendable {
    let ownerKey: String
    private let lock = NSRecursiveLock()
    private var active = true
    init(ownerKey: String) { self.ownerKey = ownerKey }
    func cancel() { lock.lock(); active = false; lock.unlock() }
    func withActive<T>(_ body: () throws -> T) throws -> T {
        lock.lock(); let allowed = active; lock.unlock()
        guard allowed else { throw CancellationError() }
        try Task.checkCancellation()
        return try body()
    }
    func readWhileActive<T>(_ body: () throws -> T) throws -> T {
        try withActive { }
        let value = try body()
        try withActive { }
        return value
    }
}

/// Public reader serializes work through a ModelActor that owns its context.
/// A source revision change replaces that actor instead of using foreign contexts
/// on an unrelated queue (unsafe in the original iOS 17 SwiftData runtime).
actor TrainingReadStore {
    typealias Limits = TrainingReadStoreSession.Limits
    typealias Progress = TrainingReadStoreSession.Progress
    typealias Page = TrainingReadStoreSession.Page
    typealias Candidate = TrainingReadStoreSession.Candidate
    typealias Work = TrainingReadStoreSession.Work
    typealias Built = TrainingReadStoreSession.Built
    private let container: ModelContainer
    private var sessionTask: Task<TrainingReadStoreSession, Never>?
    private var isRunning = false
    private var waiting: [CheckedContinuation<Void, Never>] = []
    private init(container: ModelContainer) { self.container = container }
    static func make(container: ModelContainer) async -> TrainingReadStore { .init(container: container) }

    private func session() async -> TrainingReadStoreSession {
        if let sessionTask {
            let reader = await sessionTask.value
            if await reader.matchesRevision() { return reader }
        }
        let container = container
        let task = Task {
            await withCheckedContinuation { continuation in
                // Explicit async dispatch guarantees construction is off-main;
                // the DefaultSerialModelExecutor then uses the context's own queue.
                DispatchQueue.global(qos: .utility).async {
                    continuation.resume(returning: TrainingReadStoreSession(container: container))
                }
            }
        }
        sessionTask = task
        return await task.value
    }

    private func perform<T: Sendable>(_ operation: @Sendable (TrainingReadStoreSession) async throws -> T) async throws -> T {
        if isRunning {
            await withCheckedContinuation { waiting.append($0) }
        } else { isRunning = true }
        defer {
            if waiting.isEmpty { isRunning = false }
            else { waiting.removeFirst().resume() }
        }
        for attempt in 0..<4 {
            try Task.checkCancellation()
            let reader = await session()
            do { return try await operation(reader) }
            catch TrainingReadStoreSession.Failure.staleContext {
                // A source write may win between selecting the reader and its fetch.
                // Retry on a fresh context; source UUID checks still reject late output.
                sessionTask = nil
                // Yield alone can exhaust all four attempts while the same SQLite
                // commit is still running on another executor. Give that bounded
                // write time to finish without blocking this actor or the UI.
                if attempt < 3 { try await Task.sleep(for: .milliseconds(5 << attempt)) }
            }
        }
        throw TrainingReadStoreSession.Failure.staleContext
    }
    func step(lease: TrainingReadLease, preferredRange: DateInterval? = nil, limits: Limits = .init()) async throws -> Progress {
        try await perform { try await $0.step(lease: lease, preferredRange: preferredRange, limits: limits) }
    }
    func readiness(lease: TrainingReadLease, generation: UInt64) async throws -> TrainingReadStoreSession.Readiness {
        try await perform { try await $0.readiness(lease: lease, generation: generation) }
    }
    func capture(_ candidate: Candidate, lease: TrainingReadLease) async throws -> Work? {
        try await perform { try await $0.capture(candidate, lease: lease) }
    }
    func build(_ work: Work, lease: TrainingReadLease) async throws -> Built {
        try await perform { try await $0.build(work, lease: lease) }
    }
    @discardableResult
    func publish(_ values: [Built], lease: TrainingReadLease,
                 persist: @escaping @Sendable (ModelContext) throws -> Void = { try $0.save() }) async throws -> Int {
        try await perform { try await $0.publish(values, lease: lease, persist: persist) }
    }
    func repairLegacyCognitiveBatch(lease: TrainingReadLease, limit: Int = 32) async throws -> Int {
        try await perform { try await $0.repairLegacyCognitiveBatch(lease: lease, limit: limit) }
    }
    func page(lease: TrainingReadLease, after: String = "", generation: UInt64, limit: Int = 64,
              historyRange: DateInterval? = nil, entity: String? = nil) async throws -> Page {
        try await perform { try await $0.page(lease: lease, after: after, generation: generation,
                                              limit: limit, historyRange: historyRange, entity: entity) }
    }
    func reportingPage<Value: Decodable & Sendable>(lease: TrainingReadLease, generation: UInt64,
                       window: TrainingReadStoreSession.ReportingWindow, statisticsOnly: Bool = false,
                       cursor: TrainingReadStoreSession.ReportingCursor = .init(), limit: Int = 128,
                       as valueType: Value.Type) async throws -> TrainingReadStoreSession.ReportingPage<Value> {
        try await perform { try await $0.reportingPage(lease: lease, generation: generation,
            window: window, statisticsOnly: statisticsOnly, cursor: cursor, limit: limit, as: valueType) }
    }
    func statisticsAvailability(lease: TrainingReadLease, generation: UInt64) async throws -> Bool {
        try await perform { try await $0.statisticsAvailability(lease: lease, generation: generation) }
    }
    func historyAvailability(lease: TrainingReadLease, generation: UInt64, range: DateInterval,
                             calendar: Calendar) async throws -> TrainingHistoryAvailability {
        try await perform { try await $0.historyAvailability(lease: lease, generation: generation,
            range: range, calendar: calendar) }
    }
    func cognitivePage(lease: TrainingReadLease, generation: UInt64, offset: Int,
                       limit: Int = 128) async throws -> TrainingCognitivePage {
        try await perform { try await $0.cognitivePage(lease:lease,generation:generation,offset:offset,limit:limit) }
    }
    func releaseCachedModels() { sessionTask = nil }
}

actor TrainingReadStoreSession: ModelActor {
    nonisolated let modelContainer: ModelContainer
    nonisolated let modelExecutor: any ModelExecutor
    enum Failure: Error { case staleContext }
    private var contextGeneration: UInt64
    // Keep the ordered source query inside its revision-bound actor. Only one
    // owner has a collection; completion, owner replacement or a fresh context
    // releases it. Source models never cross this actor boundary.
    private var cognitiveSources: (owner: String, values: FetchResultsCollection<AngleTestResult>)?
    // Revision-bound lazy collections avoid repeating a full date sort for every
    // discovery offset. They fault only the bounded ID/date projection, never
    // decode or retain an array of source payloads. Source writes replace this actor.
    private var discoverySessions: (owner: String, stage: Int, values: FetchResultsCollection<TrainingSession>)?
    private var discoveryAnswers: (owner: String, values: FetchResultsCollection<AngleTestResult>)?
    private var reportingManualSources: (owner: String, window: ReportingWindow, statisticsOnly: Bool,
                                         values: FetchResultsCollection<TrainingSession>)?
    private var reportingStatisticsAvailability: (owner: String, generation: UInt64, value: Bool)?
    init(container: ModelContainer) {
        precondition(!Thread.isMainThread)
        modelContainer = container
        let context = ModelContext(container)
        context.autosaveEnabled = false
        modelExecutor = DefaultSerialModelExecutor(modelContext: context)
        contextGeneration = TrainingReadCommit.generation(in: container)
    }
    func matchesRevision() -> Bool {
        contextGeneration == TrainingReadCommit.generation(in: modelContainer)
    }
    private func withContext<T>(_ body: (ModelContext) throws -> T) throws -> T {
        try TrainingReadCommit.transaction(in: modelContainer) {
            guard matchesRevision() else { throw Failure.staleContext }
            do {
                let result = try body(modelContext)
                contextGeneration = TrainingReadCommit.generation(in: modelContainer)
                return result
            } catch {
                modelContext.rollback()
                throw error
            }
        }
    }

    private func withTransaction<T>(lease: TrainingReadLease,
                                    _ body: (ModelContext) throws -> T) async throws -> T {
        try await TrainingWriteAdmission.perform(in: modelContainer, priority: .background) {
            try lease.withActive { try withContext(body) }
        }
    }

    /// Read-only work neither holds the commit lock nor delays foreground writes.
    /// A generation/transaction fence rejects mixed or not-yet-published results.
    private func withReadContext<T>(_ body: (ModelContext) throws -> T) throws -> T {
        let before = TrainingReadCommit.readStamp(in: modelContainer)
        guard !before.writing, before.generation == contextGeneration else { throw Failure.staleContext }
        let value = try body(modelContext)
        guard TrainingReadCommit.readStamp(in: modelContainer) == before else { throw Failure.staleContext }
        return value
    }

    private static let cursorID = UUID(uuidString: "F030B4C1-7AD1-4260-9017-765000000001")!
    private static let processID = UUID()
    private static let cursorEntity = "TrainingReadCursor"

    struct Limits: Sendable {
        var discoveryRows = 32
        var decodeRows = 16
        var payloadBytes = 8 * 1_024 * 1_024
    }
    struct Progress: Sendable {
        let discovered: Int
        let decoded: Int
        let published: Int
        let payloadBytes: Int
        let discoveryComplete: Bool
        let pending: Int
        let offMainThread: Bool
        var complete: Bool { discoveryComplete && pending == 0 }
    }
    struct Page: Sendable {
        let sessions: [TrainingRecordSummary]
        let answers: [TrainingCognitiveAnswer]
        let pendingKeys: [TrainingRecordKey]
        let unreadableKeys: [TrainingRecordKey]
        let nextKey: String?
        let generation: UInt64
        let rowsRead: Int
    }
    struct Candidate: Sendable {
        let entity: String
        let key: TrainingRecordKey
        let revision: UUID
    }
    enum Input: Sendable {
        case session(TrainingSummarySource)
        case answer(TrainingCognitiveAnswer)
    }
    struct Work: Sendable {
        let candidate: Candidate
        let input: Input
        var payloadBytes: Int {
            if case .session(let source) = input { return source.payload?.count ?? 0 }
            return 0
        }
    }
    struct Built: Sendable {
        let candidate: Candidate
        let state: String
        let data: Data?
        let historyDay: Date
        let historySort: Date
    }
    private struct Cursor: Codable {
        var version = TrainingRecordSummary.formatVersion
        var processID = TrainingReadStoreSession.processID
        var sourceGeneration: UInt64 = 0
        var stage = 0
        var offset = 0
        var preferredStart: Date?
        var preferredEnd: Date?
        var complete: Bool { stage >= 3 }
    }

    /// One bounded, cancellable unit; the caller yields between units and owns the lease.
    func step(lease: TrainingReadLease, preferredRange: DateInterval? = nil,
              limits: Limits = .init()) async throws -> Progress {
        precondition(limits.discoveryRows > 0 && limits.decodeRows > 0 && limits.payloadBytes > 0)
        let discovery = try await discover(lease: lease, preferredRange: preferredRange, limit: limits.discoveryRows)
        let candidates = try pending(lease: lease, preferredRange: preferredRange, limit: limits.decodeRows)
        let sourceIDs = try sourceIdentifiers(for: candidates, lease: lease)
        var values: [Built] = []
        var bytes = 0
        for candidate in candidates {
            try lease.withActive { }
            // Only one raw input is alive at a time. A single legacy oversized
            // record is allowed to finish alone; it never accumulates with peers.
            if bytes >= limits.payloadBytes { break }
            let sourceKey = TrainingReadRecord.key(entity: candidate.entity,
                owner: candidate.key.ownerKey, id: candidate.key.id)
            if let identifier = sourceIDs[sourceKey],
               let work = try capture(candidate, lease: lease, identifier: identifier) {
                if bytes > 0 && bytes + work.payloadBytes > limits.payloadBytes { break }
                bytes += work.payloadBytes
                values.append(try build(work, lease: lease))
            }
        }
        let published = try await publish(values, lease: lease)
        let owner = lease.ownerKey
        let pendingState = TrainingSummaryState.pending.rawValue
        let version = TrainingRecordSummary.formatVersion
        let count = try withReadContext { context in try context.fetchCount(FetchDescriptor<TrainingReadRecord>(predicate: #Predicate {
            $0.ownerKey == owner && ($0.sourceEntity == "TrainingSession" || $0.sourceEntity == "AngleTestResult")
                && ($0.state == pendingState || $0.summaryVersion != version)
        })) }
        return .init(discovered: discovery.added, decoded: values.count, published: published,
            payloadBytes: bytes, discoveryComplete: discovery.complete, pending: count,
            offMainThread: isExecutingOffMainThread())
    }

    private func isExecutingOffMainThread() -> Bool { !Thread.isMainThread }

    private func discover(lease: TrainingReadLease, preferredRange: DateInterval?, limit: Int) async throws -> (added: Int, complete: Bool) {
        try await withTransaction(lease: lease) { context in
                let owner = lease.ownerKey
                let cursorKey = TrainingReadRecord.key(entity: Self.cursorEntity, owner: owner, id: Self.cursorID)
                let stored = try context.fetch(FetchDescriptor<TrainingReadRecord>(predicate: #Predicate { $0.key == cursorKey })).first
                var cursor: Cursor
                if let data = stored?.summary {
                    do { cursor = try JSONDecoder().decode(Cursor.self, from: data) }
                    catch { print("[TrainingReadStore] Invalid discovery checkpoint; rebuilding: \(error)"); cursor = Cursor() }
                } else { cursor = Cursor() }
                if cursor.version != TrainingRecordSummary.formatVersion { cursor = Cursor() }
                if cursor.complete {
                    discoverySessions = nil; discoveryAnswers = nil
                    return (0, true)
                }
                let generation = TrainingReadCommit.sourceGeneration(in: modelContainer)
                // Offset is used only for discovery, never user-facing pagination.
                // Restart interrupted discovery if its ordering may have changed;
                // already completed summaries are skipped without decoding again.
                if cursor.processID != Self.processID || cursor.sourceGeneration != generation {
                    cursor = Cursor(); cursor.sourceGeneration = generation
                }
                if cursor.stage == 0 && cursor.offset == 0 {
                    cursor.preferredStart = preferredRange?.start; cursor.preferredEnd = preferredRange?.end
                    if preferredRange == nil { cursor.stage = 1 }
                }
                var sources: [(String, UUID, String, Date)] = []
                if cursor.stage < 2 {
                    var request = FetchDescriptor<TrainingSession>(predicate: #Predicate { $0.ownerKey == owner },
                        sortBy: [SortDescriptor(\.date)])
                    if cursor.stage == 0, let start = cursor.preferredStart, let end = cursor.preferredEnd {
                        request.predicate = #Predicate { $0.ownerKey == owner && $0.date >= start && $0.date < end }
                    }
                    // Discovery needs identities only. In particular, do not
                    // carry simulation blobs through every sorted offset page.
                    request.propertiesToFetch = [\.id, \.kind, \.date]
                    request.includePendingChanges = false
                    if discoverySessions?.owner != owner || discoverySessions?.stage != cursor.stage {
                        discoverySessions = (owner, cursor.stage, try context.fetch(request, batchSize: limit))
                    }
                    if let rows = discoverySessions?.values, cursor.offset < rows.endIndex {
                        let end = min(cursor.offset + limit, rows.endIndex)
                        sources = (cursor.offset..<end).map {
                            let row = rows[$0]
                            return ("TrainingSession", row.id, row.kind, row.date)
                        }
                    }
                } else {
                    var request = FetchDescriptor<AngleTestResult>(predicate: #Predicate { $0.ownerKey == owner },
                        sortBy: [SortDescriptor(\.date)])
                    request.propertiesToFetch = [\.id, \.date]
                    request.includePendingChanges = false
                    if discoveryAnswers?.owner != owner {
                        discoveryAnswers = (owner, try context.fetch(request, batchSize: limit))
                    }
                    if let rows = discoveryAnswers?.values, cursor.offset < rows.endIndex {
                        let end = min(cursor.offset + limit, rows.endIndex)
                        sources = (cursor.offset..<end).map { ("AngleTestResult", rows[$0].id, "cognitive", rows[$0].date) }
                    }
                }
                let sourceIDs = sources.map { $0.1 }
                let sourceKeys = sources.map { TrainingReadRecord.key(entity: $0.0, owner: owner, id: $0.1) }
                let sourceEntity = cursor.stage < 2 ? "TrainingSession" : "AngleTestResult"
                let existing: Set<String>
                if sourceIDs.isEmpty { existing = [] }
                else {
                    existing = Set(try context.fetch(FetchDescriptor<TrainingReadRecord>(predicate: #Predicate {
                        sourceKeys.contains($0.key) && $0.ownerKey == owner
                            && $0.sourceEntity == sourceEntity && sourceIDs.contains($0.sourceID)
                    })).map(\.key))
                }
                var added = 0
                for (entity, id, kind, date) in sources {
                    let key = TrainingReadRecord.key(entity: entity, owner: owner, id: id)
                    if !existing.contains(key) {
                        let row = TrainingReadRecord(sourceEntity: entity, sourceID: id, ownerKey: owner)
                        row.kind = kind; row.sourceDate = date; row.historyDay = date; row.historySort = date
                        context.insert(row); added += 1
                    }
                }
                let previousStage = cursor.stage
                cursor.offset += sources.count
                if sources.count < limit {
                    cursor.stage += 1; cursor.offset = 0
                    discoverySessions = nil; discoveryAnswers = nil
                }
                let marker = stored ?? TrainingReadRecord(sourceEntity: Self.cursorEntity, sourceID: Self.cursorID, ownerKey: owner)
                if stored == nil { context.insert(marker) }
                marker.summary = try JSONEncoder().encode(cursor)
                marker.summaryVersion = TrainingRecordSummary.formatVersion
                try lease.withActive { }
                try context.save()
                if added > 0 || cursor.stage != previousStage { TrainingReadCommit.publishDerived(in: modelContainer) }
                return (added, cursor.complete)
        }
    }

    struct Readiness: Equatable, Sendable {
        let training: Bool
        let cognitive: Bool
    }

    /// A date-filtered pending check is insufficient: decoding can move a
    /// record's history day. Prove the whole required entity until a finer
    /// source-date contract exists. Other entities do not hold this one back.
    func readiness(lease: TrainingReadLease, generation expected: UInt64) throws -> Readiness {
        try lease.readWhileActive {
            try withReadContext { context in
                guard TrainingReadCommit.generation(in: modelContainer) == expected else {
                    throw TrainingReadCache<String, Int>.Failure.staleRevision
                }
                let owner = lease.ownerKey
                let key = TrainingReadRecord.key(entity: Self.cursorEntity, owner: owner, id: Self.cursorID)
                let marker = try context.fetch(FetchDescriptor<TrainingReadRecord>(predicate: #Predicate { $0.key == key })).first
                guard let data = marker?.summary, let cursor = try? JSONDecoder().decode(Cursor.self, from: data),
                      cursor.version == TrainingRecordSummary.formatVersion,
                      cursor.complete || (cursor.processID == Self.processID
                          && cursor.sourceGeneration == TrainingReadCommit.sourceGeneration(in: modelContainer)) else {
                    return .init(training: false, cognitive: false)
                }
                var legacy = FetchDescriptor<AngleTestResult>(predicate: #Predicate {
                    $0.ownerKey == owner && $0.sessionId == nil
                })
                legacy.fetchLimit = 1
                guard try context.fetchIdentifiers(legacy).isEmpty else {
                    return .init(training: false, cognitive: false)
                }
                let pending = TrainingSummaryState.pending.rawValue
                let version = TrainingRecordSummary.formatVersion
                func ready(_ entity: String, discovered: Bool) throws -> Bool {
                    guard discovered else { return false }
                    var request = FetchDescriptor<TrainingReadRecord>(predicate: #Predicate {
                        $0.ownerKey == owner && $0.sourceEntity == entity
                            && ($0.state == pending || $0.summaryVersion != version)
                    })
                    request.fetchLimit = 1
                    return try context.fetchIdentifiers(request).isEmpty
                }
                return try .init(training: ready("TrainingSession", discovered: cursor.stage >= 2),
                                 cognitive: ready("AngleTestResult", discovered: cursor.complete))
            }
        }
    }

    private func pending(lease: TrainingReadLease, preferredRange: DateInterval?, limit: Int) throws -> [Candidate] {
        try lease.readWhileActive {
            try withReadContext { context in
                let owner = lease.ownerKey, state = TrainingSummaryState.pending.rawValue
                let version = TrainingRecordSummary.formatVersion
                func fetch(_ range: DateInterval?) throws -> [Candidate] {
                    var request = FetchDescriptor<TrainingReadRecord>(sortBy: [SortDescriptor(\.sourceDate, order: .reverse), SortDescriptor(\.key, comparator: .lexical)])
                    if let range {
                        let start = range.start, end = range.end
                        request.predicate = #Predicate {
                            $0.ownerKey == owner && ($0.sourceEntity == "TrainingSession" || $0.sourceEntity == "AngleTestResult")
                                && ($0.state == state || $0.summaryVersion != version) && $0.sourceDate >= start && $0.sourceDate < end
                        }
                    } else {
                        request.predicate = #Predicate {
                            $0.ownerKey == owner && ($0.sourceEntity == "TrainingSession" || $0.sourceEntity == "AngleTestResult")
                                && ($0.state == state || $0.summaryVersion != version)
                        }
                    }
                    request.fetchLimit = limit
                    return try context.fetch(request).map { .init(entity: $0.sourceEntity,
                        key: .init(ownerKey: $0.ownerKey, id: $0.sourceID), revision: $0.sourceRevision) }
                }
                if let preferredRange {
                    let preferred = try fetch(preferredRange)
                    if !preferred.isEmpty { return preferred }
                }
                return try fetch(nil)
            }
        }
    }

    /// Resolve only this decode batch's identities. Selecting ID columns avoids
    /// accumulating payloads before the one-record byte-budget check below.
    private func sourceIdentifiers(for candidates: [Candidate], lease: TrainingReadLease) throws -> [String: PersistentIdentifier] {
        try lease.readWhileActive {
            try withReadContext { context in
                let owner = lease.ownerKey
                var result: [String: PersistentIdentifier] = [:]
                let sessions = candidates.filter { $0.entity == "TrainingSession" && $0.key.ownerKey == owner }.map { $0.key.id }
                if !sessions.isEmpty {
                    var request = FetchDescriptor<TrainingSession>(predicate: #Predicate {
                        $0.ownerKey == owner && sessions.contains($0.id)
                    })
                    request.propertiesToFetch = [\.id]
                    for row in try context.fetch(request) {
                        let key = TrainingReadRecord.key(entity: "TrainingSession", owner: owner, id: row.id)
                        if result[key] == nil { result[key] = row.persistentModelID }
                    }
                }
                let answers = candidates.filter { $0.entity == "AngleTestResult" && $0.key.ownerKey == owner }.map { $0.key.id }
                if !answers.isEmpty {
                    var request = FetchDescriptor<AngleTestResult>(predicate: #Predicate {
                        $0.ownerKey == owner && answers.contains($0.id)
                    })
                    request.propertiesToFetch = [\.id]
                    for row in try context.fetch(request) {
                        let key = TrainingReadRecord.key(entity: "AngleTestResult", owner: owner, id: row.id)
                        if result[key] == nil { result[key] = row.persistentModelID }
                    }
                }
                return result
            }
        }
    }

    func capture(_ candidate: Candidate, lease: TrainingReadLease) throws -> Work? {
        try capture(candidate, lease: lease, identifier: nil)
    }

    private func capture(_ candidate: Candidate, lease: TrainingReadLease,
                         identifier: PersistentIdentifier?) throws -> Work? {
        try lease.readWhileActive {
            try withReadContext { context in
                guard candidate.key.ownerKey == lease.ownerKey else { throw CancellationError() }
                guard let row = try stored(candidate, in: context), row.sourceRevision == candidate.revision else { return nil }
                let id = candidate.key.id, owner = candidate.key.ownerKey
                if candidate.entity == "TrainingSession" {
                    let source: TrainingSession?
                    if let identifier { source = context.model(for: identifier) as? TrainingSession }
                    else { source = try context.fetch(FetchDescriptor<TrainingSession>(predicate:
                        #Predicate { $0.id == id && $0.ownerKey == owner })).first }
                    guard let session = source, session.id == id, session.ownerKey == owner else { return nil }
                    let answers: [TrainingCognitiveAnswer]
                    if session.kind == "cognitive" {
                        answers = try context.fetch(FetchDescriptor<AngleTestResult>(predicate:
                            #Predicate { $0.ownerKey == owner && $0.sessionId == id })).map(TrainingCognitiveAnswer.init)
                    } else { answers = [] }
                    return .init(candidate: candidate, input: .session(.init(session: session,
                        revision: candidate.revision, answers: answers)))
                }
                let source: AngleTestResult?
                if let identifier { source = context.model(for: identifier) as? AngleTestResult }
                else { source = try context.fetch(FetchDescriptor<AngleTestResult>(predicate:
                    #Predicate { $0.id == id && $0.ownerKey == owner })).first }
                guard let answer = source, answer.id == id, answer.ownerKey == owner else { return nil }
                return .init(candidate: candidate, input: .answer(.init(result: answer)))
            }
        }
    }

    func build(_ work: Work, lease: TrainingReadLease) throws -> Built {
        try lease.withActive { }
        guard work.candidate.key.ownerKey == lease.ownerKey else { throw CancellationError() }
        switch work.input {
        case .session(let source):
            let summary = TrainingSummaryBuilder.build(source)
            return .init(candidate: work.candidate, state: summary.state.rawValue,
                data: try JSONEncoder().encode(summary),
                historyDay: summary.historyDayDate.resolved(timeZone: TimeZone(secondsFromGMT: 0)!),
                historySort: summary.historySortDate.resolved(timeZone: TimeZone(secondsFromGMT: 0)!))
        case .answer(let answer):
            return .init(candidate: work.candidate, state: TrainingSummaryState.recorded.rawValue,
                data: try JSONEncoder().encode(answer), historyDay: answer.date, historySort: answer.date)
        }
    }

    /// The last check and save are indivisible with respect to every source commit.
    @discardableResult
    func publish(_ values: [Built], lease: TrainingReadLease,
                 persist: (ModelContext) throws -> Void = { try $0.save() }) async throws -> Int {
        try await withTransaction(lease: lease) { context in
                guard !values.isEmpty else { return 0 }
                let owner = lease.ownerKey
                var accepted = 0
                // Check existence once per bounded entity batch, selecting only IDs.
                // The write admission still spans revalidation and save; neither a
                // concurrent deletion nor an older source revision can be published.
                for offset in stride(from: 0, to: values.count, by: 128) {
                    let batch = values[offset..<min(offset + 128, values.count)]
                        .filter { $0.candidate.key.ownerKey == owner }
                    let keys = batch.map { TrainingReadRecord.key(entity: $0.candidate.entity,
                        owner: owner, id: $0.candidate.key.id) }
                    guard !keys.isEmpty else { continue }
                    let rows = try context.fetch(FetchDescriptor<TrainingReadRecord>(predicate: #Predicate {
                        keys.contains($0.key) && $0.ownerKey == owner
                    }))
                    let byKey = Dictionary(uniqueKeysWithValues: rows.map { ($0.key, $0) })
                    var existing = Set<String>()
                    let sessionIDs = batch.filter { $0.candidate.entity == "TrainingSession" }.map { $0.candidate.key.id }
                    if !sessionIDs.isEmpty {
                        var request = FetchDescriptor<TrainingSession>(predicate: #Predicate {
                            $0.ownerKey == owner && sessionIDs.contains($0.id)
                        })
                        request.propertiesToFetch = [\.id]
                        for row in try context.fetch(request) {
                            existing.insert(TrainingReadRecord.key(entity: "TrainingSession", owner: owner, id: row.id))
                        }
                    }
                    let answerIDs = batch.filter { $0.candidate.entity == "AngleTestResult" }.map { $0.candidate.key.id }
                    if !answerIDs.isEmpty {
                        var request = FetchDescriptor<AngleTestResult>(predicate: #Predicate {
                            $0.ownerKey == owner && answerIDs.contains($0.id)
                        })
                        request.propertiesToFetch = [\.id]
                        for row in try context.fetch(request) {
                            existing.insert(TrainingReadRecord.key(entity: "AngleTestResult", owner: owner, id: row.id))
                        }
                    }
                    for value in batch {
                        let key = TrainingReadRecord.key(entity: value.candidate.entity, owner: owner, id: value.candidate.key.id)
                        guard existing.contains(key), let row = byKey[key],
                              row.sourceRevision == value.candidate.revision else { continue }
                        row.summary = value.data; row.state = value.state
                        row.summaryVersion = TrainingRecordSummary.formatVersion
                        row.historyDay = value.historyDay; row.historySort = value.historySort
                        accepted += 1
                    }
                }
                if accepted > 0 {
                    try lease.withActive { }
                    try persist(context)
                    TrainingReadCommit.publishDerived(in: modelContainer)
                }
                return accepted
        }
    }

    private func stored(_ candidate: Candidate, in context: ModelContext) throws -> TrainingReadRecord? {
        let key = TrainingReadRecord.key(entity: candidate.entity, owner: candidate.key.ownerKey, id: candidate.key.id)
        return try context.fetch(FetchDescriptor<TrainingReadRecord>(predicate: #Predicate { $0.key == key })).first
    }

    private struct CognitiveCursor: Codable {
        var sessionID: UUID
        var firstDate: Date
        var lastDate: Date
    }

    /// The pre-existing legacy repair, now in bounded transactions on this executor.
    /// A persistent per-owner/type boundary preserves the old 30-minute grouping
    /// across cancellation and process restart. It never adds upload queue entries.
    func repairLegacyCognitiveBatch(lease: TrainingReadLease, limit: Int = 32) async throws -> Int {
        precondition(limit > 0)
        return try await withTransaction(lease: lease) { context in
                var request = FetchDescriptor<AngleTestResult>(predicate: #Predicate { $0.sessionId == nil },
                    sortBy: [SortDescriptor(\.date)])
                request.fetchLimit = limit
                let answers = try context.fetch(request)
                for answer in answers {
                    let owner = answer.ownerKey, quiz = answer.quizType
                    let entity = "CognitiveRepairCursor:" + quiz
                    let key = TrainingReadRecord.key(entity: entity, owner: owner, id: Self.cursorID)
                    let stored = try context.fetch(FetchDescriptor<TrainingReadRecord>(predicate: #Predicate { $0.key == key })).first
                    var cursor: CognitiveCursor?
                    if let data = stored?.summary {
                        do { cursor = try JSONDecoder().decode(CognitiveCursor.self, from: data) }
                        catch { print("[TrainingReadStore] Invalid cognitive repair checkpoint: \(error)") }
                    }
                    var session: TrainingSession?
                    if let previous = cursor, answer.date >= previous.lastDate,
                       answer.date.timeIntervalSince(previous.lastDate) <= AngleSessionInference.gap {
                        let id = previous.sessionID
                        session = try context.fetch(FetchDescriptor<TrainingSession>(predicate:
                            #Predicate { $0.id == id && $0.ownerKey == owner && $0.kind == "cognitive" })).first
                    }
                    if session == nil {
                        let created = CognitiveSessionRecorder.makeSession(quizType: quiz,
                            start: answer.date, end: answer.date, ownerKey: owner)
                        context.insert(created); session = created
                        cursor = CognitiveCursor(sessionID: created.id, firstDate: answer.date, lastDate: answer.date)
                    }
                    guard let session, var cursor else { preconditionFailure("Missing cognitive repair session") }
                    cursor.lastDate = answer.date
                    session.totalDurationMinutes = CognitiveSessionRecorder.durationMinutes(from: cursor.firstDate, to: cursor.lastDate)
                    answer.sessionId = session.id
                    let marker = stored ?? TrainingReadRecord(sourceEntity: entity, sourceID: Self.cursorID, ownerKey: owner)
                    if stored == nil { context.insert(marker) }
                    marker.summary = try JSONEncoder().encode(cursor)
                }
                if !answers.isEmpty {
                    try Task.checkCancellation()
                    try lease.withActive { }
                    try context.saveTrainingChanges()
                }
                return answers.count
        }
    }

    /// Stable keyset pagination. A write invalidates the cursor rather than silently
    /// mixing generations (including same-count edits and in-page deletions).
    func page(lease: TrainingReadLease, after: String = "", generation expected: UInt64,
              limit: Int = 64, historyRange: DateInterval? = nil, entity: String? = nil) throws -> Page {
        precondition(limit > 0 && limit <= 256)
        precondition(entity == nil || entity == "TrainingSession" || entity == "AngleTestResult")
        return try lease.readWhileActive {
            try withReadContext { context in
                guard TrainingReadCommit.generation(in: modelContainer) == expected else { throw TrainingReadCache<String, Int>.Failure.staleRevision }
                let owner = lease.ownerKey
                var request = FetchDescriptor<TrainingReadRecord>(predicate: #Predicate {
                    $0.ownerKey == owner && $0.key > after
                        && ($0.sourceEntity == "TrainingSession" || $0.sourceEntity == "AngleTestResult")
                }, sortBy: [SortDescriptor(\.key, comparator: .lexical)])
                if let entity {
                    let prefix = TrainingReadRecord.keyPrefix(entity: entity, owner: owner)
                    let lower = after.isEmpty ? prefix : after, upper = prefix + "~"
                    request = FetchDescriptor<TrainingReadRecord>(predicate: #Predicate {
                        $0.ownerKey == owner && $0.key > lower && $0.key < upper && $0.sourceEntity == entity
                    }, sortBy: [SortDescriptor(\.key, comparator: .lexical)])
                }
                if let historyRange {
                    let start = historyRange.start, end = historyRange.end
                    let prefix = TrainingReadRecord.keyPrefix(entity: "TrainingSession", owner: owner)
                    let lower = after.isEmpty ? prefix : after, upper = prefix + "~"
                    request = FetchDescriptor<TrainingReadRecord>(predicate: #Predicate {
                        $0.ownerKey == owner && $0.key > lower && $0.key < upper && $0.sourceEntity == "TrainingSession"
                            && $0.historyDay >= start && $0.historyDay < end
                    }, sortBy: [SortDescriptor(\.key, comparator: .lexical)])
                }
                request.fetchLimit = limit
                let rows = try context.fetch(request)
                var sessions: [TrainingRecordSummary] = [], answers: [TrainingCognitiveAnswer] = []
                let decoder = JSONDecoder()
                var pending: [TrainingRecordKey] = [], unreadable: [TrainingRecordKey] = []
                for row in rows {
                    let key = TrainingRecordKey(ownerKey: owner, id: row.sourceID)
                    guard row.state != TrainingSummaryState.pending.rawValue,
                          row.summaryVersion == TrainingRecordSummary.formatVersion else { pending.append(key); continue }
                    guard let data = row.summary else { unreadable.append(key); continue }
                    if row.sourceEntity == "TrainingSession" {
                        sessions.append(try decoder.decode(TrainingRecordSummary.self, from: data))
                    } else { answers.append(try decoder.decode(TrainingCognitiveAnswer.self, from: data)) }
                }
                return .init(sessions: sessions, answers: answers, pendingKeys: pending, unreadableKeys: unreadable,
                    nextKey: rows.count == limit ? rows.last?.key : nil, generation: expected, rowsRead: rows.count)
            }
        }
    }

    struct ReportingWindow: Equatable, Sendable {
        let start: Date
        let end: Date?
    }
    struct ReportingCursor: Sendable {
        var key: String? = ""
        var manualOffset = 0
    }
    struct ReportingPage<Value: Sendable>: Sendable {
        let sessions: [Value]
        let next: ReportingCursor?
    }

    /// Reporting dates use sourceDate except manual civil dates. A source-date
    /// page plus a disjoint manual-source page is a conservative candidate set,
    /// including old manual metadata on any kind. Resolve exact civil dates in
    /// the consumer; historyDay cannot substitute for reportingDate.
    func reportingPage<Value: Decodable & Sendable>(lease: TrainingReadLease, generation expected: UInt64, window: ReportingWindow,
                       statisticsOnly: Bool, cursor: ReportingCursor, limit: Int,
                       as valueType: Value.Type) throws -> ReportingPage<Value> {
        precondition(limit > 0 && limit <= 256)
        return try lease.readWhileActive {
            try withReadContext { context in
                guard TrainingReadCommit.generation(in: modelContainer) == expected else {
                    throw TrainingReadCache<String, Int>.Failure.staleRevision
                }
                let owner = lease.ownerKey, start = window.start, end = window.end ?? .distantFuture
                let bounded = window.end != nil
                let statisticsKinds = ["drill", "cognitive", "tool"]
                let rows: [TrainingReadRecord]
                let next: ReportingCursor?
                if let after = cursor.key {
                    let prefix = TrainingReadRecord.keyPrefix(entity: "TrainingSession", owner: owner)
                    let lower = after.isEmpty ? prefix : after, upper = prefix + "~"
                    var request = FetchDescriptor<TrainingReadRecord>(predicate: #Predicate {
                        $0.ownerKey == owner && $0.sourceEntity == "TrainingSession" && $0.key > lower && $0.key < upper
                            && $0.sourceDate >= start && (!bounded || $0.sourceDate < end)
                            && (!statisticsOnly || statisticsKinds.contains($0.kind))
                    }, sortBy: [SortDescriptor(\.key, comparator: .lexical)])
                    request.fetchLimit = limit
                    rows = try context.fetch(request)
                    // Always visit the manual-source stream, including when the
                    // ordinary source-date stream is empty.
                    next = .init(key: rows.count == limit ? rows.last?.key : nil)
                } else {
                    var request = FetchDescriptor<TrainingSession>(predicate: #Predicate {
                        $0.ownerKey == owner && $0.sourceKind == "manualTraining"
                            && ($0.date < start || (bounded && $0.date >= end))
                            && (!statisticsOnly || statisticsKinds.contains($0.kind))
                    }, sortBy: [SortDescriptor(\.date)])
                    request.includePendingChanges = false
                    request.propertiesToFetch = [\.id]
                    if reportingManualSources?.owner != owner || reportingManualSources?.window != window
                        || reportingManualSources?.statisticsOnly != statisticsOnly {
                        reportingManualSources = (owner, window, statisticsOnly, try context.fetch(request, batchSize: limit))
                    }
                    guard let sources = reportingManualSources?.values, cursor.manualOffset < sources.endIndex else {
                        reportingManualSources = nil
                        return .init(sessions: [], next: nil)
                    }
                    let stop = min(cursor.manualOffset + limit, sources.endIndex)
                    let ids = (cursor.manualOffset..<stop).map { sources[$0].id }
                    let hasMore = stop < sources.endIndex
                    if !hasMore { reportingManualSources = nil }
                    let keys = ids.map { TrainingReadRecord.key(entity: "TrainingSession", owner: owner, id: $0) }
                    let summaries = FetchDescriptor<TrainingReadRecord>(predicate: #Predicate {
                        $0.ownerKey == owner && $0.sourceEntity == "TrainingSession" && keys.contains($0.key)
                    })
                    rows = try context.fetch(summaries)
                    guard Set(rows.map(\.sourceID)) == Set(ids) else {
                        throw TrainingReadCache<String, Int>.Failure.staleRevision
                    }
                    next = hasMore ? .init(key: nil, manualOffset: stop) : nil
                }
                let decoder = JSONDecoder()
                let summaries = try rows.compactMap { row -> Value? in
                    guard row.state != TrainingSummaryState.pending.rawValue,
                          row.summaryVersion == TrainingRecordSummary.formatVersion else {
                        throw TrainingReadCache<String, Int>.Failure.staleRevision
                    }
                    guard let data = row.summary else { return nil }
                    return try decoder.decode(valueType, from: data)
                }
                return .init(sessions: summaries, next: next)
            }
        }
    }

    /// Keep the all-time training empty state and the old pending guard while
    /// statistics pages read only their contributing kinds and date candidates.
    func statisticsAvailability(lease: TrainingReadLease, generation expected: UInt64) throws -> Bool {
        try lease.readWhileActive {
            try withReadContext { context in
                guard TrainingReadCommit.generation(in: modelContainer) == expected else {
                    throw TrainingReadCache<String, Int>.Failure.staleRevision
                }
                let owner = lease.ownerKey, version = TrainingRecordSummary.formatVersion
                if let cached = reportingStatisticsAvailability, cached.owner == owner, cached.generation == expected { return cached.value }
                let prefix = TrainingReadRecord.keyPrefix(entity: "TrainingSession", owner: owner), upper = prefix + "~"
                var pending = FetchDescriptor<TrainingReadRecord>(predicate: #Predicate {
                    $0.ownerKey == owner && $0.sourceEntity == "TrainingSession" && $0.key > prefix && $0.key < upper
                        && ($0.state == "pending" || $0.summaryVersion != version)
                })
                pending.fetchLimit = 1
                guard try context.fetchIdentifiers(pending).isEmpty else {
                    throw TrainingReadCache<String, Int>.Failure.staleRevision
                }
                var existence = FetchDescriptor<TrainingReadRecord>(predicate: #Predicate {
                    $0.ownerKey == owner && $0.sourceEntity == "TrainingSession" && $0.key > prefix && $0.key < upper
                        && ($0.kind == "drill" || $0.kind == "cognitive") && $0.summary != nil
                })
                existence.fetchLimit = 1
                let value = try !context.fetchIdentifiers(existence).isEmpty
                reportingStatisticsAvailability = (owner, expected, value)
                return value
            }
        }
    }

    /// Preserve the repository's equal-date ordering. UUID order of derived
    /// records is different and changes latest-cohort choice and five-answer bins.
    /// Only ID/date source properties are requested; scores come from summaries.
    func cognitivePage(lease: TrainingReadLease, generation expected: UInt64,
                       offset: Int, limit: Int) throws -> TrainingCognitivePage {
        precondition(offset >= 0 && limit > 0 && limit <= 256)
        return try lease.readWhileActive {
            try withReadContext { context in
                guard TrainingReadCommit.generation(in:modelContainer) == expected else {
                    throw TrainingReadCache<String,Int>.Failure.staleRevision
                }
                let owner = lease.ownerKey
                if offset == 0 || cognitiveSources?.owner != owner {
                    var source = FetchDescriptor<AngleTestResult>(predicate:#Predicate { $0.ownerKey == owner },
                        sortBy:[SortDescriptor(\.date,order:.reverse)])
                    source.propertiesToFetch = [\.id, \.date]
                    // A reader context consumes committed sources. SwiftData's
                    // batch collection rejects includePendingChanges == true.
                    source.includePendingChanges = false
                    cognitiveSources = (owner, try context.fetch(source, batchSize:128))
                }
                guard let sources = cognitiveSources?.values, offset < sources.endIndex else {
                    cognitiveSources = nil
                    return .init(answers:[],nextOffset:nil)
                }
                let end = min(offset + limit, sources.endIndex)
                let ids = (offset..<end).map { sources[$0].id }
                if end == sources.endIndex { cognitiveSources = nil }
                if ids.isEmpty { return .init(answers:[],nextOffset:nil) }
                let keys = ids.map { TrainingReadRecord.key(entity:"AngleTestResult",owner:owner,id:$0) }
                let records = try context.fetch(FetchDescriptor<TrainingReadRecord>(predicate:#Predicate {
                    keys.contains($0.key) && $0.ownerKey == owner
                        && $0.sourceEntity == "AngleTestResult" && ids.contains($0.sourceID)
                }))
                let byID = Dictionary(uniqueKeysWithValues:records.map { ($0.sourceID,$0) })
                let answers = try ids.map { id -> TrainingCognitiveAnswer in
                    guard let record = byID[id], record.state == "recorded",
                          record.summaryVersion == TrainingRecordSummary.formatVersion, let data = record.summary else {
                        throw TrainingReadCache<String,Int>.Failure.staleRevision
                    }
                    return try JSONDecoder().decode(TrainingCognitiveAnswer.self,from:data)
                }
                return .init(answers:answers,nextOffset:ids.count == limit ? offset + ids.count : nil)
            }
        }
    }

    func historyAvailability(lease: TrainingReadLease, generation expected: UInt64, range: DateInterval,
                             calendar: Calendar) throws -> TrainingHistoryAvailability {
        try lease.readWhileActive {
            try withReadContext { context in
                guard TrainingReadCommit.generation(in: modelContainer) == expected else {
                    throw TrainingReadCache<String, Int>.Failure.staleRevision
                }
                let owner = lease.ownerKey
                let kinds = TrainingReadKind.allCases.map(\.rawValue)
                let prefix = TrainingReadRecord.keyPrefix(entity: "TrainingSession", owner: owner), upper = prefix + "~"
                var existence = FetchDescriptor<TrainingReadRecord>(predicate: #Predicate {
                    $0.ownerKey == owner && $0.sourceEntity == "TrainingSession" && $0.key > prefix && $0.key < upper
                        && $0.state == "recorded" && kinds.contains($0.kind)
                })
                existence.fetchLimit = 1
                let hasRows = try !context.fetchIdentifiers(existence).isEmpty
                var allUnreadable: [String: Int] = [:]
                var unreadable: [String: Int] = [:], byDay: [Date: Int] = [:]
                let start = range.start, end = range.end
                var after = prefix
                repeat {
                    // Read bounded compact metadata, never source payloads. A missing
                    // payload cannot prove a completed practice or a score of zero.
                    try Task.checkCancellation()
                    var request = FetchDescriptor<TrainingReadRecord>(predicate: #Predicate {
                        $0.ownerKey == owner && $0.sourceEntity == "TrainingSession"
                            && $0.state == "unreadable" && kinds.contains($0.kind) && $0.key > after && $0.key < upper
                    }, sortBy: [SortDescriptor(\.key, comparator: .lexical)])
                    request.fetchLimit = 128
                    request.propertiesToFetch = [\.key, \.kind, \.sourceDate]
                    let rows = try context.fetch(request)
                    for row in rows {
                        allUnreadable[row.kind, default: 0] += 1
                        if row.sourceDate >= start && row.sourceDate < end {
                            unreadable[row.kind, default: 0] += 1
                            byDay[calendar.startOfDay(for: row.sourceDate), default: 0] += 1
                        }
                    }
                    guard rows.count == 128, let last = rows.last else { break }
                    after = last.key
                } while true
                return .init(hasRecords: hasRows, unreadable: unreadable,
                             allUnreadable: allUnreadable, unreadableByDay: byDay)
            }
        }
    }
}
