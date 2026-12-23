import XCTest
import SwiftData
@testable import CuePhys

@MainActor
final class PracticeReplayRetentionTests: XCTestCase {
    struct Fixture: Decodable { let kind: String; let payload: Data }
    func fixtures() throws -> [Fixture] {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "v78-replay-records", withExtension: "json"))
        return try JSONDecoder().decode([Fixture].self, from: Data(contentsOf: url))
    }
    func raw(_ fixture: Fixture) throws -> Data {
        if fixture.kind == "simulatedAccuracy" { return fixture.payload }
        return try (Data(fixture.payload.dropFirst(4)) as NSData).decompressed(using: .lzfse) as Data
    }
    func variant(_ fixture: Fixture, status: String) throws -> Data {
        var tree = try XCTUnwrap(JSONSerialization.jsonObject(with: raw(fixture)) as? [String: Any])
        tree["status"] = status
        return try JSONSerialization.data(withJSONObject: tree, options: [.sortedKeys])
    }
    func encoded(_ kind: String, _ raw: Data) throws -> Data {
        let d = JSONDecoder()
        switch kind {
        case "simulatedAccuracy": return try JSONEncoder().encode(d.decode(AccuracyPracticeRecord.self, from: raw))
        case "separationPractice": return try d.decode(SeparationPracticeRecord.self, from: raw).encodedPayload()
        case "twoBallPractice": return try d.decode(TwoBallPracticeRecord.self, from: raw).encodedPayload()
        case "threeBallPractice": return try d.decode(ThreeBallPracticeRecord.self, from: raw).encodedPayload()
        case "bankPractice": return try d.decode(BankPracticeRecord.self, from: raw).encodedPayload()
        case "kickPractice": return try d.decode(KickPracticeRecord.self, from: raw).encodedPayload()
        case "kBallPractice": return try d.decode(KBallPracticeRecord.self, from: raw).encodedPayload()
        case "defensePractice": return try d.decode(DefensePracticeRecord.self, from: raw).encodedPayload()
        default: return try d.decode(SpatialQuizRecord.self, from: raw).encodedPayload()
        }
    }
    func typedBaseline(_ kind: String, _ raw: Data) throws -> Data {
        let d = JSONDecoder(), e = JSONEncoder()
        switch kind {
        case "simulatedAccuracy": return try e.encode(d.decode(AccuracyPracticeRecord.self, from: raw))
        case "separationPractice": return try e.encode(d.decode(SeparationPracticeRecord.self, from: raw))
        case "twoBallPractice": return try e.encode(d.decode(TwoBallPracticeRecord.self, from: raw))
        case "threeBallPractice": return try e.encode(d.decode(ThreeBallPracticeRecord.self, from: raw))
        case "bankPractice": return try e.encode(d.decode(BankPracticeRecord.self, from: raw))
        case "kickPractice": return try e.encode(d.decode(KickPracticeRecord.self, from: raw))
        case "kBallPractice": return try e.encode(d.decode(KBallPracticeRecord.self, from: raw))
        case "defensePractice": return try e.encode(d.decode(DefensePracticeRecord.self, from: raw))
        default: return try e.encode(d.decode(SpatialQuizRecord.self, from: raw))
        }
    }
    // Independent field oracle: remove only playback buffers at exact, reviewed
    // paths, not every object named "trajectory" (questions include teaching data).
    func withoutReplay(_ tree: [String: Any], kind: String) -> NSDictionary {
        var result = tree
        func shot(_ value: [String: Any], spatial: Bool) -> [String: Any] {
            var copy = value
            for key in spatial ? ["paths", "sounds", "camera", "replayDiscarded"] :
                ["trajectory", "frames", "captures", "sounds", "replayDiscarded"] { copy.removeValue(forKey: key) }
            return copy
        }
        if kind == "separationPractice" {
            result["attempts"] = (result["attempts"] as? [[String: Any]])?.map { shot($0, spatial: false) }
            if let value = result["latestShot"] as? [String: Any] { result["latestShot"] = shot(value, spatial: false) }
        } else if var value = result["latestShot"] as? [String: Any], let physical = value["physical"] as? [String: Any] {
            value["physical"] = shot(physical, spatial: ["jumpPractice", "massePractice"].contains(kind)); result["latestShot"] = value
        }
        if var checkpoint = result["firstStageCheckpoint"] as? [String: Any] {
            if var value = checkpoint["shot"] as? [String: Any], let physical = value["physical"] as? [String: Any] {
                value["physical"] = shot(physical, spatial: false); checkpoint["shot"] = value
            }
            for key in ["initialPoses", "finalPoses", "viewBookmark", "shotBookmark"] { checkpoint.removeValue(forKey: key) }
            result["firstStageCheckpoint"] = checkpoint
        }
        for key in ["initialPoses", "finalPoses", "viewBookmark", "shotBookmark", "bookmark"] { result.removeValue(forKey: key) }
        return result as NSDictionary
    }
    func differences(_ a: Any?, _ b: Any?, path: String = "") -> [String] {
        if let a = a as? [String: Any], let b = b as? [String: Any] {
            return Set(a.keys).union(b.keys).sorted().flatMap { differences(a[$0], b[$0], path: path + "/" + $0) }
        }
        if let a = a as? [Any], let b = b as? [Any] {
            // These fields are declared Set or UUID-keyed Dictionary in the
            // production model. Compare membership/key association, not encoder order.
            if ["/seenContentIDs", "/observations"].contains(path) {
                return differences((a as? [String])?.sorted(), (b as? [String])?.sorted(), path: path + "/sorted")
            }
            if path == "/consumed" || path == "/currentQuestionScores/values" {
                func keyed(_ list: [Any]) -> [String: Any] {
                    var result: [String: Any] = [:]
                    for i in stride(from: 0, to: list.count - 1, by: 2) { result[String(describing: list[i])] = list[i+1] }
                    return result
                }
                guard a.count % 2 == 0, b.count % 2 == 0 else { return [path + ": invalid dictionary"] }
                return differences(keyed(a), keyed(b), path: path + "/keyed")
            }
            guard a.count == b.count else { return [path + ": count \(a.count) != \(b.count)"] }
            return a.indices.flatMap { differences(a[$0], b[$0], path: path + "/" + String($0)) }
        }
        if a == nil && b == nil { return [] }
        if let a = a as? NSObject, let b = b as? NSObject, a == b { return [] }
        return [path + ": \(String(describing: a)) != \(String(describing: b))"]
    }
    func testAllTenKindsKeepEveryNonReplayFieldAndReleaseOnlyCompletedPlayback() throws {
        let fixtures = try fixtures(); XCTAssertEqual(fixtures.count, 10)
        for fixture in fixtures {
            for status in ["active", "completed", "ended"] {
                let before = try typedBaseline(fixture.kind, variant(fixture, status: status))
                let payload = try encoded(fixture.kind, before)
                let after = try raw(.init(kind: fixture.kind, payload: payload))
                let a = try XCTUnwrap(JSONSerialization.jsonObject(with: before) as? [String: Any])
                let b = try XCTUnwrap(JSONSerialization.jsonObject(with: after) as? [String: Any])
                XCTAssertEqual(differences(withoutReplay(a, kind: fixture.kind), withoutReplay(b, kind: fixture.kind)).prefix(12).map { $0 }, [], fixture.kind + status)
                if status == "active" {
                    XCTAssertEqual(Array(differences(a["latestShot"], b["latestShot"]).prefix(12)), [], fixture.kind)
                    XCTAssertEqual(Array(differences(a["firstStageCheckpoint"], b["firstStageCheckpoint"]).prefix(12)), [], fixture.kind)
                } else if fixture.kind != "simulatedAccuracy" {
                    XCTAssertLessThan(after.count, before.count, fixture.kind)
                }
                let twice = try raw(.init(kind: fixture.kind, payload: encoded(fixture.kind, after)))
                XCTAssertEqual(Array(differences(try JSONSerialization.jsonObject(with: twice), b).prefix(12)), [], "idempotent " + fixture.kind)
            }
        }
    }
    func testActualRepositoriesSaveCompactHistoryAndRebuildIdenticalSummaries() async throws {
        let suite = "v78-replay-repository-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults)
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // Core Data may retain SQLite handles beyond this method on iOS 17.
        // Keep the owned test store for post-process evidence/lifecycle cleanup;
        // unlinking it here can invalidate live WAL/SHM file descriptors.
        print("V78_DISK_STORE", directory.appendingPathComponent("store").path)
        let schema = ModelContainerFactory.currentSchema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: directory.appendingPathComponent("store")))
        let context = ModelContext(container); context.autosaveEnabled = false
        for fixture in try fixtures() {
            var tree = try XCTUnwrap(JSONSerialization.jsonObject(with: variant(fixture, status: "ended")) as? [String: Any])
            tree["ownerKey"] = owner.ownerKey
            let legacyInput = try JSONSerialization.data(withJSONObject: tree)
            let input: Data
            if fixture.kind == "simulatedAccuracy" {
                // A fresh store has no existing row to supply the pre-timer record's duration.
                // Use the new-record default for the write only, never elapsed wall time.
                XCTAssertNil(tree["activeSeconds"])
                XCTAssertNil(tree["legacyDurationMinutes"])
                tree["activeSeconds"] = 0
                input = try JSONSerialization.data(withJSONObject: tree)
            } else {
                input = legacyInput
            }
            let d = JSONDecoder()
            try await TrainingWriteAdmission.perform(in: container) {
                switch fixture.kind {
                case "simulatedAccuracy": try LocalAccuracyPracticeRepository(context: context, owner: owner, enqueue: { _,_ in }).save(d.decode(AccuracyPracticeRecord.self, from: input))
                case "separationPractice": try LocalSeparationPracticeRepository(context: context, owner: owner, enqueue: { _,_ in }).save(d.decode(SeparationPracticeRecord.self, from: input))
                case "twoBallPractice": try LocalTwoBallPracticeRepository(context: context, owner: owner, enqueue: { _,_ in }).save(d.decode(TwoBallPracticeRecord.self, from: input))
                case "threeBallPractice": try LocalThreeBallPracticeRepository(context: context, owner: owner, enqueue: { _,_ in }).save(d.decode(ThreeBallPracticeRecord.self, from: input))
                case "bankPractice": try LocalBankPracticeRepository(context: context, owner: owner, enqueue: { _,_ in }).save(d.decode(BankPracticeRecord.self, from: input))
                case "kickPractice": try LocalKickPracticeRepository(context: context, owner: owner, enqueue: { _,_ in }).save(d.decode(KickPracticeRecord.self, from: input))
                case "kBallPractice": try LocalKBallPracticeRepository(context: context, owner: owner, enqueue: { _,_ in }).save(d.decode(KBallPracticeRecord.self, from: input))
                case "defensePractice": try LocalDefensePracticeRepository(context: context, owner: owner, enqueue: { _,_ in }).save(d.decode(DefensePracticeRecord.self, from: input))
                default: try LocalSpatialQuizRepository(context: context, owner: owner, enqueue: { _,_ in }).save(d.decode(SpatialQuizRecord.self, from: input))
                }
            }
            let fresh = ModelContext(container); fresh.autosaveEnabled = false
            let kind = fixture.kind
            let row = try XCTUnwrap(fresh.fetch(FetchDescriptor<TrainingSession>(predicate: #Predicate { $0.kind == kind })).first)
            let payload = try XCTUnwrap(row.sourcePayloadSnapshot)
            if kind == "simulatedAccuracy" {
                XCTAssertEqual(try d.decode(AccuracyPracticeRecord.self, from: payload).activeSeconds, 0)
                XCTAssertEqual(row.totalDurationMinutes, 0)
            }
            let revision = UUID()
            let after = TrainingSummaryBuilder.build(.init(session: row, revision: revision))
            #if DEBUG
            let stored = try XCTUnwrap(fresh.fetch(FetchDescriptor<TrainingReadRecord>()).first {
                $0.sourceEntity == "TrainingSession" && $0.sourceID == row.id && $0.ownerKey == row.ownerKey
            })
            let storedBytes = try XCTUnwrap(stored.summary, kind)
            let cached = try JSONDecoder().decode(TrainingRecordSummary.self, from: storedBytes)
            let detail = try XCTUnwrap(cached.simulation, kind)
            XCTAssertNotNil(detail.facts, kind)
            XCTAssertEqual(cached.simulation, after.simulation, kind)
            XCTAssertEqual(detail.displayedDetail(kind: kind, language: .simplified), detail.detail)
            for locale in [CueLanguage.traditional, .english] {
                XCTAssertNotEqual(detail.displayedDetail(kind: kind, language: locale), detail.detail, kind)
            }
            XCTAssertEqual(stored.summary, storedBytes)
            #endif
            let legacy = fixture.kind == "simulatedAccuracy" ? legacyInput : fixture.payload.prefix(4) + (try (legacyInput as NSData).compressed(using: .lzfse) as Data)
            row.sourcePayloadSnapshot = legacy // Detached oracle context, never saved.
            let before = TrainingSummaryBuilder.build(.init(session: row, revision: revision))
            XCTAssertEqual(before.state, .recorded, kind)
            XCTAssertEqual(after, before, kind)
            XCTAssertEqual(Array(differences(withoutReplay(try XCTUnwrap(JSONSerialization.jsonObject(with: typedBaseline(kind, input)) as? [String: Any]), kind: kind),
                withoutReplay(try XCTUnwrap(JSONSerialization.jsonObject(with: raw(.init(kind: kind, payload: payload))) as? [String: Any]), kind: kind)).prefix(12)), [], kind)
        }
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 10)
    }

    func testThreeBallActiveCheckpointRemainsReplayableAndArchivedFactsRemainExact() throws {
        let fixture = try XCTUnwrap(fixtures().first { $0.kind == "threeBallPractice" })
        var record = try JSONDecoder().decode(ThreeBallPracticeRecord.self, from: variant(fixture, status: "active"))
        let shot = try XCTUnwrap(record.latestShot)
        record.firstStageCheckpoint = .init(question: try XCTUnwrap(record.current), shot: shot,
            initialPoses: ["cueBall": [0,0,0,1]], finalPoses: ["cueBall": [0,0,0,1]], viewBookmark: nil, shotBookmark: nil)
        let active = try ThreeBallPracticeRecord.decodePayload(record.encodedPayload())
        XCTAssertFalse(try XCTUnwrap(active.firstStageCheckpoint).shot.physical.frames.isEmpty)
        XCTAssertEqual(active.firstStageCheckpoint?.shot.id, shot.id)
        record.status = .ended
        let archived = try ThreeBallPracticeRecord.decodePayload(record.encodedPayload())
        XCTAssertTrue(try XCTUnwrap(archived.firstStageCheckpoint).shot.physical.frames.isEmpty)
        XCTAssertEqual(archived.firstStageCheckpoint?.shot.freeScore, shot.freeScore)
        XCTAssertEqual(archived.historyDetail, record.historyDetail)
        XCTAssertFalse(try XCTUnwrap(record.firstStageCheckpoint).shot.physical.frames.isEmpty)
    }

    func testSpatialHistoryRemainsValidButCannotMasqueradeAsResumablePlayback() throws {
        for fixture in try fixtures() where ["jumpPractice", "massePractice"].contains(fixture.kind) {
            let live = try JSONDecoder().decode(SpatialQuizRecord.self, from: variant(fixture, status: "ended"))
            let before = try JSONEncoder().encode(live)
            let archived = try SpatialQuizRecord.decodePayload(live.encodedPayload())
            XCTAssertTrue(archived.valid)
            XCTAssertTrue(archived.isCurrentCompatible)
            XCTAssertEqual(archived.historyDetail, live.historyDetail)
            XCTAssertEqual(archived.totalCount, live.totalCount)
            XCTAssertEqual(archived.successCount, live.successCount)
            XCTAssertFalse(try XCTUnwrap(live.latestShot).physical.paths.isEmpty)
            XCTAssertTrue(try XCTUnwrap(archived.latestShot).physical.paths.isEmpty)
            XCTAssertEqual(try JSONEncoder.sorted.encode(live), try JSONEncoder.sorted.encode(JSONDecoder().decode(SpatialQuizRecord.self, from: before)))
            var invalidResume = archived; invalidResume.status = .active
            XCTAssertFalse(invalidResume.valid)
            XCTAssertThrowsError(try invalidResume.encodedPayload())
        }
    }
    func testSeparationKeepsCurrentFirstComparisonAndPastScores() throws {
        let fixture = try XCTUnwrap(fixtures().first { $0.kind == "separationPractice" })
        var live = try JSONDecoder().decode(SeparationPracticeRecord.self, from: variant(fixture, status: "active"))
        let first = try XCTUnwrap(live.currentAttempt)
        XCTAssertFalse(first.frames.isEmpty)
        let current = live.retainingRequiredReplays
        XCTAssertEqual(current.currentAttempt?.frames.count, first.frames.count)
        // Switch to another actual question while retaining the previous ledger.
        let next = try SeparationQuestionGenerator.prepare(.init(), seed: 47)
        live.questions.append(next.question); live.cursor = live.questions.count - 1; live.latestShot = nil
        let saved = try SeparationPracticeRecord.decodePayload(live.encodedPayload())
        XCTAssertTrue(saved.attempts.allSatisfy { $0.frames.isEmpty && $0.replayDiscarded == true })
        XCTAssertEqual(saved.totalScoreSum, live.totalScoreSum)
        XCTAssertEqual(saved.totalScoredCount, live.totalScoredCount)
        XCTAssertEqual(saved.historyDetail, live.historyDetail)
        XCTAssertFalse(live.attempts[0].frames.isEmpty)
    }
}

private extension JSONEncoder {
    static var sorted: JSONEncoder { let value = JSONEncoder(); value.outputFormatting = .sortedKeys; return value }
}
