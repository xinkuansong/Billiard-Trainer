import XCTest
import SwiftData
@testable import CuePhys

/// v36 W3：下行恢复（Q3 / D-v36-1）。
///
/// 网络层用 `SyncRestoreBackend` 协议注入 mock —— 完成标准明令禁止真打服务器。
/// 所有服务端回包都由「本地实体 → DTO → JSON」真实走一遍编码路径构造，
/// 这样往返测试证明的是**上行编码 → 下行解码 → 实体重建**整条链路，而不是
/// 手搓一个恰好能过的 DTO。
@MainActor
final class V36W3RestoreSyncTests: XCTestCase {

    /// 记录调用参数并按需抛错的假后端。
    actor MockRestoreBackend: SyncRestoreBackend {
        private var sessionRecords: [SyncedRecord<TrainingSessionDTO>]
        private var angleRecords: [SyncedRecord<AngleTestDTO>]
        private var errorToThrow: Error?
        private(set) var sessionAfterArgs: [Date?] = []
        private(set) var angleAfterArgs: [Date?] = []

        init(sessions: [SyncedRecord<TrainingSessionDTO>] = [],
             angleTests: [SyncedRecord<AngleTestDTO>] = [],
             errorToThrow: Error? = nil) {
            self.sessionRecords = sessions
            self.angleRecords = angleTests
            self.errorToThrow = errorToThrow
        }

        func fetchSessions(after: Date?, accountID: String) async throws -> [SyncedRecord<TrainingSessionDTO>] {
            sessionAfterArgs.append(after)
            if let errorToThrow { throw errorToThrow }
            return sessionRecords
        }

        func fetchAngleTests(after: Date?, accountID: String) async throws -> [SyncedRecord<AngleTestDTO>] {
            angleAfterArgs.append(after)
            if let errorToThrow { throw errorToThrow }
            return angleRecords
        }
    }

    var container: ModelContainer!
    var context: ModelContext!
    var defaults: UserDefaults!
    var suiteName: String!
    let userId = "u-w3"
    private var restoreOwner: (@MainActor () -> Void)?

    override func setUp() {
        super.setUp()
        container = ModelContainerFactory.makeInMemoryContainer()
        context = container.mainContext
        suiteName = "V36W3RestoreSyncTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        #if DEBUG && targetEnvironment(simulator)
        restoreOwner = CurrentOwnerContext.isolateForTesting(defaults: defaults)
        #endif
        // v53 起本地实体按 owner 隔离。本组用例验证的是账号 u-w3 的恢复语义，
        // 因此夹具必须在创建本地实体/删除队列之前就进入该账号域。
        CurrentOwnerContext.shared.useAccount(userID: userId)
        SyncQueueManager.shared.configure(context: context)
        SyncRestoreService.shared.configure(context: context)
        SyncRestoreService.shared.defaults = defaults
    }

    override func tearDown() {
        // 单例上的注入必须还原，否则会渗到同进程内其它测试。
        SyncRestoreService.shared.backend = LiveSyncRestoreBackend()
        SyncRestoreService.shared.defaults = .standard
        SyncQueueManager.shared.backend = LiveSyncBackend()
        CurrentOwnerContext.shared.useGuest()
        restoreOwner?()
        restoreOwner = nil
        UserDefaults.standard.removeSuite(named: suiteName)
        defaults = nil
        suiteName = nil
        context = nil
        container = nil
        super.tearDown()
    }

    // MARK: - Fixture

    func test_separationCompressedRecordRoundtripLocalWinsAndPendingDelete() async throws {
        let prepared = try SeparationQuestionGenerator.prepare(.init(), seed: 20261022)
        var record = SeparationPracticeRecord(ownerKey: OwnerKey.account(userId), is3D: false,
            configuration: .init(), prepared: prepared)
        record.draftInput = .init(spinX: 0.12, spinY: -0.13, velocity: 2.2)
        let repository = LocalSeparationPracticeRepository(context: context, enqueue: { _, _ in })
        try repository.save(record)
        let original = try XCTUnwrap(localSessions().first)
        let dto = TrainingSessionDTO(from: original)
        context.delete(original); try context.save()
        SyncRestoreService.shared.backend = MockRestoreBackend(sessions: try serverRecords([dto], updatedAt: [Date()]))
        let restored = await SyncRestoreService.shared.restore(userId: userId, mode: .full)
        XCTAssertEqual(restored.insertedSessions, 1)
        XCTAssertEqual(try repository.resumable(is3D: false)?.draftInput, record.draftInput)
        record.draftInput.velocity = 3.1; try repository.save(record)
        let merged = await SyncRestoreService.shared.restore(userId: userId, mode: .full)
        XCTAssertEqual(merged.insertedSessions, 0)
        XCTAssertEqual(try repository.resumable(is3D: false)?.draftInput.velocity, 3.1)
        try await LocalTrainingSessionRepository(context: context).delete(try XCTUnwrap(localSessions().first))
        let deleted = await SyncRestoreService.shared.restore(userId: userId, mode: .full)
        XCTAssertEqual(deleted.insertedSessions, 0); XCTAssertTrue(try localSessions().isEmpty)
    }

    /// 一条字段全非默认值的本地训练：9 个 v36 W1 新字段都要有可辨识的取值，
    /// 否则「往返无损」可能只是默认值恰好相等。
    private func makeLocalSession(
        note: String = "本地训练心得",
        totalDurationMinutes: Int = 47,
        id: UUID? = nil
    ) -> TrainingSession {
        let session = TrainingSession(
            ballType: "snooker",
            kind: "drill",
            ownerKey: OwnerKey.account(userId)
        )
        if let id { session.id = id }
        session.date = Date(timeIntervalSince1970: 1_770_000_000)
        session.totalDurationMinutes = totalDurationMinutes
        session.note = note
        session.planId = "plan_beginner_12w"
        session.scheduleItemId = UUID(uuidString: "11111111-2222-3333-4444-555555555555")
        session.sourceKind = TodayScheduleSourceKind.officialLesson
        session.sourceId = "plan_beginner.stage01.lesson01"
        session.sourceParentId = "plan_beginner"
        session.sourceTitleSnapshot = "第 1 课"
        session.sourceSubtitleSnapshot = "基本功 · 第 1 课"
        session.sourcePayloadVersion = 1
        session.sourcePayloadSnapshot = Data("frozen-v54".utf8)
        session.setProgress(role: TodayScheduleProgressRole.advanceEligible, effect: "advanced:1")
        session.lessonId = "plan_beginner.stage01.lesson01"

        let entry = DrillEntry(
            drillId: "drill_c065",
            drillNameZh: "Ghost Game 对抗",
            orderIndex: 3,
            note: "第三局手感回来了",
            criteriaText: "10局Ghost Game中赢3局以上"
        )
        let firstSet = DrillSet(setNumber: 1, targetBalls: 10, madeBalls: 4,
                                formationToken: "gg_break_a", formationName: "开球球形 A",
                                unitLabel: "局", passMade: 3, passTotal: 10,
                                durationSeconds: 612)
        let secondSet = DrillSet(setNumber: 2, targetBalls: 8, madeBalls: 6,
                                 formationToken: nil, formationName: nil,
                                 unitLabel: "次", passMade: 5, passTotal: 8,
                                 durationSeconds: nil)
        context.insert(session)
        context.insert(entry)
        context.insert(firstSet)
        context.insert(secondSet)
        entry.session = session
        firstSet.entry = entry
        secondSet.entry = entry
        return session
    }

    /// Build the server fixture through the real entity → DTO path, then remove
    /// the source graph so the destination remains a clean-device store.
    private func makeSourceDTO(
        note: String = "本地训练心得",
        totalDurationMinutes: Int = 47
    ) throws -> TrainingSessionDTO {
        let source = makeLocalSession(note: note, totalDurationMinutes: totalDurationMinutes)
        let dto = TrainingSessionDTO(from: source)
        for entry in source.drillEntries {
            for drillSet in entry.sets {
                context.delete(drillSet)
            }
            context.delete(entry)
        }
        context.delete(source)
        try context.save()
        return dto
    }

