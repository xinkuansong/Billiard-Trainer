// Isolated diagnostic workload. Never included in the production app.
import Foundation
import SwiftData
import Observation

enum V78WriteTiming {
    private static let lock = NSLock()
    private static var enabled = false
    private static var mainBodies: [Double] = []
    static func start() { lock.lock(); enabled = true; mainBodies = []; lock.unlock() }
    static func stop() -> [Double] {
        lock.lock(); defer { lock.unlock() }; enabled = false; return mainBodies
    }
    static func body<T>(_ work: () throws -> T) rethrows -> T {
        let start = ProcessInfo.processInfo.systemUptime, main = Thread.isMainThread
        defer {
            if main {
                let milliseconds = (ProcessInfo.processInfo.systemUptime - start) * 1000
                lock.lock(); if enabled { mainBodies.append(milliseconds) }; lock.unlock()
            }
        }
        return try work()
    }
}

@Observable @MainActor final class V78ContinuousAudit {
    static let shared = V78ContinuousAudit()
    var phase = "preflight"
    private struct LocalExpected {
        let id: UUID
        let minutes: Int
        let made: Int
        let deleted: Bool
    }

    func run(_ container: ModelContainer) async throws {
        let root = TabPerformanceFixture.root
        let database = root.appendingPathComponent("default.store")
        let remoteURL = root.appendingPathComponent("remote/default.store")
        let restoring = ProcessInfo.processInfo.environment["V78_LIVE_RESTORE"] == "1"
        let remote = try ModelContainerFactory.makeContainer(at: remoteURL)
        let backend = await V78DiskPages.make(remote)
        let service = SyncRestoreService.shared
        let oldBackend = service.backend, oldDefaults = service.defaults
        service.backend = backend
        service.defaults = UserDefaults(suiteName: "v78.live." + TabPerformanceFixture.profile)!
        defer { service.backend = oldBackend; service.defaults = oldDefaults }
        // Preflight and final audits are outside the timed operation window and
        // use SQLite on a detached executor, without faulting the main context.
        let before = try await Task.detached {
            try V78SQLiteAudit.snapshot(database, perRow: true)
        }.value
        try V78MixedReadAudit.require(before.count > 100_000, "liveRequiresFrozenLargeDataset")
        let repo = LocalTrainingSessionRepository(context: container.mainContext)
        let started = ProcessInfo.processInfo.systemUptime
        let duration: Double = 600
        V78WriteTiming.start()
        phase = "running"
        let restoreTask = Task { @MainActor in
            var rounds: [[String: Int]] = []
            if restoring {
                repeat {
                    let result = await service.restore(userId: "v53-server-user", mode: .full,
                        expectedOwnerContext: .shared)
                    try V78MixedReadAudit.require(!result.hasFailures, "liveRestoreCompletion")
                    let metrics = service.metrics
                    rounds.append(["insertedSessions": result.insertedSessions, "insertedAnswers": result.insertedAngleTests,
                        "pages": metrics.pages, "batches": metrics.batches, "commits": metrics.commits])
                    await Task.yield()
                } while ProcessInfo.processInfo.systemUptime - started < duration
            }
            return rounds
        }
        var expected: [LocalExpected] = [], saveMS: [Double] = [], memory: [[String: UInt64]] = []
        do {
            repeat {
                let index = expected.count
                var begin = ProcessInfo.processInfo.systemUptime
                let session = try await repo.create(ballType: "pool")
                saveMS.append((ProcessInfo.processInfo.systemUptime - begin) * 1000)
                session.note = "v78-live-" + String(index)
                session.totalDurationMinutes = index % 30 + 1
                let entry = DrillEntry(drillId: "v78-live-drill", drillNameZh: "测试训练")
                let set = DrillSet(setNumber: 1, targetBalls: 10)
                set.madeBalls = index % 11
                container.mainContext.insert(entry); container.mainContext.insert(set)
                entry.session = session; session.drillEntries = [entry]
                set.entry = entry; entry.sets = [set]
                // This is a real unsaved foreground draft while a backend batch
                // may commit; the repository's subsequent update owns its admission.
                await Task.yield()
                begin = ProcessInfo.processInfo.systemUptime
                try await repo.update(session)
                saveMS.append((ProcessInfo.processInfo.systemUptime - begin) * 1000)
                let remove = index % 5 == 4
                let value = LocalExpected(id: session.id, minutes: session.totalDurationMinutes,
                    made: set.madeBalls, deleted: remove)
                if remove {
                    begin = ProcessInfo.processInfo.systemUptime
                    try await repo.delete(session)
                    saveMS.append((ProcessInfo.processInfo.systemUptime - begin) * 1000)
                }
                expected.append(value)
                if index % 10 == 0 { memory.append(V78QueryProbe.memory) }
                try await Task.sleep(for: .seconds(4))
            } while ProcessInfo.processInfo.systemUptime - started < duration
        } catch {
            restoreTask.cancel(); service.cancelActiveRestores()
            _ = try? await restoreTask.value
            _ = V78WriteTiming.stop(); throw error
        }
        let rounds = try await restoreTask.value
        let elapsed = ProcessInfo.processInfo.systemUptime - started
        let bodies = V78WriteTiming.stop()
        phase = "verifying"
        let after = try await Task.detached {
            try V78SQLiteAudit.snapshot(database, perRow: true)
        }.value
        try V78MixedReadAudit.require(before.allSatisfy { after[$0.key] == $0.value }, "liveEveryExistingBusinessFieldUnchanged")
        let c = ModelContext(container); c.autosaveEnabled = false
        let ids = expected.map(\.id), owner = TabPerformanceFixture.owner
        let rows = try c.fetch(FetchDescriptor<TrainingSession>(predicate: #Predicate {
            $0.ownerKey == owner && ids.contains($0.id)
        }))
        let byID = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0) })
        for item in expected {
            if item.deleted { try V78MixedReadAudit.require(byID[item.id] == nil, "liveDeletionNotResurrected"); continue }
            guard let row = byID[item.id] else { throw NSError(domain: "V78.liveMissingLocal", code: 1) }
            try V78MixedReadAudit.require(row.totalDurationMinutes == item.minutes && row.drillEntries.count == 1,
                                         "liveLocalSessionFields")
            let sets = row.drillEntries[0].sets
            try V78MixedReadAudit.require(sets.count == 1 && sets[0].targetBalls == 10 && sets[0].madeBalls == item.made,
                                         "liveLocalScoreAndRelations")
        }
        try V78MixedReadAudit.require(rows.count == expected.filter { !$0.deleted }.count, "liveLocalMembership")
        let report: [String: Any] = ["seconds": elapsed, "restore": restoring, "restoreRounds": rounds,
            "localOperations": expected.count, "localSurvivors": rows.count,
            "mainSynchronousWriteMS": bodies, "repositorySaveWallMS": saveMS, "memory": memory,
            "originalBusinessRowsChecked": before.count, "passed": true,
            "scope": "actual UI tab switches plus real repository create/update/delete; not automated 3D shots or presentation-latency measurement"]
        try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
            .write(to: root.appendingPathComponent("v78-continuous.json"), options: .atomic)
        phase = "passed"
    }
}
