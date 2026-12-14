import XCTest
@testable import CuePhys

@MainActor
final class CustomFormationSyncTests: XCTestCase {
    var directory: URL!
    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try FileManager.default.removeItem(at: directory) }
    func store(_ owner: String = "account:a") -> CustomFormationRepository { .init(ownerKey: owner, directory: directory) }
    func template(_ name: String = "两颗球") -> CustomFormationTemplate {
        let keys = [PositionPlayBall.instanceKey(number: 1), PositionPlayBall.instanceKey(number: 2)]
        let a = FormationVertex(x: -0.5, z: 0), b = FormationVertex(x: 0.5, z: 0)
        return .init(name: name, ballKeys: keys, board: .init(onTable: ["cueBall": .init(x: 0.2, y: 0.4), keys[0]: .init(x: 0.3, y: 0.25), keys[1]: .init(x: 0.7, y: 0.25)]),
                     drawing: .init(vertices: [a,b], lines: [.init(start: a.id, end: b.id, balls: keys)]))
    }
    func record(_ t: CustomFormationTemplate, revision: Int = 1, deleted: Bool = false) -> FormationRemoteRecord {
        .init(clientId: t.id, revision: revision, deleted: deleted, schemaVersion: 1, template: deleted ? nil : t, modifiedAt: Date())
    }
    func testV1MigrationBacksUpAndPreservesIdentityAndDrawing() throws {
        let t = template(), repository = store()
        struct Legacy: Encodable { let version = 1; let templates: [CustomFormationTemplate]; let selectedID: UUID }
        let bytes = try JSONEncoder().encode(Legacy(templates: [t], selectedID: t.id))
        try bytes.write(to: repository.url)
        let a = try repository.load()
        XCTAssertEqual(a.version, 2); XCTAssertEqual(a.pendingCount, 1)
        XCTAssertTrue(try XCTUnwrap(a.templates.first).sameContent(as: t))
        XCTAssertEqual(try Data(contentsOf: repository.url.appendingPathExtension("v1-backup")), bytes)
        XCTAssertEqual(try repository.load().meta(t.id).generation, 1)
    }
    func testTwoLibraryInstancesDoNotOverwriteEachOther() throws {
        let a = CustomFormationLibrary(ownerKey: "account:a", directory: directory)
        let b = CustomFormationLibrary(ownerKey: "account:a", directory: directory)
        XCTAssertTrue(a.save(template("A"))); XCTAssertTrue(b.save(template("B")))
        XCTAssertEqual(try store().load().templates.count, 2)
    }
    func testNewEditDuringUploadKeepsPendingGenerationAndImmutableRetry() throws {
        let t = template(), r = store(); try r.put(t)
        let op = try XCTUnwrap(r.nextOperation(t.id))
        var newer = t; newer.name = "新修改"; try r.put(newer, basedOn: t)
        let retry = try XCTUnwrap(store().nextOperation(t.id))
        XCTAssertEqual(retry.operationId, op.operationId); XCTAssertEqual(retry.template?.name, t.name)
        try r.acknowledge(op, record: record(t), conflict: false)
        let state = try r.load(); XCTAssertEqual(state.templates.first?.name, newer.name); XCTAssertTrue(state.meta(t.id).dirty)
        let next = try XCTUnwrap(r.nextOperation(t.id)); XCTAssertEqual(next.baseRevision, 1); XCTAssertEqual(next.template?.name, newer.name)
    }
    func testDeleteDuringUnknownCreateReceiptSurvivesRestart() throws {
        let t = template(), r = store(); try r.put(t)
        let op = try XCTUnwrap(r.nextOperation(t.id)); try r.remove(t.id)
        XCTAssertEqual(try store().nextOperation(t.id)?.operationId, op.operationId)
        try r.acknowledge(op, record: record(t), conflict: false)
        XCTAssertTrue(try r.load().templates.isEmpty)
        let deletion = try XCTUnwrap(r.nextOperation(t.id)); XCTAssertTrue(deletion.deleted); XCTAssertEqual(deletion.baseRevision, 1)
        try r.acknowledge(deletion, record: record(t, revision: 2, deleted: true), conflict: false)
        try r.apply([record(t), record(t, revision: 2, deleted: true)], cursor: 2)
        XCTAssertTrue(try r.load().templates.isEmpty); XCTAssertEqual(try r.load().pendingCount, 0)
    }
    func testConflictPreservesOneCopyAndRetryDoesNotDuplicate() throws {
        let t = template(), r = store(); try r.apply([record(t)], cursor: 1)
        var local = t; local.name = "本机"; try r.put(local, basedOn: t)
        let op = try XCTUnwrap(r.nextOperation(t.id))
        var remote = t; remote.name = "另一台"; let response = record(remote, revision: 2)
        try r.acknowledge(op, record: response, conflict: true)
        try r.acknowledge(op, record: response, conflict: true)
        let a = try r.load(); XCTAssertEqual(a.templates.count, 2)
        XCTAssertEqual(a.templates.first { $0.id == t.id }?.name, "另一台")
        let copy = try XCTUnwrap(a.templates.first { $0.id != t.id })
        XCTAssertEqual(copy.name, "本机 冲突副本"); XCTAssertEqual(copy.ballKeys, t.ballKeys); XCTAssertEqual(copy.drawing, t.drawing)
        XCTAssertEqual(a.pendingCount, 1)
    }
    func testRemoteDeleteWithEditsCreatesCopyAndOldIDStaysDeleted() throws {
        let t = template(), r = store(); try r.apply([record(t)], cursor: 1)
        var local = t; local.name = "离线编辑"; try r.put(local, basedOn: t)
        let op = try XCTUnwrap(r.nextOperation(t.id))
        try r.acknowledge(op, record: record(t, revision: 2, deleted: true), conflict: true)
        let a = try r.load(); XCTAssertTrue(a.meta(t.id).deleted)
        XCTAssertEqual(a.templates.count, 1); XCTAssertNotEqual(a.templates.first?.id, t.id)
    }
    func testStaleDeleteRestoresRemoteUpdateForExplicitDecision() throws {
        let t = template(), r = store(); try r.apply([record(t)], cursor: 1); try r.remove(t.id)
        let op = try XCTUnwrap(r.nextOperation(t.id))
        var remote = t; remote.name = "另一台的新名字"
        try r.acknowledge(op, record: record(remote, revision: 2), conflict: true)
        let a = try r.load(); XCTAssertEqual(a.templates.first?.name, remote.name); XCTAssertEqual(a.pendingCount, 0); XCTAssertNotNil(a.notice)
    }
    func testOpenEditorDoesNotOverwriteBackgroundUpdate() throws {
        let t = template(), r = store(); try r.apply([record(t)], cursor: 1)
        var remote = t; remote.name = "远端"; try r.apply([record(remote, revision: 2)], cursor: 2)
        var edited = t; edited.name = "编辑中"
        try r.put(edited, basedOn: t)
        XCTAssertEqual(try r.load().templates.count, 2)
    }
    func testInvalidPageDoesNotAdvanceCursorOrPartiallyApply() throws {
        let r = store(), t = template()
        var invalid = template(); invalid.name = ""
        XCTAssertThrowsError(try r.apply([record(t), record(invalid)], cursor: 2))
        XCTAssertEqual(try r.load().cursor, 0); XCTAssertTrue(try r.load().templates.isEmpty)
    }
    func testGuestTransferIsIdempotentAndKeepsConflictingAccountContent() throws {
        let t = template(), source = store("guest:g"), dest = store()
        try source.put(t); var other = t; other.name = "账号原有"; try dest.put(other)
        try CustomFormationRepository.transfer(from: source, to: dest)
        XCTAssertTrue(try source.load().templates.isEmpty); XCTAssertEqual(try dest.load().templates.count, 2)
        // Simulate interruption after destination commit but before source cleanup.
        try source.put(t); try CustomFormationRepository.transfer(from: source, to: dest)
        XCTAssertEqual(try dest.load().templates.count, 2)
    }
    func testInterruptedGuestTransferKeepsLaterGuestEdit() throws {
        let t = template(), source = store("guest:g"), dest = store()
        try source.put(t); try CustomFormationRepository.transfer(from: source, to: dest)
        var newer = t; newer.name = "中断后的修改"; try source.put(newer)
        try CustomFormationRepository.transfer(from: source, to: dest)
        XCTAssertEqual(try dest.load().templates.count, 2)
        XCTAssertTrue(try dest.load().templates.contains { $0.name.hasPrefix(newer.name) })
    }
    func testMissingSyncMetadataCannotSilentlyLoseAnUpload() throws {
        let t = template(), r = store(); try r.put(t)
        XCTAssertThrowsError(try r.transaction { $0.metadata = [:] })
        XCTAssertEqual(try r.load().pendingCount, 1)
    }
    func testWriteFailurePreservesOriginalArchive() throws {
        let t = template(), r = store(); try r.put(t)
        let before = try Data(contentsOf: r.url)
        XCTAssertThrowsError(try r.transaction { a in a.templates[0].name = "" })
        XCTAssertEqual(try Data(contentsOf: r.url), before)
    }
    func testConsentOrOwnerChangeDuringResponseDoesNotAcknowledge() async throws {
        let t = template(), r = store(); try r.put(t)
        let backend = FormationBackendStub(record: record(t)); var allowed = true
        backend.onMutation = { allowed = false }
        _ = await CustomFormationSyncService(backend: backend).sync(userID: "a", repository: r, shouldContinue: { allowed })
        XCTAssertEqual(backend.pullCount, 0); XCTAssertTrue(try r.load().meta(t.id).dirty); XCTAssertNotNil(try r.load().meta(t.id).pending)
    }
    func testNetworkFailureRetainsOperationAndRetryAcknowledgesIt() async throws {
        let t = template(), r = store(); try r.put(t)
        let backend = FormationBackendStub(record: record(t)); backend.failMutation = true
        let service = CustomFormationSyncService(backend: backend)
        let failed = await service.sync(userID: "a", repository: r, shouldContinue: { true })
        XCTAssertTrue(failed.failed)
        let operation = try XCTUnwrap(r.load().meta(t.id).pending)
        XCTAssertNotNil(try r.load().syncError)
        backend.failMutation = false
        let retried = await service.sync(userID: "a", repository: r, shouldContinue: { true })
        XCTAssertFalse(retried.failed); XCTAssertEqual(backend.lastOperationID, operation.operationId)
        XCTAssertEqual(try r.load().pendingCount, 0); XCTAssertNil(try r.load().syncError)
    }
    func testLegacyOversizeDoesNotBlockOtherTemplatesUpload() async throws {
        let t = template(), r = store(); var legacy = template("旧超限模板")
        while legacy.ballKeys.count < 26 {
            let key = PositionPlayBall.instanceKey(number: 1)
            legacy.ballKeys.append(key); legacy.board.onTable[key] = .init(x: 0.5, y: 0.25)
        }
        try r.save(.init(templates: [legacy, t]))
        let backend = FormationBackendStub(record: record(t))
        let result = await CustomFormationSyncService(backend: backend).sync(userID: "a", repository: r, shouldContinue: { true })
        XCTAssertTrue(result.failed); XCTAssertEqual(backend.mutationCount, 1)
        XCTAssertEqual(try r.load().templates.first { $0.id == legacy.id }?.ballKeys.count, 26)
        XCTAssertFalse(try r.load().meta(t.id).dirty); XCTAssertTrue(try r.load().meta(legacy.id).dirty)
    }
    func testDisabledSyncMakesNoNetworkCalls() async throws {
        let t = template(), r = store(); try r.put(t)
        let backend = FormationBackendStub(record: record(t))
        _ = await CustomFormationSyncService(backend: backend).sync(userID: "a", repository: r, shouldContinue: { false })
        XCTAssertEqual(backend.mutationCount, 0); XCTAssertEqual(backend.pullCount, 0)
    }
}
@MainActor
private final class FormationBackendStub: CustomFormationSyncBackend {
    let record: FormationRemoteRecord
    var onMutation: (() -> Void)?
    var failMutation = false
    var lastOperationID: UUID?
    var mutationCount = 0
    var pullCount = 0
    init(record: FormationRemoteRecord) { self.record = record }
    func mutate(_ operation: FormationMutation, userID: String) async throws -> FormationMutationResponse {
        mutationCount += 1; lastOperationID = operation.operationId; onMutation?()
        if failMutation { throw URLError(.notConnectedToInternet) }
        return .init(conflict: false, record: record)
    }
    func changes(after: Int, through: Int?, userID: String) async throws -> FormationChangePage {
        pullCount += 1; return .init(records: [], next: after, through: after, hasMore: false)
    }
}


