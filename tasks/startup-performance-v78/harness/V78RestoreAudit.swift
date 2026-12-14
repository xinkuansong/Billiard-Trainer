// Isolated, offline server simulator backed by a frozen source SQLite store.
import Foundation
import SwiftData

private actor V78DiskPageSession: ModelActor {
    nonisolated let modelContainer: ModelContainer
    nonisolated let modelExecutor: any ModelExecutor
    let timestamp = TabPerformanceFixture.baseDate
    var failurePage: Int?
    init(_ container: ModelContainer) {
        precondition(!Thread.isMainThread)
        modelContainer = container
        let context = ModelContext(container); context.autosaveEnabled = false
        modelExecutor = DefaultSerialModelExecutor(modelContext:context)
    }
    static func make(_ container: ModelContainer) async -> V78DiskPageSession {
        await withCheckedContinuation { next in DispatchQueue.global(qos:.utility).async { next.resume(returning:V78DiskPageSession(container)) } }
    }
    func fail(_ page: Int?) { failurePage = page }
    func fetchSessions(after: Date?, accountID: String) async throws -> [SyncedRecord<TrainingSessionDTO>] { throw URLError(.unsupportedURL) }
    func fetchAngleTests(after: Date?, accountID: String) async throws -> [SyncedRecord<AngleTestDTO>] { throw URLError(.unsupportedURL) }
    func sessionPage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<TrainingSessionDTO> {
        precondition(!Thread.isMainThread)
        let offset = Int(cursor ?? "0") ?? 0, owner = OwnerKey.account(accountID)
        if offset / 200 == failurePage { throw URLError(.notConnectedToInternet) }
        if let after, after >= timestamp { return .init(items:[],nextCursor:nil) }
        var d = FetchDescriptor<TrainingSession>(predicate:#Predicate { $0.ownerKey == owner },sortBy:[SortDescriptor(\.date),SortDescriptor(\.id)])
        d.fetchOffset = offset; d.fetchLimit = 200
        let rows = try modelContext.fetch(d)
        return .init(items:rows.map { .init(payload:TrainingSessionDTO(from:$0),updatedAt:timestamp) },nextCursor:rows.count == 200 ? String(offset+200) : nil)
    }
    func anglePage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<AngleTestDTO> {
        precondition(!Thread.isMainThread)
        let offset = Int(cursor ?? "0") ?? 0, owner = OwnerKey.account(accountID)
        if let after, after >= timestamp { return .init(items:[],nextCursor:nil) }
        var d = FetchDescriptor<AngleTestResult>(predicate:#Predicate { $0.ownerKey == owner },sortBy:[SortDescriptor(\.date),SortDescriptor(\.id)])
        d.fetchOffset = offset; d.fetchLimit = 200
        let rows = try modelContext.fetch(d)
        return .init(items:rows.map { .init(payload:AngleTestDTO(from:$0),updatedAt:timestamp) },nextCursor:rows.count == 200 ? String(offset+200) : nil)
    }
    func dtoHashes() throws -> [String:String] {
        precondition(!Thread.isMainThread)
        var result: [String:String] = [:]
        // Transport has never carried DrillEntry/DrillSet UUIDs. Preserve their
        // explicit orderIndex/setNumber and all values; compare relation multisets.
        func canonical(_ value: Any) throws -> Any {
            if let dict = value as? [String:Any] {
                return try dict.mapValues(canonical)
            }
            if let array = value as? [Any] {
                let values = try array.map(canonical)
                return try values.sorted { try V78MixedReadAudit.digest($0) < V78MixedReadAudit.digest($1) }
            }
            return value
        }
        for offset in stride(from:0,to:Int.max,by:200) {
            var d = FetchDescriptor<TrainingSession>(sortBy:[SortDescriptor(\.id)]); d.fetchLimit=200; d.fetchOffset=offset
            let rows = try modelContext.fetch(d)
            for row in rows {
                let object = try JSONSerialization.jsonObject(with:JSONEncoder().encode(TrainingSessionDTO(from:row)))
                result["session/"+row.id.uuidString] = try V78MixedReadAudit.digest(canonical(object))
            }
            if rows.count < 200 { break }
        }
        for offset in stride(from:0,to:Int.max,by:200) {
            var d = FetchDescriptor<AngleTestResult>(sortBy:[SortDescriptor(\.id)]); d.fetchLimit=200; d.fetchOffset=offset
            let rows = try modelContext.fetch(d)
            for row in rows {
                let object = try JSONSerialization.jsonObject(with:JSONEncoder().encode(AngleTestDTO(from:row)))
                result["answer/"+row.id.uuidString] = try V78MixedReadAudit.digest(object)
            }
            if rows.count < 200 { break }
        }
        return result
    }
}

// Like TrainingReadStore, the ordinary actor supplies an off-main hop before
// calling the ModelActor. Core Data may execute its queue inline on a caller.
actor V78DiskPages: SyncRestoreBackend {
    private let reader: V78DiskPageSession
    private init(_ reader: V78DiskPageSession) { self.reader = reader }
    static func make(_ container: ModelContainer) async -> V78DiskPages {
        await V78DiskPages(V78DiskPageSession.make(container))
    }
    func fail(_ page: Int?) async { await reader.fail(page) }
    func fetchSessions(after: Date?, accountID: String) async throws -> [SyncedRecord<TrainingSessionDTO>] { throw URLError(.unsupportedURL) }
    func fetchAngleTests(after: Date?, accountID: String) async throws -> [SyncedRecord<AngleTestDTO>] { throw URLError(.unsupportedURL) }
    func sessionPage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<TrainingSessionDTO> {
        try await reader.sessionPage(after:after,cursor:cursor,accountID:accountID)
    }
    func anglePage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<AngleTestDTO> {
        try await reader.anglePage(after:after,cursor:cursor,accountID:accountID)
    }
    func dtoHashes() async throws -> [String:String] { try await reader.dtoHashes() }
}

enum V78RestoreAudit {
    @MainActor static func run(source: ModelContainer) async throws {
        let root = TabPerformanceFixture.root.appendingPathComponent("v78-restore",isDirectory:true)
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        let target = try ModelContainerFactory.makeContainer(at:root.appendingPathComponent("target.store"))
        let backend = await V78DiskPages.make(source)
        let service = SyncRestoreService.shared
        let oldBackend = service.backend, oldDefaults = service.defaults, oldLimits = service.limits, oldPersist = service.persist
        service.configure(context:target.mainContext); service.backend=backend
        service.defaults=UserDefaults(suiteName:"v78.restore."+TabPerformanceFixture.profile+String(TabPerformanceFixture.count))!
        defer {
            service.configure(context:source.mainContext); service.backend=oldBackend
            service.defaults=oldDefaults; service.limits=oldLimits; service.persist=oldPersist
        }
        let user = "v53-server-user"
        let countBefore = try target.mainContext.fetchCount(FetchDescriptor<TrainingSession>())
        let started = ProcessInfo.processInfo.systemUptime
        if countBefore == 0 && TabPerformanceFixture.count > 200 {
            await backend.fail(1)
            let failure = await service.restore(userId:user,mode:.full)
            try V78MixedReadAudit.require(failure.failedSessions && failure.insertedSessions == 200,"restoreLaterPageFailure")
            try V78MixedReadAudit.require(service.anchor(.sessions,userId:user) == nil,"restoreFailureNoAnchor")
            await backend.fail(nil)
        }
        let result = await service.restore(userId:user,mode:.full)
        try V78MixedReadAudit.require(!result.hasFailures,"restoreFullCompletion")
        let metrics = service.metrics
        let reader = await V78DiskPages.make(target)
        let expected = try await backend.dtoHashes(), actual = try await reader.dtoHashes()
        try V78MixedReadAudit.require(expected == actual,"restoreEveryTransportFieldAndPayload")
        let before = try V78MixedReadAudit.businessSnapshot(target)
        let generation = TrainingReadCommit.generation(in:target)
        let repeated = await service.restore(userId:user,mode:.full)
        try V78MixedReadAudit.require(!repeated.hasFailures && repeated.insertedSessions == 0 && repeated.insertedAngleTests == 0,"restoreRepeatedZeroSource")
        try V78MixedReadAudit.require(service.metrics.commits == 0 && TrainingReadCommit.generation(in:target) == generation,"restoreRepeatedZeroDerived")
        try V78MixedReadAudit.require(try V78MixedReadAudit.businessSnapshot(target) == before,"restoreRepeatedPreservesChildIDs")
        try await V78MixedReadAudit.run(target,outputRoot:root)
        let report: [String:Any] = ["passed":true,"countBefore":countBefore,"insertedSessions":result.insertedSessions,"insertedAngles":result.insertedAngleTests,"dtoRows":actual.count,
            "seconds":ProcessInfo.processInfo.systemUptime-started,"pages":metrics.pages,"batches":metrics.batches,"commits":metrics.commits,"queries":metrics.queries,"estimatedBytes":metrics.estimatedBytes,
            "maxBatchBytes":metrics.maxBatchBytes,"maxBatchRecords":metrics.maxBatchRecords,"maxBatchMS":metrics.maxBatchSeconds*1000,"repeatCommits":service.metrics.commits]
        try JSONSerialization.data(withJSONObject:report,options:[.prettyPrinted,.sortedKeys]).write(to:root.appendingPathComponent("restore-audit-"+UUID().uuidString+".json"),options:.atomic)
    }
}
