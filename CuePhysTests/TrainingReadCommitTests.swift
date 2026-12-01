import XCTest
import SwiftData
@testable import CuePhys

@MainActor class TrainingReadCommitTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext!
    private let owner = "account:v76-commit"
    private enum Injected: Error { case save }

    func makeTestContainer() throws -> ModelContainer {
        try ModelContainer(for: Schema(versionedSchema: QiuJiSchemaV7.self),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }
    override func setUpWithError() throws {
        container = try makeTestContainer()
        context = ModelContext(container)
        context.autosaveEnabled = false
    }
    override func tearDown() { context = nil; container = nil }

    private func records(_ context: ModelContext? = nil) throws -> [TrainingReadRecord] {
        try (context ?? self.context).fetch(FetchDescriptor<TrainingReadRecord>())
    }
    private func summary(_ row: TrainingReadRecord) throws -> TrainingRecordSummary {
        try JSONDecoder().decode(TrainingRecordSummary.self, from: XCTUnwrap(row.summary))
    }
    private func session() -> TrainingSession {
        let row = TrainingSession(ballType: "chinese8", ownerKey: owner)
        context.insert(row)
        return row
    }
    private func addSet(_ session: TrainingSession) -> DrillSet {
        let entry = DrillEntry(drillId: "drill_c001", drillNameZh: "测试")
        entry.session = session; session.drillEntries.append(entry); context.insert(entry)
        let set = DrillSet(setNumber: 1, targetBalls: 10, madeBalls: 4)
        set.entry = entry; entry.sets.append(set); context.insert(set)
        return set
    }

    func testCreateAndSameCountEditCommitTogether() throws {
        let row = session(); row.totalDurationMinutes = 10
        try context.saveTrainingChanges()
        let first = try XCTUnwrap(records().first)
        let revision = first.sourceRevision
        XCTAssertEqual(try summary(first).durationMinutes, 10)
        row.totalDurationMinutes = 21; row.date = row.date.addingTimeInterval(-86400)
        try context.saveTrainingChanges()
        let fresh = ModelContext(container)
        XCTAssertEqual(try records(fresh).count, 1)
        let current = try XCTUnwrap(records(fresh).first)
        XCTAssertNotEqual(current.sourceRevision, revision)
        XCTAssertEqual(try summary(current).durationMinutes, 21)
        XCTAssertEqual(try summary(current).sourceDate, row.date)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), 2)
    }

    func testBulkResolutionPreservesOwnersPendingEditsAndDeletedRowsAcrossWindows() throws {
        var sources: [TrainingSession] = []
        for index in 0..<260 {
            let row = TrainingSession(ownerKey: index % 2 == 0 ? owner : "account:other")
            row.totalDurationMinutes = index
            context.insert(row); sources.append(row)
        }
        try context.saveTrainingChanges()
        for (index, row) in sources.enumerated() {
            if index % 3 == 0 { context.deleteTrainingModel(row) }
            else { row.totalDurationMinutes = index + 500 }
        }
        let extra = session(); extra.totalDurationMinutes = 701
        try context.saveTrainingChanges()
        let fresh = ModelContext(container)
        let remaining = try fresh.fetch(FetchDescriptor<TrainingSession>())
        let summaries = try records(fresh)
        XCTAssertEqual(remaining.count, 174)
        XCTAssertEqual(summaries.count, remaining.count)
        for source in remaining {
            let stored = try XCTUnwrap(summaries.first { $0.sourceID == source.id && $0.ownerKey == source.ownerKey })
            XCTAssertEqual(try summary(stored).durationMinutes, source.totalDurationMinutes)
        }
        XCTAssertEqual(TrainingReadCommit.generation(in: container), 2)
    }

    func testBatchCognitiveReparentRemovesOldPendingMembership() throws {
        let first = TrainingSession(kind: "cognitive", ownerKey: owner)
        let second = TrainingSession(kind: "cognitive", ownerKey: owner)
        context.insert(first); context.insert(second)
        let answer = AngleTestResult(actualAngle: 30, userAngle: 31, pocketType: "corner")
        answer.ownerKey = owner; answer.sessionId = first.id; context.insert(answer)
        try context.saveTrainingChanges()
        TrainingReadCommit.willChangeIdentity(answer, in: context)
        answer.sessionId = second.id
        try context.saveTrainingChanges()
        let summaries = try records(ModelContext(container))
        let firstSummary = try summary(XCTUnwrap(summaries.first { $0.sourceEntity == "TrainingSession" && $0.sourceID == first.id }))
        let secondSummary = try summary(XCTUnwrap(summaries.first { $0.sourceEntity == "TrainingSession" && $0.sourceID == second.id }))
        XCTAssertEqual(firstSummary.measurement?.firstAnswerCount, 0)
        XCTAssertEqual(secondSummary.measurement?.firstAnswerCount, 1)
        XCTAssertEqual(secondSummary.measurement?.accurateAnswerCount, 1)
    }

    func testRelationshipOnlyEditAndDeleteRefreshParent() throws {
        let row = session(); let set = addSet(row)
        try context.saveTrainingChanges()
        XCTAssertEqual(try summary(XCTUnwrap(records().first)).drills.first?.made, 4)
        set.madeBalls = 9
        try context.saveTrainingChanges()
        XCTAssertEqual(try summary(XCTUnwrap(records().first)).drills.first?.made, 9)
        context.deleteTrainingModel(set)
        try context.saveTrainingChanges()
        XCTAssertEqual(try summary(XCTUnwrap(records().first)).drills.first?.sets, 0)
    }

    func testDeleteTreeRemovesSummaryWithoutReadingDeletedSourceFields() throws {
        let row = session(); _ = addSet(row)
        try context.saveTrainingChanges()
        for entry in row.drillEntries {
            for set in entry.sets { context.deleteTrainingModel(set) }
            context.deleteTrainingModel(entry)
        }
        context.deleteTrainingModel(row)
        try context.saveTrainingChanges()
        let fresh = ModelContext(container)
        XCTAssertEqual(try records(fresh).count, 0)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<TrainingSession>()), 0)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<DrillSet>()), 0)
    }

    func testFailedDeleteKeepsDurableRowsAndRetryDeletesBoth() throws {
        let row = session(); try context.saveTrainingChanges()
        let revision = TrainingReadCommit.generation(in: container)
        context.deleteTrainingModel(row)
        XCTAssertThrowsError(try TrainingReadCommit.save(context, persist: { _ in throw Injected.save }))
        let fresh = ModelContext(container)
        XCTAssertEqual(try records(fresh).count, 1)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<TrainingSession>()), 1)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), revision)
        try context.saveTrainingChanges()
        XCTAssertEqual(try records(ModelContext(container)).count, 0)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 0)
    }

    func testCallerRollbackAfterFailedDeleteRestoresBoth() throws {
        let row = session(); try context.saveTrainingChanges()
        context.deleteTrainingModel(row)
        XCTAssertThrowsError(try TrainingReadCommit.save(context, persist: { _ in throw Injected.save }))
        context.rollback()
        XCTAssertEqual(try records().count, 1)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TrainingSession>()), 1)
        try context.saveTrainingChanges()
        XCTAssertEqual(try records(ModelContext(container)).count, 1)
    }

    func testFailedEditDoesNotPublishOrOverwriteDurableSummary() throws {
        let row = session(); row.totalDurationMinutes = 10
        try context.saveTrainingChanges()
        let before = try XCTUnwrap(records().first?.summary)
        let revision = TrainingReadCommit.generation(in: container)
        row.totalDurationMinutes = 20
        XCTAssertThrowsError(try TrainingReadCommit.save(context, persist: { _ in throw Injected.save }))
        XCTAssertEqual(TrainingReadCommit.generation(in: container), revision)
        XCTAssertEqual(try records().first?.summary, before)
        let fresh = ModelContext(container)
        XCTAssertEqual(try records(fresh).first?.summary, before)
        XCTAssertEqual(try fresh.fetch(FetchDescriptor<TrainingSession>()).first?.totalDurationMinutes, 10)
        // The gateway leaves the source edit to the caller's transaction policy.
        XCTAssertEqual(row.totalDurationMinutes, 20)
        row.totalDurationMinutes = 10
        try context.saveTrainingChanges()
        XCTAssertEqual(try summary(XCTUnwrap(records().first)).durationMinutes, 10)
    }

    func testFailedInsertCanRetryWithoutDuplicateSummary() throws {
        let row = session()
        XCTAssertThrowsError(try TrainingReadCommit.save(context, persist: { _ in throw Injected.save }))
        XCTAssertEqual(TrainingReadCommit.generation(in: container), 0)
        XCTAssertEqual(try records(ModelContext(container)).count, 0)
        try context.saveTrainingChanges()
        XCTAssertEqual(try records().count, 1)
        XCTAssertEqual(try records().first?.sourceID, row.id)
    }

    func testCognitiveAnswerUpdatesSessionAndIndependentAnswer() throws {
        let row = TrainingSession(kind: "cognitive", ownerKey: owner)
        context.insert(row)
        let answer = AngleTestResult(actualAngle: 30, userAngle: 31, pocketType: "corner")
        answer.ownerKey = owner; answer.sessionId = row.id; context.insert(answer)
        try context.saveTrainingChanges()
        XCTAssertEqual(try records().count, 2)
        XCTAssertEqual(try summary(XCTUnwrap(records().first { $0.sourceEntity == "TrainingSession" })).measurement?.firstAnswerCount, 1)
        context.deleteTrainingModel(answer)
        try context.saveTrainingChanges()
        XCTAssertEqual(try records().count, 1)
        XCTAssertEqual(try summary(XCTUnwrap(records().first)).measurement?.firstAnswerCount, 0)
    }

    func testImportedAnswersDeferParentAndRejectEarlierRebuild() async throws {
        let parent = TrainingSession(kind: "cognitive", ownerKey: owner)
        context.insert(parent)
        func answer() -> AngleTestResult {
            let value = AngleTestResult(actualAngle: 30, userAngle: 31, pocketType: "corner",
                                        sessionId: parent.id, ownerKey: owner)
            context.insert(value); return value
        }
        let firstID = answer().id
        try context.saveTrainingChanges()
        let previous = try XCTUnwrap(records().first { $0.sourceEntity == "TrainingSession" })
        let historyDay = previous.historyDay, historySort = previous.historySort
        let secondID = answer().id
        try TrainingReadCommit.save(context, origin: .remoteRestore)
        let pending = try XCTUnwrap(records(ModelContext(container)).first { $0.sourceEntity == "TrainingSession" })
        XCTAssertEqual(pending.state, "pending"); XCTAssertNil(pending.summary)
        XCTAssertEqual(pending.historyDay, historyDay); XCTAssertEqual(pending.historySort, historySort)
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        do {
            _ = try await worker.statisticsAvailability(lease: lease,
                generation: TrainingReadCommit.generation(in: container))
            XCTFail("An incomplete parent must not be published as complete statistics")
        } catch TrainingReadCache<String, Int>.Failure.staleRevision { }
        let candidate = TrainingReadStore.Candidate(entity: "TrainingSession",
            key: .init(ownerKey: owner, id: parent.id), revision: pending.sourceRevision)
        let work = try await worker.capture(candidate, lease: lease)
        let built = try await worker.build(XCTUnwrap(work), lease: lease)
        let thirdID = answer().id
        try TrainingReadCommit.save(context, origin: .remoteRestore)
        let accepted = try await worker.publish([built], lease: lease)
        XCTAssertEqual(accepted, 0, "A later imported answer invalidates the earlier rebuild")
        var complete = false
        for _ in 0..<10 {
            if try await worker.step(lease: lease).complete { complete = true; break }
        }
        XCTAssertTrue(complete)
        let fresh = ModelContext(container)
        let result = try summary(XCTUnwrap(records(fresh).first { $0.sourceEntity == "TrainingSession" }))
        XCTAssertEqual(result.measurement?.firstAnswerCount, 3)
        XCTAssertEqual(result.measurement?.accurateAnswerCount, 3)
        XCTAssertEqual(Set(try fresh.fetch(FetchDescriptor<AngleTestResult>()).map(\.id)), [firstID, secondID, thirdID])
    }

    func testFailedImportedParentInvalidationRestoresSummaryAndCanRetry() throws {
        let parent = TrainingSession(kind: "cognitive", ownerKey: owner)
        context.insert(parent); try context.saveTrainingChanges()
        let row = try XCTUnwrap(records().first)
        let data = row.summary, revision = row.sourceRevision
        let generation = TrainingReadCommit.generation(in: container)
        context.insert(AngleTestResult(actualAngle: 30, userAngle: 31, pocketType: "corner",
                                       sessionId: parent.id, ownerKey: owner))
        XCTAssertThrowsError(try TrainingReadCommit.save(context, origin: .remoteRestore,
            persist: { _ in throw Injected.save }))
        XCTAssertEqual(row.summary, data); XCTAssertEqual(row.sourceRevision, revision)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), generation)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<AngleTestResult>()), 0)
        try TrainingReadCommit.save(context, origin: .remoteRestore)
        let fresh = ModelContext(container)
        let pending = try XCTUnwrap(records(fresh).first { $0.sourceEntity == "TrainingSession" })
        XCTAssertEqual(pending.state, "pending"); XCTAssertNil(pending.summary)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<AngleTestResult>()), 1)
    }

    func testImportedAnswersPreservePendingParentEdit() throws {
        let parent = TrainingSession(kind: "cognitive", ownerKey: owner)
        context.insert(parent); try context.saveTrainingChanges()
        parent.totalDurationMinutes = 17
        context.insert(AngleTestResult(actualAngle: 30, userAngle: 31, pocketType: "corner",
                                       sessionId: parent.id, ownerKey: owner))
        try TrainingReadCommit.save(context, origin: .remoteRestore)
        let fresh = ModelContext(container)
        let result = try summary(XCTUnwrap(records(fresh).first { $0.sourceEntity == "TrainingSession" }))
        XCTAssertEqual(result.durationMinutes, 17)
        XCTAssertEqual(result.measurement?.firstAnswerCount, 1)
        XCTAssertEqual(try fresh.fetch(FetchDescriptor<TrainingSession>()).first?.totalDurationMinutes, 17)
    }

    func testImportedPayloadIsPendingWithoutSynchronousDecode() throws {
        let row = TrainingSession(kind: "jumpPractice", ownerKey: owner)
        row.sourcePayloadSnapshot = Data([0xff, 0x00]); context.insert(row)
        try context.saveTrainingChanges()
        let stored = try XCTUnwrap(records().first)
        XCTAssertEqual(stored.state, "pending"); XCTAssertNil(stored.summary)
        XCTAssertEqual(row.sourcePayloadSnapshot, Data([0xff, 0x00]))
    }

    func testBatchPublishesOneGenerationAndUnrelatedDraftSurvivesFailure() throws {
        let first = session(); first.totalDurationMinutes = 5
        let second = session(); second.totalDurationMinutes = 8
        try context.saveTrainingChanges()
        XCTAssertEqual(try records().count, 2)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), 1)
        let draft = CustomPlan(name: "未保存草稿", sessionsPerWeek: 3, ownerKey: owner)
        context.insert(draft)
        first.totalDurationMinutes = 15
        XCTAssertThrowsError(try TrainingReadCommit.save(context, persist: { _ in throw Injected.save }))
        XCTAssertEqual(draft.name, "未保存草稿")
        XCTAssertTrue(context.insertedModelsArray.contains { $0.persistentModelID == draft.persistentModelID })
        XCTAssertEqual(TrainingReadCommit.generation(in: container), 1)
    }

    func testFavoriteExplicitSaveAndFailureUndoWithAutosaveDisabled() throws {
        try LocalDrillFavoriteRepository.setFavorite(true, drillID: "drill_c001", ownerKey: owner, context: context)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<DrillFavorite>()), 1)
        XCTAssertThrowsError(try LocalDrillFavoriteRepository.setFavorite(false, drillID: "drill_c001", ownerKey: owner,
            context: context, persist: { _ in throw Injected.save }))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<DrillFavorite>()), 1)
        try LocalDrillFavoriteRepository.setFavorite(false, drillID: "drill_c001", ownerKey: owner, context: context)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<DrillFavorite>()), 0)
    }
}