#if DEBUG
@MainActor
extension CustomFormationSyncTests {
    private var membershipEvents: [String] {
        ["load", "read", "save", "write", "backupWrite", "validate", "idInput", "linearComparison", "setQuery", "notify"]
    }
    private func membershipCounts(_ namespace: String) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: membershipEvents.map {
            ($0, PerformanceProfiler.callCount(for: namespace + "." + $0))
        })
    }
    private func attachMembershipEvidence(_ name: String, _ value: [String: Any]) throws {
        let data = try JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys])
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
    private func archiveValue(_ archive: CustomFormationRepository.Archive) throws -> NSDictionary {
        try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(archive)) as? NSDictionary)
    }
    private func probedRepository(_ name: String, linear: Bool, probe: String) -> CustomFormationRepository {
        var repository = store("test:d5:" + name)
        repository.validationProbeNamespace = probe
        repository.useLinearMembershipForTesting = linear
        return repository
    }

    func testMembershipWorkCountsAndPersistenceAreEquivalentAtScale() throws {
        var evidence: [[String: Any]] = []
        for (templateCount, metadataCount) in [(0, 0), (0, 5), (1, 1), (100, 150)] {
            let templates = (0..<templateCount).map { template("模板\($0)") }
            var archive = CustomFormationRepository.Archive(templates: templates, selectedID: templates.first?.id)
            for _ in templateCount..<metadataCount {
                archive.metadata[UUID().uuidString] = .init(revision: 2, generation: 3, acknowledged: 3, deleted: true)
            }
            if let first = templates.first {
                archive.metadata[first.id.uuidString]?.pending = FormationMutation(clientId: first.id,
                    generation: 1, baseRevision: 0, template: first)
                archive.transfers["guest-receipt"] = first.id
            }
            archive.cursor = 17; archive.notice = "保留提示"; archive.syncError = "保留错误"
            var results: [NSDictionary] = []; var totals: [[String: Int]] = []
            for linear in [true, false] {
                let probe = "D5.scale." + UUID().uuidString
                let repository = probedRepository(UUID().uuidString, linear: linear, probe: probe)
                var phases: [[String: Any]] = []
                var previous = membershipCounts(probe)
                func capture(_ phase: String) {
                    let current = membershipCounts(probe)
                    let delta = Dictionary(uniqueKeysWithValues: membershipEvents.map { ($0, current[$0, default: 0] - previous[$0, default: 0]) })
                    phases.append(["phase": phase, "delta": delta, "cumulative": current]); previous = current
                }
                try repository.save(archive); capture("save")
                let loaded = try repository.load(); capture("load")
                XCTAssertEqual(try archiveValue(loaded), try archiveValue(archive))
                let unchanged = try repository.transaction { _ in }; capture("no_change_transaction_still_saves_and_notifies")
                results.append(try archiveValue(unchanged))
                let counts = membershipCounts(probe); totals.append(counts)
                XCTAssertEqual(counts["validate"], 4)
                XCTAssertEqual(counts["load"], 2); XCTAssertEqual(counts["read"], 2)
                XCTAssertEqual(counts["save"], 2); XCTAssertEqual(counts["write"], 2)
                XCTAssertEqual(counts["notify"], 1); XCTAssertEqual(counts["backupWrite"], 0)
                XCTAssertEqual(counts["idInput"], 4 * templateCount)
                let comparisons = templateCount * (templateCount + 1) / 2 + (metadataCount - templateCount) * templateCount
                XCTAssertEqual(counts["linearComparison"], linear ? comparisons * 4 : 0)
                XCTAssertEqual(counts["setQuery"], linear ? 0 : metadataCount * 4)
                evidence.append(["templates": templateCount, "metadata": metadataCount,
                    "membership": linear ? "original_linear" : "reused_set", "phases": phases,
                    "units": "actual calls/comparisons/queries; not milliseconds"])
            }
            XCTAssertEqual(results[0], results[1])
            for event in membershipEvents where !["linearComparison", "setQuery"].contains(event) {
                XCTAssertEqual(totals[0][event], totals[1][event], event)
            }
            let changed = results[1].mutableCopy() as! NSMutableDictionary
            changed["cursor"] = -1
            XCTAssertNotEqual(results[0], changed, "negative control includes metadata/cursor, not just template count")
        }
        try attachMembershipEvidence("D5-membership-scale-observed-counts", ["cases": evidence])
    }

    func testValidatorErrorsMatchLinearReferenceAndPreserveOriginalBytes() throws {
        let original = template(); let key = original.id.uuidString
        let base = CustomFormationRepository.Archive(templates: [original], selectedID: original.id)
        typealias Archive = CustomFormationRepository.Archive
        let cases: [(String, (inout Archive) -> Void)] = [
            ("duplicate_template", { $0.templates.append(original) }),
            ("template_error_before_duplicate_error", { $0.templates.append(original); $0.templates[0].name = "" }),
            ("negative_cursor", { $0.cursor = -1 }),
            ("missing_metadata", { $0.metadata.removeValue(forKey: key) }),
            ("invalid_uuid", { $0.metadata["not-a-uuid"] = .init(deleted: true) }),
            ("live_marked_deleted", { $0.metadata[key]?.deleted = true }),
            ("missing_live_template", { $0.metadata[UUID().uuidString] = .init(deleted: false) }),
            ("negative_revision", { $0.metadata[key]?.revision = -1 }),
            ("negative_ack", { $0.metadata[key]?.acknowledged = -1 }),
            ("ack_ahead", { $0.metadata[key]?.acknowledged = 2 }),
            ("pending_wrong_client", { $0.metadata[key]?.pending = FormationMutation(clientId: UUID(), generation: 1, baseRevision: 0, template: original) }),
            ("pending_ahead", { $0.metadata[key]?.pending = FormationMutation(clientId: original.id, generation: 2, baseRevision: 0, template: original) }),
            ("pending_negative_base", { $0.metadata[key]?.pending = FormationMutation(clientId: original.id, generation: 1, baseRevision: -1, template: original) }),
            ("pending_invalid_template", { a in var invalid = original; invalid.name = ""; a.metadata[key]?.pending = FormationMutation(clientId: original.id, generation: 1, baseRevision: 0, template: invalid) })
        ]
        var evidence: [[String: Any]] = []
        for (name, edit) in cases {
            var errors: [String] = []; var phases: [[String: Any]] = []
            // Construct each invalid fixture once; both algorithms receive identical IDs and payloads.
            var invalid = base; edit(&invalid)
            for linear in [true, false] {
                let probe = "D5.invalid." + UUID().uuidString
                let repository = probedRepository(UUID().uuidString, linear: linear, probe: probe)
                try repository.save(base)
                let bytes = try Data(contentsOf: repository.url)
                let before = membershipCounts(probe)
                do { try repository.save(invalid); XCTFail("invalid fixture accepted: " + name) }
                catch {
                    XCTAssertTrue(error is CustomFormationError)
                    errors.append(error.localizedDescription)
                }
                let after = membershipCounts(probe)
                let delta = Dictionary(uniqueKeysWithValues: membershipEvents.map { ($0, after[$0, default: 0] - before[$0, default: 0]) })
                XCTAssertEqual(delta["save"], 1); XCTAssertEqual(delta["write"], 0)
                XCTAssertEqual(delta["load"], 0); XCTAssertEqual(delta["notify"], 0)
                XCTAssertEqual(try Data(contentsOf: repository.url), bytes)
                XCTAssertEqual(try archiveValue(repository.load()), try archiveValue(base))
                phases.append(["membership": linear ? "original_linear" : "reused_set", "failed_save_counts": delta])
            }
            XCTAssertEqual(errors.count, 2); XCTAssertEqual(errors.first, errors.last, name)
            if name == "template_error_before_duplicate_error" { XCTAssertEqual(errors.first, "请填写模板名称") }
            evidence.append(["fixture": name, "errors": errors, "phases": phases])
        }
        try attachMembershipEvidence("D5-validator-errors-observed-counts", ["cases": evidence])
    }

    func testLegacyBackupAndPendingArchiveRemainEquivalentWithObservedIOCounts() throws {
        let t = template()
        struct Legacy: Encodable { let version = 1; let templates: [CustomFormationTemplate]; let selectedID: UUID }
        let legacy = try JSONEncoder().encode(Legacy(templates: [t], selectedID: t.id))
        let pending = FormationMutation(clientId: t.id, generation: 1, baseRevision: 0, template: t)
        var results: [NSDictionary] = []; var observations: [[String: Any]] = []
        for linear in [true, false] {
            let probe = "D5.legacy." + UUID().uuidString
            let repository = probedRepository(UUID().uuidString, linear: linear, probe: probe)
            try legacy.write(to: repository.url)
            var migrated = try repository.load()
            let migrationCounts = membershipCounts(probe)
            XCTAssertEqual(migrationCounts["backupWrite"], 1)
            XCTAssertEqual(try Data(contentsOf: repository.url.appendingPathExtension("v1-backup")), legacy)
            migrated.metadata[t.id.uuidString]?.pending = pending
            try repository.save(migrated)
            let reloaded = try repository.load()
            XCTAssertEqual(reloaded.meta(t.id).pending?.operationId, pending.operationId)
            XCTAssertTrue(reloaded.meta(t.id).dirty)
            results.append(try archiveValue(reloaded))
            let total = membershipCounts(probe)
            XCTAssertEqual(total["backupWrite"], 1, "reopening v2 cannot rewrite the original backup")
            XCTAssertEqual(total["load"], 2); XCTAssertEqual(total["read"], 2)
            XCTAssertEqual(total["save"], 2); XCTAssertEqual(total["write"], 2)
            XCTAssertEqual(total["notify"], 0)
            observations.append(["membership": linear ? "original_linear" : "reused_set",
                "migration": migrationCounts, "after_pending_save_and_reload": total])
        }
        XCTAssertEqual(results[0], results[1])
        try attachMembershipEvidence("D5-legacy-observed-counts", ["cases": observations])
    }
}
#endif
