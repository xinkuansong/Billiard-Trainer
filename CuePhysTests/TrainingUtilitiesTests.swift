import XCTest
import SwiftData
import SwiftUI
import UIKit
import UserNotifications
@testable import CuePhys

@MainActor
class TrainingUtilitiesTests: XCTestCase {
    func makeTestContainer() throws -> ModelContainer { ModelContainerFactory.makeInMemoryContainer() }

    func testManualPickerIncludesLocalNoonAllDayButNeverTomorrow() throws {
        for (zone, month, day) in [("Asia/Shanghai", 12, 16), ("America/Los_Angeles", 3, 8),
                                   ("America/Los_Angeles", 11, 1)] {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = try XCTUnwrap(TimeZone(identifier: zone))
            let noon = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: 12)))
            let start = calendar.startOfDay(for: noon)
            let tomorrow = try XCTUnwrap(calendar.date(byAdding: .day, value: 1, to: start))
            for hour in [0, 8, 12, 19, 23] {
                let now = try XCTUnwrap(calendar.date(bySettingHour: hour, minute: 0, second: 0, of: noon))
                let limit = ManualTrainingView.dayLimit(now: now, calendar: calendar)
                XCTAssertGreaterThanOrEqual(limit, noon)
                XCTAssertEqual(limit.addingTimeInterval(1), tomorrow)
                XCTAssertTrue(calendar.isDate(limit, inSameDayAs: noon))
            }
        }
    }

    func testLocalJournalSnapshotsMatchOriginalFiltersAndPreserveDirtyFields() throws {
        let container = try makeTestContainer()
        let context = ModelContext(container); context.autosaveEnabled = false
        let owner = "guest:d1-journal", other = "guest:d1-other"
        let now = Date(), calendar = Calendar.current
        let records = (0..<8).map { index -> TrainingSession in
            let session = TrainingSession(ownerKey: index == 7 ? other : owner)
            context.insert(session)
            session.date = calendar.date(byAdding: .minute, value: -index, to: now)!
            session.note = index.isMultiple(of: 2) ? "1. \n2. " : "第\(index)次 English 重心"
            session.sourceTitleSnapshot = " 标题 \(index) "
            session.sourceKind = index == 0 ? nil : "template"
            session.sourceId = UUID().uuidString
            session.sourcePayloadVersion = 1; session.sourcePayloadSnapshot = Data([UInt8(index), 255])
            let entry = DrillEntry(drillId: "d1-\(index)", drillNameZh: "动作\(index)", note: index == 0 ? "保留重心" : "1. ", criteriaText: "冻结标准")
            context.insert(entry); entry.session = session
            return session
        }
        records[6].date = calendar.date(byAdding: .day, value: -1000, to: now)!
        try context.save()
        // Uncommitted changes and a relationship move must remain the visible truth.
        records[0].totalDurationMinutes = 999
        records[1].note = "未保存 English 重心"
        records[2].sourceKind = nil; records[2].planId = UUID().uuidString
        let moved = try XCTUnwrap(records[0].drillEntries.first)
        moved.session = records[1]
        let input = records.filter { $0.ownerKey == owner && $0.kind == "drill" }.sorted { $0.date > $1.date }
        let before = records.map(journalFingerprint)
        let generation = TrainingReadCommit.generation(in: container)

        // The old expression is retained as an oracle, independent of the new helper.
        func originalVisible(_ search: String, premium: Bool) -> [TrainingSession] {
            input.filter { session in
                HistoryAccessController.isAccessible(session, isPremium: premium)
                && TrainingJournalText.hasNotes(session)
                && (search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                    ([session.note, TrainingJournalText.title(session)] + session.drillEntries.flatMap { [$0.note, $0.drillNameZh] })
                    .contains { $0.localizedCaseInsensitiveContains(search.trimmingCharacters(in: .whitespacesAndNewlines)) })
            }
        }
        for premium in [false, true] {
            for search in ["", "  \n", " english ", "重心", "动作", "不存在"] {
                let expected = originalVisible(search, premium: premium)
                let actual = TrainingJournalText.visibleSessions(input, search: search, isPremium: premium)
                XCTAssertEqual(actual.map(journalFingerprint), expected.map(journalFingerprint))
                let actualDays = TrainingJournalText.days(actual, calendar: calendar)
                let expectedDays = TrainingJournalText.days(expected, calendar: calendar)
                XCTAssertEqual(actualDays.map(\.date), expectedDays.map(\.date))
                XCTAssertEqual(actualDays.map { $0.sessions.map(journalFingerprint) }, expectedDays.map { $0.sessions.map(journalFingerprint) })
            }
        }
        let retained: Set<UUID> = [records[0].id]
        let expectedDay = input.filter {
            calendar.isDate($0.reportingDate, inSameDayAs: now)
            && HistoryAccessController.isAccessible($0, isPremium: true)
            && (TrainingJournalText.hasNotes($0) || retained.contains($0.id))
        }.sorted { $0.reportingDate > $1.reportingDate }
        let actualDay = TrainingJournalText.dayRecords(input, day: now, isPremium: true, retainedIDs: retained, calendar: calendar)
        XCTAssertEqual(actualDay.map(journalFingerprint), expectedDay.map(journalFingerprint))
        let drafts = TrainingJournalText.editingDrafts(actualDay)
        for record in actualDay {
            XCTAssertEqual(drafts[record.id]?.sessionID, record.id)
            XCTAssertEqual(drafts[record.id]?.note, record.note)
            XCTAssertEqual(drafts[record.id]?.entryNotes, Dictionary(uniqueKeysWithValues: record.drillEntries.map { ($0.id, $0.note) }))
        }
        XCTAssertEqual(records.map(journalFingerprint), before)
        XCTAssertTrue(context.hasChanges)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), generation)
        let beforeReader = ModelContext(container)
        let storedBefore = try XCTUnwrap(beforeReader.fetch(FetchDescriptor<TrainingSession>()).first { $0.id == records[0].id })
        XCTAssertEqual(storedBefore.totalDurationMinutes, 0)
        try context.save()
        let afterReader = ModelContext(container)
        let storedAfter = try XCTUnwrap(afterReader.fetch(FetchDescriptor<TrainingSession>()).first { $0.id == records[0].id })
        XCTAssertEqual(storedAfter.totalDurationMinutes, 999)
    }

    func testTemplateCountsKeepInvalidIDsLegacyFallbackAndDirtyInputs() throws {
        let container = try makeTestContainer()
        let context = ModelContext(container)
        defer { withExtendedLifetime(container) { } }
        context.autosaveEnabled = false
        let owner = "guest:d1-template", templateID = UUID()
        let records = (0..<7).map { index -> TrainingSession in
            let record = TrainingSession(ownerKey: index == 5 ? "guest:foreign" : owner)
            context.insert(record)
            record.planId = templateID.uuidString
            record.sourceKind = index == 0 ? nil : TodayScheduleSourceKind.template
            record.sourceId = templateID.uuidString
            if index != 4 {
                let entry = DrillEntry(drillId: "d1", drillNameZh: "动作")
                context.insert(entry); entry.session = record
            }
            return record
        }
        records[2].sourceId = "invalid-uuid"
        records[3].kind = TrainingSessionKind.tool
        records[6].sourceKind = "official"
        try context.save()
        let input = records + [records[0]]
        XCTAssertEqual(TemplatePracticeCounts.make(sessions: input, ownerKey: owner), [templateID: 2])
        records[1].sourceId = "unsaved-invalid-uuid"
        records[1].totalDurationMinutes = 999
        let before = records.map(journalFingerprint)
        // Each old card read the same helper. Sharing that dictionary must retain
        // the original per-card output and plan order, including zero-count cards.
        let orderedPlans = [UUID(), templateID, UUID()]
        let original = orderedPlans.map { TemplatePracticeCounts.make(sessions: input, ownerKey: owner)[$0, default: 0] }
        let once = TemplatePracticeCounts.make(sessions: input, ownerKey: owner)
        XCTAssertEqual(orderedPlans.map { once[$0, default: 0] }, original)
        XCTAssertEqual(original, [0, 1, 0])
        XCTAssertEqual(records.map(journalFingerprint), before)
        XCTAssertTrue(context.hasChanges)
    }

    /// Covers every stored scalar in the session plus the entry fields consumed by
    /// these views; array ordering, identity and relationship owner are compared too.
    private func journalFingerprint(_ session: TrainingSession) -> [String] {
        var result = [session.ownerKey, session.id.uuidString, String(session.date.timeIntervalSinceReferenceDate),
                      String(session.reportingDate.timeIntervalSinceReferenceDate), session.ballType,
                      String(session.totalDurationMinutes), session.note, session.kind]
        result += [session.planId, session.scheduleItemId?.uuidString, session.sourceKind, session.sourceId,
                   session.sourceParentId, session.sourceTitleSnapshot, session.sourceSubtitleSnapshot,
                   session.sourcePayloadVersion.map(String.init), session.sourcePayloadSnapshot?.base64EncodedString(),
                   session.progressRole, session.lessonId].map { String(reflecting: $0) }
        for entry in session.drillEntries {
            result += [entry.id.uuidString, entry.drillId, entry.drillNameZh, String(entry.orderIndex), entry.note,
                       entry.criteriaText, String(reflecting: entry.session?.id), String(reflecting: entry.sets.map(\.id))]
        }
        return result
    }

    #if DEBUG
    func testActualPageContentEvaluationsAggregateOncePerScope() async throws {
        let container = try makeTestContainer(), context = container.mainContext
        context.autosaveEnabled = false
        let owner = "guest:d1-host", foreignOwner = "guest:d1-host-other", now = Date()
        let plans = (0..<8).map { index -> CustomPlan in
            let plan = CustomPlan(name: "局部快照 \(index)", sessionsPerWeek: 3, ownerKey: owner)
            context.insert(plan); return plan
        }
        for index in 0..<12 {
            let session = TrainingSession(ownerKey: index == 11 ? foreignOwner : owner)
            session.date = now.addingTimeInterval(Double(-index * 60)); session.note = "第 \(index) 次心得"
            session.sourceKind = "template"; session.sourceId = plans[index % plans.count].id.uuidString
            context.insert(session)
            let entry = DrillEntry(drillId: "d1-host", drillNameZh: "真实宿主动作", note: "保持停顿")
            context.insert(entry); entry.session = session
        }
        try context.save()
        let subscription = SubscriptionManager(entitlementLoader: { [] }, listenForUpdates: false, useDebugOverrides: false)
        let router = AppRouter()
        let planProbe = TrainingDerivedWorkProbe()
        try await assertHostedWork(NavigationStack { PlanListView(ownerKey: owner) }
            .environmentObject(subscription).environment(router).modelContainer(container)
            .environment(\.trainingDerivedWorkProbe, planProbe), probe: planProbe,
            scope: "planList.customPlans", operations: ["templateCounts"], expectedInputs: 11)

        let notesProbe = TrainingDerivedWorkProbe()
        try await assertHostedWork(NavigationStack { TrainingNotesView(ownerKey: owner) }
            .environmentObject(subscription).modelContainer(container)
            .environment(\.trainingDerivedWorkProbe, notesProbe), probe: notesProbe,
            scope: "journal.list", operations: ["journalVisible"], expectedInputs: 11)

        let detailProbe = TrainingDerivedWorkProbe()
        try await assertHostedWork(NavigationStack { TrainingNotesView.detailForDiagnostics(ownerKey: owner, day: now) }
            .environmentObject(subscription).modelContainer(container)
            .environment(\.trainingDerivedWorkProbe, detailProbe), probe: detailProbe,
            scope: "journal.detail", operations: ["journalRecords"], expectedInputs: 11)

        let suite = "D1-goal-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let profile = OwnerProfileStore(ownerKey: owner, defaults: defaults)
        let auth = AuthState(credentials: D1EmptyCredentials(), defaults: defaults, ownerContext: CurrentOwnerContext(defaults: defaults))
        let goalProbe = TrainingDerivedWorkProbe()
        try await assertHostedWork(NavigationStack { TrainingGoalView(ownerKey: owner, profile: profile) }
            .environmentObject(auth).modelContainer(container)
            .environment(\.trainingDerivedWorkProbe, goalProbe), probe: goalProbe,
            scope: "goal.progress", operations: ["goalWeekDays", "goalMonthDays"], expectedInputs: 11)
    }

    private func assertHostedWork<Content: View>(_ content: Content, probe: TrainingDerivedWorkProbe,
                                                 scope: String, operations: [String], expectedInputs: Int) async throws {
        let host = UIHostingController(rootView: content)
        let window = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows).first(where: \.isKeyWindow))
        host.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        window.addSubview(host.view)
        defer { host.view.removeFromSuperview() }
        host.view.layoutIfNeeded()
        for _ in 0..<300 {
            if probe.scopes.contains(where: { $0.name == scope && ($0.inputs[operations[0]] ?? 0) >= expectedInputs }) { break }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        let actual = probe.scopes.filter { $0.name == scope && ($0.inputs[operations[0]] ?? 0) > 0 }
        XCTAssertFalse(actual.isEmpty, "The actual page must execute its aggregate on the owned Query")
        for evaluation in actual {
            for operation in operations {
                XCTAssertEqual(evaluation.calls[operation], 1, "\(scope) evaluation \(evaluation.id)")
                XCTAssertEqual(evaluation.inputs[operation], expectedInputs)
            }
        }
        let attachment = XCTAttachment(data: try JSONEncoder().encode(probe.scopes), uniformTypeIdentifier: "public.json")
        attachment.name = "D1-actual-content-" + scope; attachment.lifetime = .keepAlways; add(attachment)
    }

    private struct D1EmptyCredentials: AuthCredentialStore {
        var hasRefreshToken: Bool { false }
        func clearAll() { }
    }
    #endif

    private func assertThrowsAsync(file: StaticString = #filePath, line: UInt = #line,
                                   _ action: () async throws -> Void) async {
        do { try await action(); XCTFail("Expected save to fail", file: file, line: line) }
        catch { }
    }

    func testStaleScoreDraftCannotOverwriteAnotherSetWithTheSameIDs() async throws {
        let container = try makeTestContainer()
        let context = ModelContext(container)
        context.autosaveEnabled = false
        let session = TrainingSession(ownerKey: CurrentOwnerContext.shared.ownerKey)
        context.insert(session)
        let entry = DrillEntry(drillId: "frozen", drillNameZh: "原动作", criteriaText: "原标准")
        context.insert(entry)
        entry.session = session
        for number in 1...2 {
            let set = DrillSet(setNumber: number, targetBalls: 15, madeBalls: 2,
                               formationToken: "a", formationName: "旧球形")
            context.insert(set)
            set.entry = entry
        }
        try context.saveTrainingChanges()
        var first = TrainingDataDraft(session: session, formationProvider: { _ in [] })
        var stale = first
        stale.entries[0].sets[1].madeText = "8"
        first.entries[0].sets[0].madeText = "4"
        first.entries[0].sets[0].durationText = "31"
        first.entries[0].sets[0].formationToken = "b"
        first.entries[0].sets[0].formationName = "新球形"
        try await TrainingUtilityStore.saveScores(context: context, session: session, draft: first, isPremium: true)
        let revision = TrainingReadCommit.generation(in: container)
        do {
            try await TrainingUtilityStore.saveScores(context: context, session: session, draft: stale, isPremium: true)
            XCTFail("The second draft must not undo changes to the first set")
        } catch is TrainingUtilityStore.ScoresChanged {}
        XCTAssertEqual(stale.entries[0].sets[1].madeText, "8")
        XCTAssertEqual(TrainingReadCommit.generation(in: container), revision)
        let reader = ModelContext(container)
        XCTAssertEqual(try reader.fetchCount(FetchDescriptor<SyncPendingItem>()), 1)
        let stored = try XCTUnwrap(reader.fetch(FetchDescriptor<TrainingSession>()).first)
        let sets = try XCTUnwrap(stored.drillEntries.first).sets.sorted { $0.setNumber < $1.setNumber }
        XCTAssertEqual(sets.map(\.madeBalls), [4, 2])
        XCTAssertEqual(sets.first?.durationSeconds, 31)
        XCTAssertEqual(sets.first?.formationToken, "b")
        XCTAssertEqual(sets.first?.formationName, "新球形")
        var reopened = TrainingDataDraft(session: stored, formationProvider: { _ in [] })
        reopened.entries[0].sets[1].madeText = "8"
        try await TrainingUtilityStore.saveScores(context: reader, session: stored, draft: reopened, isPremium: true)
        XCTAssertEqual(sets.map(\.madeBalls), [4, 8])
    }

    func testScoreFailureAndDeleteFailurePreserveUnrelatedDraftAndFrozenMetadata() async throws {
        let container = try makeTestContainer(), owner = CurrentOwnerContext.shared.ownerKey
        let context = ModelContext(container); context.autosaveEnabled = false
        let record = TrainingSession(ownerKey: owner), unrelated = TrainingSession(ownerKey: owner)
        context.insert(record); context.insert(unrelated)
        let entry = DrillEntry(drillId: "frozen", drillNameZh: "历史动作", criteriaText: "历史标准")
        context.insert(entry); entry.session = record
        let set = DrillSet(setNumber: 1, targetBalls: 10, madeBalls: 3)
        context.insert(set); set.entry = entry
        record.sourcePayloadSnapshot = Data([0, 1, 255]); record.note = "历史心得"
        try context.saveTrainingChanges()
        unrelated.note = "未提交的新训练草稿"
        var draft = TrainingDataDraft(session: record, formationProvider: { _ in [] })
        draft.entries[0].sets[0].madeText = "7"
        let before = TrainingReadCommit.generation(in: container)
        await assertThrowsAsync { try await TrainingUtilityStore.saveScores(context: context, session: record,
            draft: draft, isPremium: true, save: { _ in XCTAssertFalse(Thread.isMainThread); throw CocoaError(.fileWriteOutOfSpace) }) }
        XCTAssertEqual(set.madeBalls, 3); XCTAssertEqual(unrelated.note, "未提交的新训练草稿")
        XCTAssertEqual(TrainingReadCommit.generation(in: container), before)
        let failing = LocalTrainingSessionRepository(context: context, persist: { _ in throw CocoaError(.fileWriteOutOfSpace) })
        do { try await failing.delete(record); XCTFail("Delete failure must propagate") } catch { }
        XCTAssertEqual(unrelated.note, "未提交的新训练草稿")
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 2)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<SyncPendingItem>()), 0)
        try await TrainingUtilityStore.saveScores(context: context, session: record, draft: draft, isPremium: true,
            save: { writer in XCTAssertFalse(Thread.isMainThread); try writer.save() })
        let reader = ModelContext(container)
        let stored = try XCTUnwrap(reader.fetch(FetchDescriptor<TrainingSession>()).first { $0.id == record.id })
        XCTAssertEqual(stored.drillEntries.first?.sets.first?.madeBalls, 7)
        XCTAssertEqual(stored.drillEntries.first?.drillNameZh, "历史动作")
        XCTAssertEqual(stored.drillEntries.first?.criteriaText, "历史标准")
        XCTAssertEqual(stored.sourcePayloadSnapshot, Data([0, 1, 255])); XCTAssertEqual(stored.note, "历史心得")
        XCTAssertEqual(try reader.fetch(FetchDescriptor<TrainingSession>()).first { $0.id == unrelated.id }?.note, "")
        XCTAssertEqual(unrelated.note, "未提交的新训练草稿")
        try await LocalTrainingSessionRepository(context: context).delete(record)
        let fresh = ModelContext(container)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<TrainingSession>()), 1)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<DrillEntry>()), 0)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<DrillSet>()), 0)
        XCTAssertTrue(try fresh.fetch(FetchDescriptor<SyncPendingItem>()).contains { $0.entityId == record.id && $0.operation == SyncOperation.delete })
        XCTAssertEqual(unrelated.note, "未提交的新训练草稿")
        // A later foreground transaction must not traverse invalidated score
        // objects left dirty by publication of the earlier background edit.
        try await TrainingWriteAdmission.perform(in: container) { try context.saveTrainingChanges() }
        let continued = ModelContext(container)
        XCTAssertEqual(try continued.fetchCount(FetchDescriptor<TrainingSession>()), 1)
        XCTAssertEqual(try continued.fetchCount(FetchDescriptor<DrillEntry>()), 0)
        XCTAssertEqual(try continued.fetchCount(FetchDescriptor<DrillSet>()), 0)
        XCTAssertEqual(try continued.fetch(FetchDescriptor<TrainingSession>()).first?.note, "未提交的新训练草稿")
    }

    func testManualCreatesOneOwnedSessionAndQueueWithoutScoresOrProgress() async throws {
        let container = try makeTestContainer()
        let owner = CurrentOwnerContext.shared.ownerKey
        try await TrainingUtilityStore.saveManual(context: container.mainContext, ownerKey: owner, date: Date(), minutes: 45,
                                            ballType: "chinese8", content: " 定杆练习 ", note: "出杆保持平稳")
        let reader = ModelContext(container)
        let session = try XCTUnwrap(try reader.fetch(FetchDescriptor<TrainingSession>()).first)
        XCTAssertEqual(session.ownerKey, owner)
        XCTAssertEqual(session.sourceTitleSnapshot, "定杆练习")
        XCTAssertEqual(session.totalDurationMinutes, 45)
        XCTAssertTrue(session.isManualTraining)
        XCTAssertTrue(session.drillEntries.isEmpty)
        XCTAssertNil(session.planId)
        XCTAssertNil(session.scheduleItemId)
        XCTAssertNil(session.progressRole)
        XCTAssertEqual(try reader.fetch(FetchDescriptor<SyncPendingItem>()).map(\.operation), [SyncOperation.create])
        XCTAssertEqual(TrainingGoalMetrics.daysTrained([session], since: Calendar.current.startOfDay(for: Date()), calendar: .current), 1)
        let source = try JSONDecoder().decode(ManualTrainingSource.self, from: XCTUnwrap(session.sourcePayloadSnapshot))
        XCTAssertEqual(source.day, Calendar.current.component(.day, from: Date()))
    }

    func testInvalidManualAndOwnerMismatchLeaveNoRows() async throws {
        let container = try makeTestContainer()
        for (owner, minutes, title) in [(CurrentOwnerContext.shared.ownerKey, 0, "练球"), (CurrentOwnerContext.shared.ownerKey, 30, "  "), ("guest:other", 30, "练球")] {
            await assertThrowsAsync { try await TrainingUtilityStore.saveManual(context: container.mainContext, ownerKey: owner,
                date: Date(), minutes: minutes, ballType: "chinese8", content: title, note: "") }
        }
        XCTAssertTrue(try container.mainContext.fetch(FetchDescriptor<TrainingSession>()).isEmpty)
        XCTAssertTrue(try container.mainContext.fetch(FetchDescriptor<SyncPendingItem>()).isEmpty)
    }

    func testManualEditPreservesIdentityAndDoesNotCreateSecondSession() async throws {
        let container = try makeTestContainer()
        let owner = CurrentOwnerContext.shared.ownerKey
        try await TrainingUtilityStore.saveManual(context: container.mainContext, ownerKey: owner, date: Date(), minutes: 30,
                                            ballType: "chinese8", content: "定杆", note: "")
        let session = try XCTUnwrap(try ModelContext(container).fetch(FetchDescriptor<TrainingSession>()).first)
        try await TrainingUtilityStore.saveManual(context: container.mainContext, ownerKey: owner, existing: session, date: Date(), minutes: 60,
                                            ballType: "nineBall", content: "走位", note: "先看线路")
        let rows = try ModelContext(container).fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(rows.count, 1)
        XCTAssertEqual(rows.first?.id, session.id)
        XCTAssertEqual(rows.first?.totalDurationMinutes, 60)
    }

    func testFailedSaveAndRetryAreAtomicAndIdempotent() async throws {
        enum Expected: Error { case diskFull }
        let container = try makeTestContainer()
        let owner = CurrentOwnerContext.shared.ownerKey
        let id = UUID()
        await assertThrowsAsync { try await TrainingUtilityStore.saveManual(context: container.mainContext, ownerKey: owner,
            date: Date(), minutes: 30, ballType: "chinese8", content: "直线球", note: "", recordID: id,
            save: { _ in XCTAssertFalse(Thread.isMainThread); throw Expected.diskFull }) }
        XCTAssertTrue(try ModelContext(container).fetch(FetchDescriptor<TrainingSession>()).isEmpty)
        XCTAssertTrue(try ModelContext(container).fetch(FetchDescriptor<SyncPendingItem>()).isEmpty)
        for _ in 0..<2 {
            try await TrainingUtilityStore.saveManual(context: container.mainContext, ownerKey: owner,
                date: Date(), minutes: 30, ballType: "chinese8", content: "直线球", note: "", recordID: id)
        }
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 1)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<SyncPendingItem>()), 1)
    }

    func testManualStatisticsAndSyncPayloadDoNotInventScores() async throws {
        let container = try makeTestContainer()
        try await TrainingUtilityStore.saveManual(context: container.mainContext, ownerKey: CurrentOwnerContext.shared.ownerKey,
            date: Date(), minutes: 30, ballType: "chinese8", content: "定杆", note: "注意停顿")
        let session = try XCTUnwrap(try ModelContext(container).fetch(FetchDescriptor<TrainingSession>()).first)
        let vm = StatisticsViewModel()
        vm.sessions = [session]
        XCTAssertEqual(vm.totalDurationMinutes, 30)
        XCTAssertFalse(vm.hasDrillScores)
        XCTAssertTrue(vm.categorySuccessRates.isEmpty)
        XCTAssertTrue(vm.trainingDaysBreakdown.isEmpty)
        let dto = TrainingSessionDTO(from: session)
        let decoded = try JSONDecoder().decode(TrainingSessionDTO.self, from: JSONEncoder().encode(dto))
        XCTAssertEqual(decoded.sourceKind, "manualTraining")
        XCTAssertEqual(decoded.sourceTitleSnapshot, "定杆")
        XCTAssertEqual(decoded.sourcePayloadSnapshot, session.sourcePayloadSnapshot)
    }

    func testNoteFailureRestoresTextAndRetryQueuesUpdate() async throws {
        enum Expected: Error { case diskFull }
        let container = try makeTestContainer()
        let context = container.mainContext
        context.autosaveEnabled = false
        let session = TrainingSession(ownerKey: CurrentOwnerContext.shared.ownerKey)
        let unrelated = TrainingSession(ownerKey: CurrentOwnerContext.shared.ownerKey)
        session.note = "原心得"
        context.insert(session); context.insert(unrelated)
        try context.save()
        unrelated.note = "尚未保存的其他训练草稿"
        await assertThrowsAsync { try await TrainingUtilityStore.saveNote(context: context, session: session, entryID: nil,
            text: "新心得", isPremium: false, save: { _ in XCTAssertFalse(Thread.isMainThread); throw Expected.diskFull }) }
        XCTAssertEqual(session.note, "原心得")
        XCTAssertEqual(unrelated.note, "尚未保存的其他训练草稿")
        XCTAssertTrue(try context.fetch(FetchDescriptor<SyncPendingItem>()).isEmpty)
        try await TrainingUtilityStore.saveNote(context: context, session: session, entryID: nil, text: "新心得", isPremium: false)
        XCTAssertEqual(session.note, "新心得")
        let unrelatedID = unrelated.id
        let fresh = ModelContext(container)
        XCTAssertEqual(try fresh.fetch(FetchDescriptor<TrainingSession>(predicate: #Predicate { $0.id == unrelatedID })).first?.note, "")
        XCTAssertEqual(unrelated.note, "尚未保存的其他训练草稿")
        XCTAssertEqual(try context.fetch(FetchDescriptor<SyncPendingItem>()).count, 1)
        session.date = Calendar.current.date(byAdding: .day, value: -90, to: Date())!
        await assertThrowsAsync { try await TrainingUtilityStore.saveNote(context: context, session: session, entryID: nil, text: "超期", isPremium: false) }
        XCTAssertEqual(session.note, "新心得")
    }

    func testJournalBatchFailureAndRetryPreserveWholeDay() async throws {
        enum Expected: Error { case diskFull }
        let container = try makeTestContainer()
        let context = container.mainContext
        let owner = CurrentOwnerContext.shared.ownerKey
        let a = TrainingSession(ownerKey: owner), b = TrainingSession(ownerKey: owner)
        let entry = DrillEntry(drillId: "test", drillNameZh: "五分点", note: "动作原文")
        a.note = "上午原文"; b.note = "晚上原文"
        a.drillEntries = [entry]
        context.insert(a); context.insert(b); try context.save()
        let drafts = [TrainingJournalDraft(sessionID: a.id, note: "上午修改", entryNotes: [entry.id: "动作修改"]),
                      TrainingJournalDraft(sessionID: b.id, note: "晚上修改", entryNotes: [:])]
        await assertThrowsAsync { try await TrainingUtilityStore.saveJournal(context: context, ownerKey: owner, drafts: drafts,
            isPremium: false, save: { _ in XCTAssertFalse(Thread.isMainThread); throw Expected.diskFull }) }
        XCTAssertEqual(a.note, "上午原文"); XCTAssertEqual(entry.note, "动作原文"); XCTAssertEqual(b.note, "晚上原文")
        let reader = ModelContext(container)
        XCTAssertEqual(Set(try reader.fetch(FetchDescriptor<TrainingSession>()).map(\.note)), ["上午原文", "晚上原文"])
        XCTAssertTrue(try reader.fetch(FetchDescriptor<SyncPendingItem>()).isEmpty)
        try await TrainingUtilityStore.saveJournal(context: context, ownerKey: owner, drafts: drafts, isPremium: false)
        XCTAssertEqual(a.note, "上午修改"); XCTAssertEqual(entry.note, "动作修改"); XCTAssertEqual(b.note, "晚上修改")
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<SyncPendingItem>()), 2)
        try await TrainingUtilityStore.saveJournal(context: context, ownerKey: owner, drafts: drafts, isPremium: false)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<SyncPendingItem>()), 2)
        let fresh = try XCTUnwrap(try ModelContext(container).fetch(FetchDescriptor<TrainingSession>()).first { $0.id == a.id })
        XCTAssertEqual(fresh.drillEntries.first?.note, "动作修改")
    }

    func testJournalValidationPreventsPartialWrites() async throws {
        let container = try makeTestContainer()
        let context = container.mainContext, owner = CurrentOwnerContext.shared.ownerKey
        let session = TrainingSession(ownerKey: owner)
        session.note = "原文"; context.insert(session); try context.save()
        let valid = TrainingJournalDraft(sessionID: session.id, note: "修改", entryNotes: [:])
        let missing = TrainingJournalDraft(sessionID: UUID(), note: "缺失", entryNotes: [:])
        await assertThrowsAsync { try await TrainingUtilityStore.saveJournal(context: context, ownerKey: owner, drafts: [valid, missing], isPremium: false) }
        await assertThrowsAsync { try await TrainingUtilityStore.saveJournal(context: context, ownerKey: "guest:other", drafts: [valid], isPremium: false) }
        let wrongEntry = TrainingJournalDraft(sessionID: session.id, note: "修改", entryNotes: [UUID(): "失效"])
        await assertThrowsAsync { try await TrainingUtilityStore.saveJournal(context: context, ownerKey: owner, drafts: [wrongEntry], isPremium: false) }
        session.date = Calendar.current.date(byAdding: .day, value: -90, to: Date())!; try context.save()
        await assertThrowsAsync { try await TrainingUtilityStore.saveJournal(context: context, ownerKey: owner, drafts: [valid], isPremium: false) }
        XCTAssertEqual(session.note, "原文")
        XCTAssertTrue(try context.fetch(FetchDescriptor<SyncPendingItem>()).isEmpty)
    }

    func testJournalGroupingAndPlaceholderNotes() throws {
        XCTAssertEqual(TrainingJournalText.readable("1. \n2.\n 3、 "), "")
        XCTAssertEqual(TrainingJournalText.readable("1. 放慢出杆\n2. \n\n3. 保持停顿"), "1. 放慢出杆\n\n3. 保持停顿")
        XCTAssertEqual(TrainingJournalText.readable("1\n2.5\n2026.09.10"), "1\n2.5\n2026.09.10")
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        // iOS17 requires a registered model for relationship access. The journal
        // consumes persisted models in production; retain that contract in this fixture.
        let container = try makeTestContainer()
        let context = ModelContext(container)
        defer { withExtendedLifetime(container) {} }
        let a = TrainingSession(), b = TrainingSession(), c = TrainingSession()
        [a, b, c].forEach { context.insert($0) }
        a.date = calendar.date(from: DateComponents(year: 2026, month: 9, day: 9, hour: 10))!
        b.date = calendar.date(from: DateComponents(year: 2026, month: 9, day: 9, hour: 20))!
        c.date = calendar.date(from: DateComponents(year: 2026, month: 9, day: 8, hour: 23))!
        let days = TrainingJournalText.days([a, c, b], calendar: calendar)
        XCTAssertEqual(days.count, 2); XCTAssertEqual(days[0].sessions.map(\.id), [b.id, a.id])
        a.note = "1. "; XCTAssertFalse(TrainingJournalText.hasNotes(a))
        a.drillEntries = [DrillEntry(drillId: "test", drillNameZh: "五分点", note: "有内容")]
        XCTAssertTrue(TrainingJournalText.hasNotes(a)); XCTAssertEqual(a.note, "1. ")
    }

    func testWeeklyReminderLocalizedRequestsKeepIdentityAndTiming() async throws {
        let brand = AppMetadata.displayName
        var cases: [(CueLanguage, String, String)] = [
            (.simplified, "今天练一会儿球吧", "打开 \(brand)，继续完成你的每周训练目标。")
        ]
        #if DEBUG
        cases += [
            (.traditional, "今天來練一下球吧", "開啟 \(brand)，繼續朝本週的訓練目標邁進。"),
            (.english, "Time for some pool practice", "Open \(brand) to work toward your weekly practice goal.")
        ]
        #endif
        let base = SystemTrainingReminderCenter.requestIdentifier
        let old = SystemTrainingReminderCenter.legacyRequestIdentifier
        let ids = [old, old + ".2", base + ".4", base + ".7"]
        for (language, title, body) in cases {
            let fresh = SystemTrainingReminderCenter.notificationContent(language: language)
            XCTAssertEqual(fresh.title, title)
            XCTAssertEqual(fresh.body, body)
            XCTAssertNotNil(fresh.sound)
            let content = UNMutableNotificationContent()
            content.title = "old"
            content.threadIdentifier = "training"
            content.userInfo = ["source": "original"]
            content.sound = .default
            let pending = (ids + ["cuephys.rest.other", base + ".10"]).enumerated().map { index, id in
                let date = DateComponents(hour: 19, minute: 25, weekday: [nil, 2, 4, 7, 1, 2][index])
                return UNNotificationRequest(identifier: id, content: content,
                                             trigger: UNCalendarNotificationTrigger(dateMatching: date, repeats: true))
            }
            var updates: [UNNotificationRequest] = []
            try await SystemTrainingReminderCenter.refreshLanguage(language, in: pending) { updates.append($0) }
            XCTAssertEqual(updates.map(\.identifier), ids)
            for (original, updated) in zip(pending, updates) {
                XCTAssertEqual(updated.content.title, title)
                XCTAssertEqual(updated.content.body, body)
                XCTAssertEqual(updated.content.threadIdentifier, "training")
                XCTAssertEqual(updated.content.userInfo["source"] as? String, "original")
                XCTAssertNotNil(updated.content.sound)
                let trigger = try XCTUnwrap(updated.trigger as? UNCalendarNotificationTrigger)
                XCTAssertTrue(trigger.repeats)
                XCTAssertEqual(trigger.dateComponents,
                               (original.trigger as? UNCalendarNotificationTrigger)?.dateComponents)
            }
            try await SystemTrainingReminderCenter.refreshLanguage(language, in: updates) { _ in
                XCTFail("An unchanged request must not be enqueued again")
            }
        }
    }

    func testWeeklyReminderPartialFailureRestoresChangedRequests() async throws {
        enum Failure: Error { case injected }
        let requests = [2, 4, 6].map { day in
            let content = UNMutableNotificationContent()
            content.title = "old"
            return UNNotificationRequest(
                identifier: "\(SystemTrainingReminderCenter.requestIdentifier).\(day)", content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: 8, weekday: day), repeats: true))
        }
        var calls: [UNNotificationRequest] = []
        do {
            try await SystemTrainingReminderCenter.refreshLanguage(.simplified, in: requests) { request in
                calls.append(request)
                if calls.count == 2 { throw Failure.injected }
            }
            XCTFail("Expected the add failure")
        } catch { XCTAssertTrue(error is Failure) }
        XCTAssertEqual(calls.map(\.identifier), [requests[0], requests[1], requests[0]].map(\.identifier))
        XCTAssertEqual(calls.last?.content.title, "old")
    }

    func testWeeklyReminderRefreshNeverPromptsOrEnables() async throws {
        let suite = "weekly-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = UserPreferences(defaults: defaults)
        let center = UtilityReminderMock()
        let scheduler = TrainingReminderScheduler(center: center, preferences: prefs, language: { .english })
        prefs.persistReminder(enabled: false)
        await scheduler.refreshLanguage()
        XCTAssertTrue(center.refreshed.isEmpty)
        prefs.persistReminder(enabled: true)
        for status in [TrainingReminderAuthorization.notDetermined, .denied] {
            center.status = status
            await scheduler.refreshLanguage()
            XCTAssertTrue(center.refreshed.isEmpty)
            XCTAssertTrue(prefs.reminderEnabled)
        }
        center.status = .allowed
        await scheduler.refreshLanguage()
        XCTAssertEqual(center.refreshed, [.english])
        XCTAssertFalse(center.cancelled)
        XCTAssertEqual(center.schedules, 0)
        XCTAssertEqual(center.prompts, 0)
        let invalid = await scheduler.enable(at: .now, weekdays: [])
        XCTAssertEqual(invalid, .failed(.reminderDayRequired))
        XCTAssertEqual(invalid.message(in: CueLanguage.english), CueLanguage.english.text(.reminderDayRequired))
    }

    func testWeeklyReminderLanguageChangeDuringSaveAndCancellation() async throws {
        let suite = "weekly-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = UserPreferences(defaults: defaults)
        prefs.persistReminder(enabled: false)
        let center = UtilityReminderMock()
        let scheduler = TrainingReminderScheduler(center: center, preferences: prefs, language: { .traditional })
        center.duringSchedule = {
            await scheduler.refreshLanguage()
            await scheduler.refreshLanguage()
        }
        let result = await scheduler.enable(at: .now, weekdays: [3, 7])
        center.duringSchedule = nil
        XCTAssertEqual(result, .scheduled)
        XCTAssertEqual(center.days, [3, 7])
        XCTAssertEqual(center.schedules, 1)
        XCTAssertEqual(center.refreshed, [.traditional])
        prefs.persistReminder(enabled: true)
        center.duringRefresh = { scheduler.disable() }
        await scheduler.refreshLanguage()
        center.duringRefresh = nil
        XCTAssertTrue(center.cancelled)
        XCTAssertEqual(center.prompts, 0)
        XCTAssertEqual(center.schedules, 1)
    }

    func testWeeklyReminderErrorsAndSilentReconciliation() async throws {
        let suite = "weekly-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = UserPreferences(defaults: defaults)
        let center = UtilityReminderMock()
        for language in CueLanguage.available {
            let scheduler = TrainingReminderScheduler(center: center, preferences: prefs, language: { language })
            prefs.persistReminder(enabled: true)
            center.status = .allowed
            center.duringSchedule = {
                let busy = await scheduler.enable(at: .now)
                XCTAssertEqual(busy, .failed(.reminderBusy))
                XCTAssertEqual(busy.message(in: language), language.text(.reminderBusy))
            }
            center.failure = CocoaError(.fileWriteUnknown)
            let failed = await scheduler.enable(at: .now)
            center.duringSchedule = nil
            XCTAssertEqual(failed, .failed(.reminderSaveFailed))
            XCTAssertEqual(failed.message(in: language), language.text(.reminderSaveFailed))
            XCTAssertTrue(prefs.reminderEnabled)
            center.failure = SystemTrainingReminderCenter.Failure.restorationFailed
            let lost = await scheduler.enable(at: .now)
            XCTAssertEqual(lost, .failed(.reminderRestoreFailed))
            XCTAssertEqual(lost.message(in: language), language.text(.reminderRestoreFailed))
            XCTAssertFalse(prefs.reminderEnabled)
        }
        center.status = .notDetermined
        center.failure = nil
        prefs.persistReminder(enabled: true)
        await TrainingReminderScheduler(center: center, preferences: prefs).reconcile()
        XCTAssertFalse(prefs.reminderEnabled)
        XCTAssertTrue(center.cancelled)
        XCTAssertEqual(center.prompts, 0)
    }

    func testWeeklyReminderPendingAlertsFollowLanguageWithoutAnotherRequest() async throws {
        let suite = "weekly-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = UserPreferences(defaults: defaults)
        prefs.persistReminder(enabled: false)
        let center = UtilityReminderMock()
        let scheduler = TrainingReminderScheduler(center: center, preferences: prefs, language: { .simplified })
        center.status = .denied
        let denied = await scheduler.enable(at: .now)
        center.status = .allowed
        center.failure = CocoaError(.fileWriteUnknown)
        let failed = await scheduler.enable(at: .now)
        for language in [CueLanguage.simplified, .english, .traditional, .simplified] {
            XCTAssertEqual(denied.message(in: language), language.text(.goalReminderAllow)
                .replacingOccurrences(of: "{app}", with: AppMetadata.displayName))
            XCTAssertEqual(failed.message(in: language), language.text(.reminderSaveFailed))
        }
        XCTAssertNil(TrainingReminderScheduler.EnableResult.scheduled.message(in: .english))
        XCTAssertEqual(center.prompts, 0)
        XCTAssertEqual(center.schedules, 1)
        XCTAssertTrue(center.refreshed.isEmpty)
        XCTAssertFalse(prefs.reminderEnabled)
    }

    func testReminderWeekdaysAndPermissionHandling() async {
        let center = UtilityReminderMock()
        let scheduler = TrainingReminderScheduler(center: center, language: { .simplified })
        let empty = await scheduler.enable(at: Date(), weekdays: [])
        XCTAssertEqual(empty, .failed(.reminderDayRequired))
        XCTAssertEqual(empty.message(in: .simplified), "请至少选择一天")
        XCTAssertEqual(center.schedules, 0)
        let result = await scheduler.enable(at: Date(), weekdays: [2, 4, 6])
        XCTAssertEqual(result, .scheduled)
        XCTAssertEqual(center.days, [2, 4, 6])
        center.status = .denied
        let denied = await scheduler.enable(at: Date(), weekdays: [1])
        XCTAssertEqual(denied, .permissionDenied)
        XCTAssertEqual(center.schedules, 1)
        scheduler.disable()
        XCTAssertTrue(center.cancelled)
    }
}