    /// 真实走一遍上行编码：DTO → JSON（`JSONEncoder` 与 `APIClient` 同款 `.iso8601`），
    /// 再补上服务端 `timestamps: true` 会带的 `updatedAt`（**带毫秒**，与 Mongoose
    /// `res.json()` 的实际输出一致），最后按下行口径解码成信封。
    private func serverRecords(
        _ dtos: [TrainingSessionDTO],
        updatedAt: [Date]
    ) throws -> [SyncedRecord<TrainingSessionDTO>] {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        var objects: [Any] = []
        for (index, dto) in dtos.enumerated() {
            let data = try encoder.encode(dto)
            var object = try XCTUnwrap(
                JSONSerialization.jsonObject(with: data) as? [String: Any],
                "DTO 编码结果不是 JSON 对象"
            )
            object["updatedAt"] = iso.string(from: updatedAt[index])
            objects.append(object)
        }

        let payload = try JSONSerialization.data(withJSONObject: objects)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = APIDateCoding.decodingStrategy
        return try decoder.decode([SyncedRecord<TrainingSessionDTO>].self, from: payload)
    }

    private func serverAngleRecords(
        _ dtos: [AngleTestDTO],
        updatedAt: [Date]
    ) throws -> [SyncedRecord<AngleTestDTO>] {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        var objects: [Any] = []
        for (index, dto) in dtos.enumerated() {
            let data = try encoder.encode(dto)
            var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            object["updatedAt"] = iso.string(from: updatedAt[index])
            objects.append(object)
        }
        let payload = try JSONSerialization.data(withJSONObject: objects)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = APIDateCoding.decodingStrategy
        return try decoder.decode([SyncedRecord<AngleTestDTO>].self, from: payload)
    }

    private func localSessions() throws -> [TrainingSession] {
        try context.fetch(FetchDescriptor<TrainingSession>())
    }

    // MARK: - 完成标准 ①：clientId 幂等

    func test_restore_sameBatchTwice_doesNotDuplicateEntities() async throws {
        let dto = try makeSourceDTO()
        let records = try serverRecords([dto], updatedAt: [Date(timeIntervalSince1970: 1_770_000_100)])
        SyncRestoreService.shared.backend = MockRestoreBackend(sessions: records)

        let first = await SyncRestoreService.shared.restore(userId: userId, mode: .full)
        let afterFirst = try localSessions().count
        let second = await SyncRestoreService.shared.restore(userId: userId, mode: .full)
        let afterSecond = try localSessions()

        print("[W3-幂等] 首轮=\(first) 次轮=\(second) 实体数 首=\(afterFirst) 次=\(afterSecond.count)")
        XCTAssertEqual(afterFirst, 1, "首轮应插入 1 条")
        XCTAssertEqual(afterSecond.count, 1, "同一批 DTO 拉两次，实体数不得翻倍")
        XCTAssertEqual(second.insertedSessions, 0)
        XCTAssertEqual(second.skippedSessions, 1)
        // 子实体同样不得翻倍（父去重了但子还挂两份 = 假幂等）。
        XCTAssertEqual(try context.fetch(FetchDescriptor<DrillEntry>()).count, 1)
        XCTAssertEqual(try context.fetch(FetchDescriptor<DrillSet>()).count, 2)
    }

    func test_restore_duplicateClientIdWithinOneBatch_insertsOnce() async throws {
        let dto = try makeSourceDTO()
        let records = try serverRecords(
            [dto, dto],
            updatedAt: [Date(timeIntervalSince1970: 1_770_000_100),
                        Date(timeIntervalSince1970: 1_770_000_200)]
        )
        SyncRestoreService.shared.backend = MockRestoreBackend(sessions: records)

        let summary = await SyncRestoreService.shared.restore(userId: userId, mode: .full)
        print("[W3-幂等] 单批内重复 clientId summary=\(summary) 实体数=\(try localSessions().count)")
        XCTAssertEqual(try localSessions().count, 1, "同一批里重复的 clientId 只建一条")
    }

    // MARK: - 完成标准 ②：往返语义无损

    /// P0 / M1：用正式日程与录入保存产生源记录，空库按真实 DTO 恢复。
    /// 只向历史展示层传入语言，既不改系统偏好，也不把当前译文写回快照。
    func test_firstLesson_historyLanguagesPreserveRawSyncRoundTripAndIdempotency() async throws {
        try await checkLessonRoundTrip(editing: false, elapsedSeconds: 26, expectedMinutes: 0)
    }

    func test_firstLesson_historyEditRollbackRetryAndRestoreTwice() async throws {
        try await checkLessonRoundTrip(editing: true, elapsedSeconds: 179, expectedMinutes: 2)
    }

    func test_firstLesson_scoreEditPreservesTimedAndUntimedSetsThroughRestore() async throws {
        try await checkLessonRoundTrip(editing: true, elapsedSeconds: 179, expectedMinutes: 2, timedSets: true)
    }

