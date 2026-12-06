#if DEBUG
import SwiftUI
import SwiftData

@MainActor private struct TrainingReadPreviewModifier: ViewModifier {
    private let container: ModelContainer
    private let service: TrainingReadService
    private let router: AppRouter
    init(tab: AppTab) {
        container = ModelContainerFactory.makeInMemoryContainer()
        let defaults = UserDefaults(suiteName:"CuePhys.analyticsPreview")!
        let owner = CurrentOwnerContext(defaults:defaults)
        owner.setOwnerKey(DeviceGuestIdentity.ownerKey())
        service = TrainingReadService(container:container,owner:owner,defaults:defaults)
        router = AppRouter(); router.selectedTab = tab
    }
    func body(content: Content) -> some View {
        content.environment(service).environment(router).modelContainer(container)
            .environmentObject(SubscriptionManager.shared)
            .task { service.setActive(true) }
            .onDisappear { service.setActive(false) }
    }
}
extension View {
    @MainActor func trainingReadPreview(tab: AppTab = .history) -> some View {
        modifier(TrainingReadPreviewModifier(tab:tab))
    }
}

/// Explicit simulator UI fixture. It is used only with a disposable in-memory
/// store and the existing offline authentication backend, never a user database.
@MainActor enum AccountDataUIFixture {
    private static var restoreTask: Task<Void, Error>?

    static func restoreLedger(_ path: String, context: ModelContext, ownerKey: String) async throws {
        // Bootstrap republishes the root and can restart its task while restore is suspended.
        // One isolated fixture store gets one restore, independent of view-task cancellation.
        if let restoreTask { return try await restoreTask.value }
        let task = Task { @MainActor in
            try await performRestore(path, context: context, ownerKey: ownerKey)
        }
        restoreTask = task
        try await task.value
    }

    private static func performRestore(_ path: String, context: ModelContext, ownerKey: String) async throws {
        struct Ledger: Decodable { let records: [TrainingSessionDTO]; let answers: [AngleTestDTO] }
        let ledger = try JSONDecoder().decode(Ledger.self, from: Data(contentsOf: URL(fileURLWithPath: path)))
        let worker = await SyncRestoreWorker.make(container: context.container)
        let lease = TrainingReadLease(ownerKey: ownerKey)
        var sessions = ledger.records.map { SyncedRecord(payload: $0, updatedAt: Date()) }[...]
        while !sessions.isEmpty {
            let result = try await worker.sessions(sessions, limits: .init(), lease: lease, authorize: {}, persist: { try $0.save() })
            guard result.processed > 0 else { throw URLError(.cannotParseResponse) }
            sessions = sessions.dropFirst(result.processed)
        }
        var answers = ledger.answers.map { SyncedRecord(payload: $0, updatedAt: Date()) }[...]
        while !answers.isEmpty {
            let result = try await worker.angles(answers, limits: .init(), lease: lease, authorize: {}, persist: { try $0.save() })
            guard result.processed > 0 else { throw URLError(.cannotParseResponse) }
            answers = answers.dropFirst(result.processed)
        }
    }

    static func seed(context: ModelContext, ownerKey: String) throws {
        // Root tasks may be restarted after bootstrap publishes its account.
        guard try context.fetchCount(FetchDescriptor<TrainingSession>()) == 0 else { return }
        let calendar = Calendar.current, today = calendar.startOfDay(for: Date())
        let previousMonth = calendar.date(byAdding: .month, value: -1, to: today)!
        let previousYear = calendar.date(byAdding: .year, value: -1, to: today)!
        for (kind, minutes, date) in [("drill", 7, today), ("cognitive", 3, today),
                                      ("tool", 2164, today), ("drill", 11, previousMonth),
                                      ("drill", 13, previousYear)] {
            let row = TrainingSession(kind: kind, ownerKey: ownerKey)
            row.date = date; row.totalDurationMinutes = minutes
            row.note = "账号数据隔离夹具"; context.insert(row)
            if kind == "drill" {
                let entry = DrillEntry(drillId: "drill_c001", drillNameZh: "直线练习")
                let set = DrillSet(setNumber: 1, targetBalls: 10); set.madeBalls = 6
                context.insert(entry); context.insert(set)
                row.drillEntries = [entry]; entry.session = row; entry.sets = [set]; set.entry = entry
            }
            if kind == "cognitive" {
                let answer = AngleTestResult(actualAngle: 30, userAngle: 31, pocketType: "corner", sessionId: row.id, ownerKey: ownerKey)
                answer.date = date; context.insert(answer)
            }
        }
        try context.saveTrainingChanges()
    }
}
#endif