@MainActor
private final class UtilityReminderMock: TrainingReminderContentUpdating {
    var status: TrainingReminderAuthorization = .allowed
    var days: Set<Int> = []
    var schedules = 0
    var cancelled = false
    func authorization() async -> TrainingReminderAuthorization { status }
    var failure: Error?
    var prompts = 0
    var refreshed: [CueLanguage] = []
    var duringSchedule: (() async -> Void)?
    var duringRefresh: (() -> Void)?
    func requestAuthorization() async throws -> Bool { prompts += 1; return true }
    func refreshLanguage(_ language: CueLanguage) async throws {
        refreshed.append(language)
        duringRefresh?()
        cancelled = false // Simulate an in-flight notification arriving after a disable.
    }
    func schedule(hour: Int, minute: Int) async throws { schedules += 1 }
    func schedule(hour: Int, minute: Int, weekdays: Set<Int>) async throws {
        schedules += 1
        days = weekdays
        await duringSchedule?()
        if let failure { throw failure }
    }
    func cancel() { cancelled = true }
}

extension TrainingUtilitiesTests {
    func testJournalLanguageOnlyChangesGeneratedSeparators() throws {
        // iOS 17 needs registered relationships. Read through a second context
        // so the test exercises the same materialization path as the journal.
        let container = try makeTestContainer()
        let writer = ModelContext(container)
        let original = TrainingSession(ownerKey: "guest:journal-language")
        let one = DrillEntry(drillId: "first", drillNameZh: "Alpha、1")
        let two = DrillEntry(drillId: "second", drillNameZh: "Beta")
        one.orderIndex = 0
        two.orderIndex = 1
        writer.insert(original)
        writer.insert(one)
        writer.insert(two)
        original.drillEntries = [two, one]
        try writer.save()
        let reader = ModelContext(container)
        defer { withExtendedLifetime((container, writer, reader)) {} }
        let record = try XCTUnwrap(reader.fetch(FetchDescriptor<TrainingSession>()).first)
        XCTAssertEqual(record.id, original.id)
        XCTAssertEqual(Set(record.drillEntries.map(\.id)), Set([one.id, two.id]))
        XCTAssertEqual(TrainingJournalText.title(record, language: .english), "Alpha、1, Beta")
        XCTAssertEqual(TrainingJournalText.title(record, language: .traditional), "Alpha、1、Beta")
        record.note = "Stable"
        for query in ["Alpha、1, Beta", "Alpha、1、Beta"] {
            XCTAssertEqual(TrainingJournalText.visibleSessions([record], search: query, isPremium: true,
                                                               language: .english).count, 1)
        }
        record.sourceTitleSnapshot = "Alpha、Beta"
        XCTAssertEqual(TrainingJournalText.title(record, language: .english), "Alpha、Beta")
        XCTAssertEqual(one.drillNameZh, "Alpha、1")
        XCTAssertEqual(TrainingJournalText.entries(record).first?.drillNameZh, "Alpha、1")
    }
}