    private func checkLessonRoundTrip(editing: Bool, elapsedSeconds: Int, expectedMinutes: Int,
                                      timedSets: Bool = false) async throws {
        SyncQueueManager.shared.backend = MockSuccessSyncBackend()
        let restore = SyncRestoreService.shared
        restore.backend = MockRestoreBackend()
        // FL-033: iOS 17 can resolve a relationship against the other in-memory
        // container's model. Encode and remove the fixture in this test's store.
        let source = try XCTUnwrap(container)
        let owner = OwnerKey.account(userId)
        let access = ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false })
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: "plan_beginner"))
        let lesson = try XCTUnwrap(plan.lessons.first { $0.id == "plan_beginner.stage03.lesson01" })
        let active = UserActivePlan(planId: plan.id, ownerKey: owner)
        active.currentLessonId = lesson.id
        source.mainContext.insert(active)
        let added = try TodayTrainingScheduleService(context: source.mainContext, access: access)
            .addOfficialLessons(plan: plan, lessonIDs: [lesson.id], activePlan: active)
        guard case .added(let item) = try XCTUnwrap(added.first) else { return XCTFail("Expected a new lesson") }
        let block = try ScheduledTrainingBlock(item: item)
        let vm = ActiveTrainingViewModel(mode: .scheduled(block), access: access)
        await vm.loadDrills()
        guard vm.drills.map(\.drillId) == ["drill_c001", "drill_c010"],
              vm.drillSetsData.map(\.count) == [5, 7] else { return XCTFail("Unexpected first lesson") }
        vm.currentDrillIndex = 1
        vm.drillSetsData[1][0].madeBalls = 2
        vm.drillNotes[1] = "慢 slow · 先瞄準"
        let expectedSeconds: [Int?] = timedSets ? [60, 0, 59, nil, nil, nil, nil] : Array(repeating: nil, count: 7)
        if timedSets {
            // A measured zero must not turn into an untimed set when only the score is edited.
            for (index, duration) in [59.50, 0.4, 59.49].enumerated() {
                vm.drillSetsData[1][index].duration = duration
                vm.drillSetsData[1][index].isCompleted = true
            }
        }
        // Seed the paused session clock. Completion must derive the stored
        // whole minutes, including the partial minute before a score edit.
        vm.startTimer()
        XCTAssertTrue(vm.isTimerRunning)
        vm.pauseTimer()
        XCTAssertFalse(vm.isTimerRunning)
        vm.elapsedSeconds = elapsedSeconds
        vm.endTraining()
        XCTAssertEqual(vm.elapsedSeconds, elapsedSeconds)
        vm.trainingNote = "整课 session ①"
        await vm.saveTraining(context: source.mainContext)
        XCTAssertTrue(vm.didSaveSuccessfully, vm.saveError ?? "")

        let sourceReader = ModelContext(source)
        let original = try XCTUnwrap(sourceReader.fetch(FetchDescriptor<TrainingSession>()).first)
        try checkFirstLessonHistory(original, in: sourceReader, block: block, minutes: expectedMinutes,
                                    seconds: expectedSeconds)
        let expected = editing ? 4 : 2
        if editing {
            try await editFirstLesson(original, in: sourceReader, block: block, minutes: expectedMinutes,
                                      seconds: expectedSeconds)
        }
        // Serialize the committed values via a fresh reader, never the editor's in-memory draft.
        let committedReader = ModelContext(source)
        let committed = try XCTUnwrap(committedReader.fetch(FetchDescriptor<TrainingSession>()).first)
        XCTAssertEqual(committed.id, original.id)
        try checkFirstLessonHistory(committed, in: committedReader, block: block, minutes: expectedMinutes,
                                    seconds: expectedSeconds, made: expected)
        let records = try serverRecords([TrainingSessionDTO(from: committed)], updatedAt: [Date()])
        let dto = try XCTUnwrap(records.first?.payload)
        let focus = try XCTUnwrap(dto.drillEntries.first { $0.drillId == "drill_c010" })
        XCTAssertEqual(dto.totalDurationMinutes, expectedMinutes)
        XCTAssertEqual(dto.sourcePayloadSnapshot, block.payloadSnapshot)
        XCTAssertEqual(focus.drillNameZh, "定杆停点")
        XCTAssertEqual(focus.note, "慢 slow · 先瞄準")
        XCTAssertEqual(focus.sets.first { $0.setNumber == 1 }?.madeBalls, expected)
        XCTAssertEqual(focus.sets.sorted { $0.setNumber < $1.setNumber }.map(\.durationSeconds), expectedSeconds)
        XCTAssertTrue(focus.sets.allSatisfy { $0.unitLabel == "球" })

        let sourceID = committed.id
        // Dispose of the fixture only, without creating a pending deletion that would
        // (correctly) block recovery. Verify the empty graph in a fresh context.
        for operation in try committedReader.fetch(FetchDescriptor<SyncPendingItem>())
            where operation.entityId == sourceID && operation.ownerKey == owner {
            committedReader.delete(operation)
        }
        for entry in committed.drillEntries {
            for set in entry.sets { committedReader.delete(set) }
            committedReader.delete(entry)
        }
        committedReader.delete(committed)
        try committedReader.saveTrainingChanges()
        let empty = ModelContext(source)
        XCTAssertEqual(try empty.fetchCount(FetchDescriptor<TrainingSession>()), 0)
        XCTAssertEqual(try empty.fetchCount(FetchDescriptor<DrillEntry>()), 0)
        XCTAssertEqual(try empty.fetchCount(FetchDescriptor<DrillSet>()), 0)
        XCTAssertEqual(try empty.fetchCount(FetchDescriptor<SyncPendingItem>()), 0)
        XCTAssertTrue(try localSessions().isEmpty)
        restore.backend = MockRestoreBackend(sessions: records)
        for pass in 0...1 {
            let result = await restore.restore(userId: userId, mode: .full)
            XCTAssertFalse(result.hasFailures)
            XCTAssertEqual(result.insertedSessions, 1 - pass)
            XCTAssertEqual(result.skippedSessions, pass)
            let reader = ModelContext(container)
            let sessions = try reader.fetch(FetchDescriptor<TrainingSession>())
            XCTAssertEqual(sessions.map(\.id), [sourceID])
            XCTAssertEqual(try reader.fetchCount(FetchDescriptor<DrillEntry>()), 2)
            XCTAssertEqual(try reader.fetchCount(FetchDescriptor<DrillSet>()), 12)
            XCTAssertEqual(try reader.fetchCount(FetchDescriptor<SyncPendingItem>()), 0)
            try checkFirstLessonHistory(XCTUnwrap(sessions.first), in: reader, block: block,
                                        minutes: expectedMinutes, seconds: expectedSeconds, made: expected)
        }
        let indexReader = ModelContext(source)
        let restored = try XCTUnwrap(indexReader.fetch(FetchDescriptor<TrainingSession>()).first)
        try await checkLessonIndex(id: sourceID, date: restored.date, made: expected,
                                   lesson: block.lessonID, minutes: expectedMinutes)
    }

    // Exercise the history screen's indexed read after replay, including a change
    // of account and a return to the original owner. Never use the host's store.
    private func checkLessonIndex(id: UUID, date: Date, made: Int, lesson: String?, minutes: Int) async throws {
        let owner = CurrentOwnerContext(defaults: defaults)
        owner.useAccount(userID: userId)
        let service = TrainingReadService(container: container, owner: owner, defaults: defaults)
        service.setActive(true)
        defer { service.setActive(false) }
        let calendar = Calendar.current
        let range = try XCTUnwrap(calendar.dateInterval(of: .day, for: date))
        for user in [userId, userId + "-other", userId] {
            if owner.ownerKey != OwnerKey.account(user) { owner.useAccount(userID: user) }
            for _ in 0..<2000 {
                if !service.isPreparing && service.generation == TrainingReadCommit.generation(in: container) { break }
                try await Task.sleep(for: .milliseconds(5))
            }
            XCTAssertFalse(service.isPreparing)
            XCTAssertFalse(service.preparationFailed)
            XCTAssertEqual(service.generation, TrainingReadCommit.generation(in: container))
            let scope = TrainingReadScope(ownerKey: OwnerKey.account(user), now: date,
                                          calendar: calendar, contentVersion: "first-lesson")
            let page = try await service.historyDay(scope: scope, range: range, cursor: nil, revision: service.generation)
            XCTAssertNil(page.nextCursor)
            if user != userId {
                XCTAssertTrue(page.rows.isEmpty)
                continue
            }
            XCTAssertEqual(page.rows.map(\.key), [TrainingRecordKey(ownerKey: scope.ownerKey, id: id)])
            let row = try XCTUnwrap(page.rows.first)
            XCTAssertEqual(row.state, .recorded)
            XCTAssertEqual(row.origin.lessonID, lesson)
            XCTAssertEqual(row.durationMinutes, minutes)
            XCTAssertEqual(row.drills.count, 2)
            let focus = try XCTUnwrap(row.drills.first { $0.drillID == "drill_c010" })
            XCTAssertEqual(focus.made, made)
            XCTAssertEqual(focus.target, 105)
            XCTAssertEqual(focus.units, ["球"])
        }
    }

    private func editFirstLesson(_ session: TrainingSession, in reader: ModelContext,
                                 block: ScheduledTrainingBlock, minutes: Int, seconds: [Int?]) async throws {
        var draft = TrainingDataDraft(session: session)
        let index = try XCTUnwrap(draft.entries.firstIndex { $0.drillId == "drill_c010" })
        let first = try XCTUnwrap(draft.entries[index].sets.firstIndex { $0.setNumber == 1 })
        draft.entries[index].sets[first].madeText = "4"
        func operations(_ context: ModelContext) throws -> [String] {
            try context.fetch(FetchDescriptor<SyncPendingItem>()).filter {
                $0.ownerKey == session.ownerKey && $0.entityType == SyncEntityType.trainingSession
                    && $0.entityId == session.id
            }.map(\.operation).sorted()
        }
        let initial = try operations(reader)
        XCTAssertEqual(initial, [SyncOperation.create])
        do {
            try await TrainingUtilityStore.saveScores(context: reader, session: session, draft: draft,
                isPremium: true, save: { _ in throw CocoaError(.fileWriteOutOfSpace) })
            XCTFail("Injected save failure was swallowed")
        } catch {
            XCTAssertEqual((error as NSError).code, CocoaError.fileWriteOutOfSpace.rawValue)
        }
        let reopened = ModelContext(reader.container)
        XCTAssertEqual(try operations(reopened), initial)
        let rows = try reopened.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(rows.map(\.id), [session.id])
        try checkFirstLessonHistory(XCTUnwrap(rows.first), in: reopened, block: block, minutes: minutes,
                                    seconds: seconds)
        XCTAssertEqual(draft.entries[index].sets[first].madeText, "4")
        try await TrainingUtilityStore.saveScores(context: reader, session: session, draft: draft, isPremium: true)
        let committed = ModelContext(reader.container)
        XCTAssertEqual(try committed.fetchCount(FetchDescriptor<TrainingSession>()), 1)
        XCTAssertEqual(try operations(committed), (initial + [SyncOperation.update]).sorted())
    }

    private func checkFirstLessonHistory(_ session: TrainingSession, in reader: ModelContext,
                                         block: ScheduledTrainingBlock, minutes: Int, seconds: [Int?], made: Int = 2) throws {
        XCTAssertEqual(session.totalDurationMinutes, minutes)
        XCTAssertEqual(session.ownerKey, OwnerKey.account(userId))
        XCTAssertEqual(session.lessonId, block.lessonID)
        XCTAssertEqual(session.sourceId, block.sourceID)
        XCTAssertEqual(session.scheduleItemId, block.scheduleItemID)
        XCTAssertEqual(session.sourceTitleSnapshot, "定杆停点")
        XCTAssertEqual(session.sourceSubtitleSnapshot, block.sourceSubtitle)
        XCTAssertEqual(session.sourcePayloadVersion, block.payloadVersion)
        XCTAssertEqual(session.sourcePayloadSnapshot, block.payloadSnapshot)
        XCTAssertEqual(session.note, "整课 session ①")
        let summary = TrainingSummarySource(session: session, revision: UUID())
        XCTAssertEqual(summary.durationMinutes, minutes)
        let rows = summary.drills.sorted { $0.orderIndex < $1.orderIndex }
        XCTAssertEqual(rows.map(\.drillID), ["drill_c001", "drill_c010"])
        XCTAssertEqual(rows.map(\.target), [50, 105])
        XCTAssertEqual(rows.map(\.made), [0, made])
        XCTAssertTrue(rows.allSatisfy { $0.units == ["球"] })
        let entry = try XCTUnwrap(session.historyEntriesInTrainingOrder.last)
        XCTAssertEqual(entry.note, "慢 slow · 先瞄準")
        XCTAssertEqual(entry.sets.sorted { $0.setNumber < $1.setNumber }.map(\.durationSeconds), seconds)
        XCTAssertEqual(entry.criteriaText, block.drills.last?.standardCriteria)
        #if DEBUG
        let labels: [(CueLanguage, String)] = [(.english, "Official plan"), (.traditional, "官方計畫"),
                                                (.simplified, "官方计划")]
        #else
        let labels: [(CueLanguage, String)] = [(.simplified, "官方计划")]
        #endif
        for (language, prefix) in labels {
            let breadcrumb = try XCTUnwrap(TrainingSourceBreadcrumbModel.make(
                sourceKind: session.sourceKind, title: session.sourceTitleSnapshot,
                subtitle: session.sourceSubtitleSnapshot, sourceExists: false, language: language))
            XCTAssertEqual(breadcrumb.text, "\(prefix) › 定杆停点与五分点 · 第 1 课 › 定杆停点")
            XCTAssertFalse(breadcrumb.isNavigable)
            let draft = TrainingDataDraft(session: session)
            let focus = try XCTUnwrap(draft.entries.last)
            XCTAssertEqual(focus.drillNameZh, "定杆停点")
            XCTAssertEqual(focus.sets.map(\.durationText), seconds.map { $0.map { String($0) } ?? "" })
            let first = try XCTUnwrap(focus.sets.first)
            XCTAssertEqual([first.madeText, first.targetText, first.unitLabel], [String(made), "15", "球"])
            XCTAssertNil(TrainingDataDraft.error(for: first, language: language))
            XCTAssertFalse(reader.hasChanges, "Viewing history in \(language) changed persistent data")
        }
    }

    func test_roundTrip_encodeDecodeRebuild_preservesAllFields() async throws {
        let dto = try makeSourceDTO()
        let sourceId = try XCTUnwrap(UUID(uuidString: dto.clientId))
        let records = try serverRecords([dto], updatedAt: [Date(timeIntervalSince1970: 1_770_000_100)])
        SyncRestoreService.shared.backend = MockRestoreBackend(sessions: records)

        // 恢复到一个「干净设备」：source 已在实体→DTO 后从目的 context 显式清理。
        await SyncRestoreService.shared.restore(userId: userId, mode: .full)

        let restored = try XCTUnwrap(try localSessions().first, "恢复后本地应有 1 条训练")
        print("[W3-往返] clientId=\(restored.id.uuidString) kind=\(restored.kind) " +
              "planId=\(restored.planId ?? "nil") entries=\(restored.drillEntries.count)")

        XCTAssertEqual(restored.id, sourceId, "clientId 即本地 id，必须原样还原")
        XCTAssertEqual(restored.date.timeIntervalSince1970,
                       dto.date.timeIntervalSince1970, accuracy: 1.0)
        XCTAssertEqual(restored.ballType, "snooker")
        XCTAssertEqual(restored.totalDurationMinutes, 47)
        XCTAssertEqual(restored.note, "本地训练心得")
        XCTAssertEqual(restored.planId, "plan_beginner_12w")
        XCTAssertEqual(restored.kind, "drill")
        XCTAssertEqual(restored.scheduleItemId,
                       UUID(uuidString: "11111111-2222-3333-4444-555555555555"))
        XCTAssertEqual(restored.sourceKind, TodayScheduleSourceKind.officialLesson)
        XCTAssertEqual(restored.sourceId, "plan_beginner.stage01.lesson01")
        XCTAssertEqual(restored.sourceParentId, "plan_beginner")
        XCTAssertEqual(restored.sourceTitleSnapshot, "第 1 课")
        XCTAssertEqual(restored.sourceSubtitleSnapshot, "基本功 · 第 1 课")
        XCTAssertEqual(restored.sourcePayloadVersion, 1)
        XCTAssertEqual(restored.sourcePayloadSnapshot, Data("frozen-v54".utf8))
        XCTAssertEqual(restored.frozenProgressRole, TodayScheduleProgressRole.advanceEligible)
        XCTAssertEqual(restored.appliedProgressEffect, "advanced:1")
        XCTAssertEqual(restored.lessonId, "plan_beginner.stage01.lesson01")

        let entry = try XCTUnwrap(restored.drillEntries.first)
        XCTAssertEqual(entry.drillId, "drill_c065")
        XCTAssertEqual(entry.drillNameZh, "Ghost Game 对抗")
        XCTAssertEqual(entry.orderIndex, 3, "W1 新字段 orderIndex 不得丢")
        XCTAssertEqual(entry.note, "第三局手感回来了", "W1 新字段 note 不得丢")
        XCTAssertEqual(entry.criteriaText, "10局Ghost Game中赢3局以上", "W1 新字段 criteriaText 不得丢")

        let sets = entry.sets.sorted { $0.setNumber < $1.setNumber }
        XCTAssertEqual(sets.count, 2)
        print("[W3-往返] set1 unitLabel=\(sets[0].unitLabel) formation=\(sets[0].formationToken ?? "nil") " +
              "pass=\(sets[0].passMade)/\(sets[0].passTotal) dur=\(String(describing: sets[0].durationSeconds))")
        XCTAssertEqual(sets[0].setNumber, 1)
        XCTAssertEqual(sets[0].targetBalls, 10)
        XCTAssertEqual(sets[0].madeBalls, 4)
        XCTAssertEqual(sets[0].formationToken, "gg_break_a")
        XCTAssertEqual(sets[0].formationName, "开球球形 A")
        XCTAssertEqual(sets[0].unitLabel, "局",
                       "unitLabel 丢失=语义错误：「局」被当成「球」（契约 §5.2）")
        XCTAssertEqual(sets[0].passMade, 3)
        XCTAssertEqual(sets[0].passTotal, 10)
        XCTAssertEqual(sets[0].durationSeconds, 612)

        XCTAssertEqual(sets[1].unitLabel, "次")
        XCTAssertNil(sets[1].formationToken, "服务端 null 必须还原成 nil，不得变成空串")
        XCTAssertNil(sets[1].formationName)
        XCTAssertNil(sets[1].durationSeconds, "未采集用时必须仍是 nil，不得变成 0")
    }

    // MARK: - 完成标准 ③：已删除项不复活

    func test_deletedSession_isNotResurrected_whileDeleteItemPending() async throws {
        // 队列推送失败（离线），delete 项留在队列里 —— 这正是竞态窗口。
        SyncQueueManager.shared.backend = FailingSyncBackend()
        let repo = LocalTrainingSessionRepository(context: context)
        let session = try await repo.create(ballType: "chinese8")
        let dto = TrainingSessionDTO(from: session)
        try await repo.delete(session)
        XCTAssertEqual(try localSessions().count, 0, "本地已删除")

        let authState = AuthState()
        authState.login(user: AppUser(id: userId, provider: .apple))
        authState.setCloudSyncEnabled(true)
        await SyncQueueManager.shared.processQueue(authState: authState)
        let stillPending = try context.fetch(
            FetchDescriptor<SyncPendingItem>()
        ).filter { $0.operation == SyncOperation.delete }
        XCTAssertEqual(stillPending.count, 1, "推送失败，delete 项应保留（竞态前提）")

        // 服务端此刻仍持有该条（删除请求没发出去），拉取会把它带回来。
        let records = try serverRecords([dto], updatedAt: [Date(timeIntervalSince1970: 1_770_000_100)])
        SyncRestoreService.shared.backend = MockRestoreBackend(sessions: records)

        let summary = await SyncRestoreService.shared.restore(userId: userId, mode: .full)
        print("[W3-删除竞态] summary=\(summary) 恢复后实体数=\(try localSessions().count)")
        XCTAssertEqual(try localSessions().count, 0, "队列中仍有 delete 项的 clientId 不得被拉回")
        XCTAssertEqual(summary.insertedSessions, 0)
        XCTAssertEqual(summary.skippedSessions, 1)
    }

    func test_deleteSucceeded_thenRestore_doesNotResurrect() async throws {
        // 正常路径：先推（删除成功、队列清空），再拉（服务端已无该条）。
        let mock = MockSuccessSyncBackend()
        SyncQueueManager.shared.backend = mock
        let repo = LocalTrainingSessionRepository(context: context)
        let session = try await repo.create(ballType: "chinese8")
        try await repo.delete(session)

        let authState = AuthState()
        authState.login(user: AppUser(id: userId, provider: .apple))
        await SyncQueueManager.shared.processQueue(authState: authState)
        XCTAssertTrue(try context.fetch(FetchDescriptor<SyncPendingItem>()).isEmpty)

        SyncRestoreService.shared.backend = MockRestoreBackend(sessions: [])
        await SyncRestoreService.shared.restore(userId: userId, mode: .full)
        print("[W3-删除竞态] 推送成功后恢复，实体数=\(try localSessions().count)")
        XCTAssertEqual(try localSessions().count, 0)
    }

    // MARK: - 冲突策略：本地不被远端覆盖

    /// The server has no tombstone feed. Absence is not authority to delete a
    /// saved local copy, even during a full restore (documented scope boundary).
    func testRemoteAbsencePreservesExistingLocalCopy() async throws {
        let original = makeLocalSession(note: "已在本机保存", totalDurationMinutes: 47)
        let id = original.id
        try context.save()
        SyncRestoreService.shared.backend = MockRestoreBackend()
        let result = await SyncRestoreService.shared.restore(userId: userId, mode: .full)
        XCTAssertEqual(result.insertedSessions, 0)
        let reader = ModelContext(container)
        let rows = try reader.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows.first?.id, id)
        XCTAssertEqual(rows.first?.totalDurationMinutes, 47)
        XCTAssertEqual(rows.first?.note, "已在本机保存")
        XCTAssertEqual(rows.first?.ownerKey, OwnerKey.account(userId))
    }

    func test_existingLocalSession_isNotOverwrittenByRemote() async throws {
        let staleDTO = try makeSourceDTO(note: "服务端旧版本", totalDurationMinutes: 1)
        _ = makeLocalSession(
            note: "本地最新心得",
            id: try XCTUnwrap(UUID(uuidString: staleDTO.clientId))
        )
        try context.save()

        // 服务端副本是同一 clientId 的旧版本。
        let records = try serverRecords([staleDTO],
                                        updatedAt: [Date(timeIntervalSince1970: 1_780_000_000)])
        SyncRestoreService.shared.backend = MockRestoreBackend(sessions: records)

        await SyncRestoreService.shared.restore(userId: userId, mode: .full)

        let after = try XCTUnwrap(try localSessions().first)
        print("[W3-冲突] 恢复后 note=\(after.note) 时长=\(after.totalDurationMinutes) " +
              "entries=\(after.drillEntries.count)")
        XCTAssertEqual(try localSessions().count, 1)
        XCTAssertEqual(after.note, "本地最新心得", "本地已有记录不得被服务端副本覆盖")
        XCTAssertEqual(after.totalDurationMinutes, 47)
        XCTAssertEqual(after.drillEntries.count, 1)
    }

    // MARK: - 增量锚点

    func test_incrementalAnchor_usesServerUpdatedAt() async throws {
        let older = Date(timeIntervalSince1970: 1_770_000_100)
        let newer = Date(timeIntervalSince1970: 1_770_009_999)
        let records = try serverRecords(
            [try makeSourceDTO(), try makeSourceDTO()],
            updatedAt: [older, newer]
        )
        let mock = MockRestoreBackend(sessions: records)
        SyncRestoreService.shared.backend = mock

        await SyncRestoreService.shared.restore(userId: userId, mode: .full)
        let stored = SyncRestoreService.shared.anchor(.sessions, userId: userId)
        await SyncRestoreService.shared.restore(userId: userId, mode: .incremental)
        let args = await mock.sessionAfterArgs

        print("[W3-锚点] 锚点=\(String(describing: stored)) 两次调用 after=\(args)")
        XCTAssertNil(args[0], "全量拉取不带 after")
        XCTAssertEqual(stored?.timeIntervalSince1970 ?? 0, newer.timeIntervalSince1970, accuracy: 0.001,
                       "锚点取服务端 updatedAt 的最大值")
        XCTAssertEqual(args[1]?.timeIntervalSince1970 ?? 0, newer.timeIntervalSince1970, accuracy: 0.001,
                       "增量拉取须带上锚点")
    }

    func test_anchorIsPerUser() async throws {
        let records = try serverRecords([try makeSourceDTO()],
                                        updatedAt: [Date(timeIntervalSince1970: 1_770_000_100)])
        SyncRestoreService.shared.backend = MockRestoreBackend(sessions: records)
        await SyncRestoreService.shared.restore(userId: userId, mode: .full)

        let other = SyncRestoreService.shared.anchor(.sessions, userId: "u-other")
        print("[W3-锚点] 另一账号锚点=\(String(describing: other))")
        XCTAssertNil(other, "锚点按账号分键，换号不得沿用（否则新账号历史永远拉不到）")
    }

    func test_fetchFailure_doesNotAdvanceAnchor() async throws {
        SyncRestoreService.shared.backend = MockRestoreBackend(
            errorToThrow: AppError.networkError("网络连接失败")
        )
        let summary = await SyncRestoreService.shared.restore(userId: userId, mode: .full)
        print("[W3-失败] summary=\(summary) 锚点=" +
              "\(String(describing: SyncRestoreService.shared.anchor(.sessions, userId: userId)))")
        XCTAssertTrue(summary.failedSessions)
        XCTAssertTrue(summary.failedAngleTests)
        XCTAssertEqual(summary.insertedSessions, 0)
        XCTAssertNil(SyncRestoreService.shared.anchor(.sessions, userId: userId))
        XCTAssertEqual(try localSessions().count, 0)
    }

    // MARK: - AngleTest 下行

    func test_angleTestRestore_isIdempotentAndPreservesFields() async throws {
        let sessionUUID = UUID()
        let source = AngleTestResult(actualAngle: 33.5, userAngle: 30.25, pocketType: "corner",
                                     quizType: "aimPoint3D", errorMM: -4.5, sessionId: sessionUUID)
        source.date = Date(timeIntervalSince1970: 1_770_000_500)
        let records = try serverAngleRecords([AngleTestDTO(from: source)],
                                             updatedAt: [Date(timeIntervalSince1970: 1_770_000_600)])
        SyncRestoreService.shared.backend = MockRestoreBackend(angleTests: records)

        await SyncRestoreService.shared.restore(userId: userId, mode: .full)
        await SyncRestoreService.shared.restore(userId: userId, mode: .full)

        let restored = try context.fetch(FetchDescriptor<AngleTestResult>())
        print("[W3-角度] 两轮恢复后条数=\(restored.count) quizType=\(restored.first?.quizType ?? "nil") " +
              "errorMM=\(restored.first?.errorMM ?? 0)")
        XCTAssertEqual(restored.count, 1, "同一批拉两次不得翻倍")
        let one = try XCTUnwrap(restored.first)
        XCTAssertEqual(one.id, source.id)
        XCTAssertEqual(one.actualAngle, 33.5, accuracy: 0.0001)
        XCTAssertEqual(one.userAngle, 30.25, accuracy: 0.0001)
        XCTAssertEqual(one.pocketType, "corner")
        XCTAssertEqual(one.quizType, "aimPoint3D")
        XCTAssertEqual(one.errorMM, -4.5, accuracy: 0.0001)
        XCTAssertEqual(one.sessionId, sessionUUID)
        XCTAssertEqual(one.date.timeIntervalSince1970, 1_770_000_500, accuracy: 1.0)
    }

    // MARK: - 日期解码口径（下行的隐性前提）

    func test_apiDateDecoding_acceptsFractionalAndPlainISO8601() throws {
        struct Box: Decodable { let date: Date }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = APIDateCoding.decodingStrategy

        // Mongoose `res.json()` 的实际输出带毫秒；`.iso8601` 策略解不了它。
        let withMillis = try decoder.decode(
            Box.self, from: Data(#"{"date":"2026-08-12T03:00:00.000Z"}"#.utf8))
        let withoutMillis = try decoder.decode(
            Box.self, from: Data(#"{"date":"2026-08-12T03:00:00Z"}"#.utf8))
        print("[W3-日期] 带毫秒=\(withMillis.date) 不带毫秒=\(withoutMillis.date)")
        XCTAssertEqual(withMillis.date.timeIntervalSince1970,
                       withoutMillis.date.timeIntervalSince1970, accuracy: 0.001)

        // 解不了必须抛带 codingPath 的错误，不得静默给默认值（FL-029）。
        XCTAssertThrowsError(
            try decoder.decode(Box.self, from: Data(#"{"date":"not-a-date"}"#.utf8))
        ) { error in
            guard case DecodingError.dataCorrupted(let ctx) = error else {
                return XCTFail("应抛 dataCorrupted，实际 \(error)")
            }
            print("[W3-日期] 非法日期报错 codingPath=\(ctx.codingPath.map(\.stringValue)) " +
                  "debug=\(ctx.debugDescription)")
            XCTAssertEqual(ctx.codingPath.map(\.stringValue), ["date"])
        }
    }
}

// MARK: - 队列侧假后端

/// 推送一律失败（模拟离线），用于制造「delete 项仍在队列」的竞态前提。
private struct FailingSyncBackend: SyncBackend {
    func uploadSession(_ dto: TrainingSessionDTO, accountID: String) async throws {
        throw AppError.networkError("网络连接失败")
    }
    func uploadAngleTest(_ dto: AngleTestDTO, accountID: String) async throws {
        throw AppError.networkError("网络连接失败")
    }
    func deleteSession(clientId: String, accountID: String) async throws {
        throw AppError.networkError("网络连接失败")
    }
}

/// 推送一律成功，用于验证「先推后拉」的正常路径。
private struct MockSuccessSyncBackend: SyncBackend {
    func uploadSession(_ dto: TrainingSessionDTO, accountID: String) async throws {}
    func uploadAngleTest(_ dto: AngleTestDTO, accountID: String) async throws {}
    func deleteSession(clientId: String, accountID: String) async throws {}
}

#if DEBUG && targetEnvironment(simulator)
@MainActor
final class TrainingOwnerIsolationTests: XCTestCase {
    func test_fixtureChangesStayOutOfHostAndRestoreItsIdentityOnExit() throws {
        let host = CurrentOwnerContext.shared
        let original = host.ownerKey
        let suite = "TrainingOwnerIsolation-" + UUID().uuidString
        let preferences = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { preferences.removePersistentDomain(forName: suite) }
        do {
            let restore = CurrentOwnerContext.isolateForTesting(defaults: preferences)
            defer { restore() }
            let fixture = CurrentOwnerContext.shared
            XCTAssertFalse(fixture === host)
            fixture.useAccount(userID: "restore-fixture")
            XCTAssertEqual(CurrentOwnerContext.shared.ownerKey, OwnerKey.account("restore-fixture"))
            XCTAssertEqual(host.ownerKey, original)
            fixture.useGuest()
            XCTAssertEqual(CurrentOwnerContext.shared.ownerKey, fixture.guestOwnerKey)
            XCTAssertEqual(host.ownerKey, original)
        }
        XCTAssertTrue(CurrentOwnerContext.shared === host)
        XCTAssertEqual(CurrentOwnerContext.shared.ownerKey, original)
    }
}
#endif

#if DEBUG && targetEnvironment(simulator)
private actor LessonUploadRecorder: SyncBackend {
    private(set) var sent: [(String, TrainingSessionDTO)] = []
    func uploadSession(_ dto: TrainingSessionDTO, accountID: String) async throws {
        sent.append((accountID, dto))
    }
    func uploadAngleTest(_ dto: AngleTestDTO, accountID: String) async throws { throw URLError(.unsupportedURL) }
    func deleteSession(clientId: String, accountID: String) async throws { throw URLError(.unsupportedURL) }
}

private struct OfflineLessonIdentity: AuthCredentialStore, AuthSessionBackend, InitialProfileImportBackend {
    let hasRefreshToken = false
    func clearAll() {}
    func fetchProfile() async throws -> UserDTO { throw URLError(.unsupportedURL) }
    func logout() async {}
    func importInitialProfile(_ proposal: InitialProfileImport) async throws -> UserDTO { throw URLError(.unsupportedURL) }
}

extension V36W3RestoreSyncTests {
    func test_restore_legacyMissingAndNullFields_preservesOriginalsAndRejectsMalformedUnit() async throws {
        guard restoreOwner != nil, let defaults = self.defaults, let suiteName = self.suiteName,
              defaults !== UserDefaults.standard else {
            return XCTFail("Expected the isolated simulator owner and preferences")
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let owner = CurrentOwnerContext.shared
        XCTAssertEqual(owner.ownerKey, OwnerKey.account(userId))
        let uploads = LessonUploadRecorder()
        SyncQueueManager.shared.backend = uploads

        // Start with the legacy wire format. Encoding today's DTO first would add defaults.
        let missing = UUID(), nulls = UUID()
        let raw = #"""
        [
          {"clientId":"\#(missing.uuidString)","date":"2026-08-06T12:00:00Z",
           "planId":"plan_beginner","lessonId":"plan_beginner.stage03.lesson01","sourceKind":"officialLesson",
           "sourceTitleSnapshot":"旧版首课 · {count}","note":"  慢 slow\n保留空格  ",
           "drillEntries":[{"drillId":"drill_c010","drillNameZh":"旧定杆 · 复练","note":"先瞄準 · 2/15",
             "sets":[{"setNumber":1,"madeBalls":2,"targetBalls":15}]}]},
          {"clientId":"\#(nulls.uuidString)","date":"2026-08-07T12:00:00.000Z","kind":null,
           "sourceTitleSnapshot":null,"sourcePayloadSnapshot":null,"note":null,
           "drillEntries":[{"drillId":"drill_c001","drillNameZh":"原热身","orderIndex":null,
             "note":null,"criteriaText":null,"sets":[{"setNumber":1,"madeBalls":7,"targetBalls":10,
             "unitLabel":null,"durationSeconds":null,"passMade":null,"passTotal":null}]}]}
        ]
        """#
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = APIDateCoding.decodingStrategy
        let records = try decoder.decode([SyncedRecord<TrainingSessionDTO>].self, from: Data(raw.utf8))
        let malformed = raw.replacingOccurrences(of: #""unitLabel":null"#, with: #""unitLabel":42"#)
        XCTAssertThrowsError(try decoder.decode([SyncedRecord<TrainingSessionDTO>].self,
                                                from: Data(malformed.utf8))) { error in
            guard case DecodingError.typeMismatch(_, let detail) = error else {
                return XCTFail("Expected a type mismatch for the malformed unit")
            }
            XCTAssertEqual(detail.codingPath.last?.stringValue, "unitLabel")
        }

        let backend = MockRestoreBackend(sessions: records)
        let restore = SyncRestoreService.shared
        restore.backend = backend
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        for pass in 0...1 {
            let result = await restore.restore(userId: userId, mode: .full, expectedOwnerContext: owner)
            XCTAssertFalse(result.hasFailures)
            XCTAssertEqual(result.insertedSessions, pass == 0 ? 2 : 0)
            XCTAssertEqual(result.skippedSessions, pass == 0 ? 0 : 2)
            let reader = ModelContext(container)
            let rows = try reader.fetch(FetchDescriptor<TrainingSession>())
            XCTAssertEqual(rows.count, 2)
            XCTAssertEqual(Set(rows.map(\.id)), Set([missing, nulls]))
            XCTAssertEqual(try reader.fetchCount(FetchDescriptor<DrillEntry>()), 2)
            XCTAssertEqual(try reader.fetchCount(FetchDescriptor<DrillSet>()), 2)
            XCTAssertEqual(try reader.fetchCount(FetchDescriptor<SyncPendingItem>()), 0)
            for row in rows {
                let first = row.id == missing
                XCTAssertEqual(row.ownerKey, OwnerKey.account(userId))
                XCTAssertEqual(row.kind, TrainingSessionKind.drill)
                let title: String? = first ? "旧版首课 · {count}" : nil
                let sessionNote = first ? "  慢 slow\n保留空格  " : ""
                let drillNote = first ? "先瞄準 · 2/15" : ""
                XCTAssertEqual(row.sourceTitleSnapshot?.data(using: .utf8), title?.data(using: .utf8))
                XCTAssertEqual(Data(row.note.utf8), Data(sessionNote.utf8))
                XCTAssertNil(row.sourcePayloadSnapshot)
                XCTAssertEqual(row.drillEntries.count, 1)
                let entry = try XCTUnwrap(row.drillEntries.first)
                XCTAssertEqual(Data(entry.note.utf8), Data(drillNote.utf8))
                XCTAssertEqual(entry.sets.count, 1)
                let group = try XCTUnwrap(entry.sets.first)
                XCTAssertEqual(group.unitLabel, "球")
                XCTAssertEqual([group.madeBalls, group.targetBalls], first ? [2, 15] : [7, 10])

                let wire = try encoder.encode(TrainingSessionDTO(from: row))
                let dto = try decoder.decode(TrainingSessionDTO.self, from: wire)
                XCTAssertEqual(dto.clientId, row.id.uuidString)
                XCTAssertEqual(dto.kind, TrainingSessionKind.drill)
                XCTAssertEqual(dto.sourceKind, first ? TodayScheduleSourceKind.officialLesson : nil)
                XCTAssertEqual(dto.sourceTitleSnapshot?.data(using: .utf8), title?.data(using: .utf8))
                XCTAssertNil(dto.sourcePayloadSnapshot)
                XCTAssertEqual(dto.lessonId, first ? "plan_beginner.stage03.lesson01" : nil)
                XCTAssertEqual(Data(dto.note.utf8), Data(sessionNote.utf8))
                let drill = try XCTUnwrap(dto.drillEntries.first)
                XCTAssertEqual(drill.drillId, first ? "drill_c010" : "drill_c001")
                XCTAssertEqual(drill.drillNameZh, first ? "旧定杆 · 复练" : "原热身")
                XCTAssertEqual(Data(drill.note.utf8), Data(drillNote.utf8))
                XCTAssertEqual(drill.orderIndex, 0)
                XCTAssertEqual(drill.criteriaText, "")
                let score = try XCTUnwrap(drill.sets.first)
                XCTAssertEqual([score.setNumber, score.madeBalls, score.targetBalls], [1, group.madeBalls, group.targetBalls])
                XCTAssertEqual(score.unitLabel, "球")
                XCTAssertEqual([score.passMade, score.passTotal], [0, 0])
                XCTAssertNil(score.durationSeconds)
                XCTAssertNil(score.formationName)
                XCTAssertNil(score.formationToken)
            }
            XCTAssertFalse(reader.hasChanges)
        }
        let reads = await backend.sessionAfterArgs
        XCTAssertEqual(reads, [nil, nil])
        let sent = await uploads.sent
        XCTAssertTrue(sent.isEmpty)
    }

    // Compare all wire fields, ignoring only SwiftData relationship order and
    // the one intentional score edit. Match the API's whole-second date format.
    private func frozenLessonFields(_ dto: TrainingSessionDTO, made: Int) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let raw = try JSONSerialization.jsonObject(with: encoder.encode(dto))
        var object = try XCTUnwrap(raw as? [String: Any])
        var rows = try XCTUnwrap(object["drillEntries"] as? [[String: Any]])
        rows.sort { ($0["orderIndex"] as? Int ?? -1) < ($1["orderIndex"] as? Int ?? -1) }
        XCTAssertEqual(rows.compactMap { $0["drillId"] as? String }, ["drill_c001", "drill_c010"])
        XCTAssertEqual(rows.compactMap { $0["drillNameZh"] as? String }, ["半台直线球", "定杆停点"])
        XCTAssertEqual(rows.compactMap { $0["note"] as? String }, ["先瞄准", "再出桿 · {count}"])
        for index in rows.indices {
            var sets = try XCTUnwrap(rows[index]["sets"] as? [[String: Any]])
            sets.sort { ($0["setNumber"] as? Int ?? -1) < ($1["setNumber"] as? Int ?? -1) }
            let focus = rows[index]["drillId"] as? String == "drill_c010"
            XCTAssertEqual(sets.compactMap { $0["setNumber"] as? Int }, Array(1...(focus ? 7 : 5)))
            for slot in sets.indices {
                XCTAssertEqual(sets[slot]["unitLabel"] as? String, "球")
                XCTAssertEqual(sets[slot]["targetBalls"] as? Int, focus ? 15 : 10)
                XCTAssertEqual(sets[slot]["madeBalls"] as? Int, focus && slot == 0 ? made : 0)
            }
            if focus, !sets.isEmpty { sets[0]["madeBalls"] = 2 }
            rows[index]["sets"] = sets
        }
        object["drillEntries"] = rows
        return try JSONSerialization.data(withJSONObject: object, options: .sortedKeys)
    }

    func test_firstLesson_legacySnapshotAndMixedNotesThroughCreateAndUpdateQueue() async throws {
        let identity = OfflineLessonIdentity()
        let recorder = LessonUploadRecorder()
        let queue = SyncQueueManager.shared, restore = SyncRestoreService.shared
        queue.backend = recorder
        restore.backend = MockRestoreBackend()
        let account = "local-lesson-" + UUID().uuidString
        let owner = OwnerKey.account(account)
        let auth = AuthState(backend: identity, credentials: identity, defaults: defaults, profileImportBackend: identity)
        defer { defaults.removePersistentDomain(forName: suiteName) }
        auth.login(user: AppUser(id: account, provider: .apple))
        auth.setCloudSyncEnabled(true)
        let access = ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false })
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: "plan_beginner"))
        let lesson = try XCTUnwrap(plan.lessons.first { $0.id == "plan_beginner.stage03.lesson01" })
        let active = UserActivePlan(planId: plan.id, ownerKey: owner)
        active.currentLessonId = lesson.id
        context.insert(active)
        let rows = try TodayTrainingScheduleService(context: context, access: access)
            .addOfficialLessons(plan: plan, lessonIDs: [lesson.id], activePlan: active)
        guard case .added(let item) = try XCTUnwrap(rows.first) else { return XCTFail("Missing lesson") }

        // Use a real schedule but freeze a prior title under the same lesson ID.
        let old = "旧版首课 · {count}"
        var payload = try XCTUnwrap(JSONSerialization.jsonObject(with: item.payloadSnapshot) as? [String: Any])
        var prior = try XCTUnwrap(payload["lesson"] as? [String: Any])
        prior["title"] = old
        payload["lesson"] = prior
        item.sourceTitleSnapshot = old
        item.payloadSnapshot = try JSONSerialization.data(withJSONObject: payload)
        try context.saveTrainingChanges()
        let block = try ScheduledTrainingBlock(item: item)
        let vm = ActiveTrainingViewModel(mode: .scheduled(block), access: access)
        await vm.loadDrills()
        guard vm.drills.map(\.drillId) == ["drill_c001", "drill_c010"],
              vm.drillSetsData.map(\.count) == [5, 7], vm.drillNotes.count == 2 else {
            return XCTFail("Incorrect first lesson")
        }
        let stages: [(CueLanguage, String)] = [(.simplified, "第 1/5 杆"), (.traditional, "第 1/7 桿"), (.english, "Shot 1 of 7")]
        for (language, progress) in stages {
            if language == .traditional { vm.currentDrillIndex = 1 }
            XCTAssertEqual(vm.currentSetProgressText(language: language), progress)
            let title = vm.currentPlanText(language: language).text(lesson.id + "/title", fallback: block.sourceTitle)
            XCTAssertEqual(title, old)
            switch language {
            case .simplified: vm.drillNotes[0] = "先瞄准"
            case .traditional:
                vm.drillSetsData[1][0].madeBalls = 2
                vm.drillNotes[1] = "再出桿 · {count}"
            case .english:
                vm.elapsedSeconds = 125
                vm.endTraining()
                vm.saveTrainingNote("Stop Shots · 2/15")
            }
        }
        await vm.saveTraining(context: context)
        XCTAssertTrue(vm.didSaveSuccessfully, vm.saveError ?? "")
        let reader = ModelContext(container)
        let saved = try XCTUnwrap(reader.fetch(FetchDescriptor<TrainingSession>()).first)
        let id = saved.id
        XCTAssertEqual(saved.ownerKey, owner)
        XCTAssertEqual(saved.planId, plan.id)
        XCTAssertEqual(saved.lessonId, lesson.id)
        XCTAssertEqual(saved.scheduleItemId, item.id)
        XCTAssertEqual(saved.sourceKind, TodayScheduleSourceKind.officialLesson)
        XCTAssertEqual(saved.sourceTitleSnapshot, old)
        XCTAssertEqual(saved.sourcePayloadSnapshot, block.payloadSnapshot)
        XCTAssertEqual(saved.sourceSubtitleSnapshot, block.sourceSubtitle)
        XCTAssertEqual(saved.note, "Stop Shots · 2/15")
        XCTAssertEqual(saved.totalDurationMinutes, 2)
        let frozen = try frozenLessonFields(TrainingSessionDTO(from: saved), made: 2)
        func flush(_ operation: String, sent: Int, made: Int) async throws -> TrainingSessionDTO {
            let queueReader = ModelContext(container)
            let pending = try queueReader.fetch(FetchDescriptor<SyncPendingItem>())
            XCTAssertEqual(pending.map(\.entityId), [id])
            XCTAssertEqual(pending.map(\.ownerKey), [owner])
            XCTAssertEqual(pending.map(\.operation), [operation])
            let result = await queue.processQueue(authState: auth)
            XCTAssertEqual(result.failedItems, 0)
            let uploads = await recorder.sent
            XCTAssertEqual(uploads.count, sent)
            let (destination, dto) = try XCTUnwrap(uploads.last)
            XCTAssertEqual(destination, account)
            XCTAssertEqual(dto.clientId, id.uuidString)
            XCTAssertEqual(try frozenLessonFields(dto, made: made), frozen)
            XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<SyncPendingItem>()), 0)
            return dto
        }
        _ = try await flush(SyncOperation.create, sent: 1, made: 2)
        var draft = TrainingDataDraft(session: saved)
        let row = try XCTUnwrap(draft.entries.firstIndex { $0.drillId == "drill_c010" })
        let first = try XCTUnwrap(draft.entries[row].sets.firstIndex { $0.setNumber == 1 })
        draft.entries[row].sets[first].madeText = "4"
        try await TrainingUtilityStore.saveScores(context: reader, session: saved, draft: draft, isPremium: true)
        let updated = try await flush(SyncOperation.update, sent: 2, made: 4)

        // FL-033: clear only this fixture's training graph in the same memory store.
        let writer = ModelContext(container)
        let stored = try writer.fetch(FetchDescriptor<TrainingSession>())
        guard stored.map(\.id) == [id], let record = stored.first else { return XCTFail("Unexpected sessions") }
        for entry in record.drillEntries {
            for group in entry.sets { writer.delete(group) }
            writer.delete(entry)
        }
        writer.delete(record)
        try writer.saveTrainingChanges()
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 0)
        restore.backend = MockRestoreBackend(sessions: try serverRecords([updated], updatedAt: [Date()]))
        let result = await restore.restore(userId: account, mode: .full)
        XCTAssertFalse(result.hasFailures)
        XCTAssertEqual(result.insertedSessions, 1)
        let reopened = ModelContext(container)
        let restored = try reopened.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(restored.map(\.id), [id])
        let final = try XCTUnwrap(restored.first)
        XCTAssertEqual(final.ownerKey, owner)
        XCTAssertEqual(try frozenLessonFields(TrainingSessionDTO(from: final), made: 4), frozen)
        let labels: [(CueLanguage, String)] = [(.english, "Official plan"), (.traditional, "官方計畫"), (.simplified, "官方计划")]
        for (language, prefix) in labels {
            let link = try XCTUnwrap(TrainingSourceBreadcrumbModel.make(
                sourceKind: final.sourceKind, title: final.sourceTitleSnapshot,
                subtitle: final.sourceSubtitleSnapshot, sourceExists: false, language: language))
            XCTAssertEqual(link.text, prefix + " › 定杆停点与五分点 · 第 1 课 › " + old)
            XCTAssertFalse(link.isNavigable)
        }
        XCTAssertFalse(reopened.hasChanges)
        XCTAssertEqual(try reopened.fetchCount(FetchDescriptor<SyncPendingItem>()), 0)
    }
}
#endif
