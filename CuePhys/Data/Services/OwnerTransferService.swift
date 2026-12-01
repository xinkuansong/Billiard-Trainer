import Foundation
import SwiftData

/// 顶层用户数据的 owner 事务。关系子树随父对象继承归属。
@MainActor
final class OwnerTransferService {
    enum QueuePolicy {
        case transfer
        case discardSource
    }

    struct Result: Equatable {
        var sessions = 0
        var angleTests = 0
        var favorites = 0
        var activePlans = 0
        var customPlans = 0
        var queueItems = 0
        var schedules = 0

        var total: Int {
            sessions + angleTests + favorites + activePlans + customPlans + queueItems + schedules
        }
    }

    typealias SaveAction = @MainActor (ModelContext) throws -> Void

    private let context: ModelContext
    private let saveAction: SaveAction
    private let observingContext: ModelContext?

    init(context: ModelContext, publishingTo observingContext: ModelContext? = nil,
         saveAction: @escaping SaveAction = { try $0.save() }) {
        self.context = context
        self.observingContext = observingContext
        self.saveAction = saveAction
    }

    func hasOwnedData(ownerKey: String) throws -> Bool {
        func exists<T: PersistentModel>(_ predicate: Predicate<T>) throws -> Bool {
            var request = FetchDescriptor<T>(predicate: predicate)
            request.fetchLimit = 1
            return try !context.fetchIdentifiers(request).isEmpty
        }
        return try exists(#Predicate<TrainingSession> { $0.ownerKey == ownerKey })
            || exists(#Predicate<AngleTestResult> { $0.ownerKey == ownerKey })
            || exists(#Predicate<DrillFavorite> { $0.ownerKey == ownerKey })
            || exists(#Predicate<UserActivePlan> { $0.ownerKey == ownerKey })
            || exists(#Predicate<CustomPlan> { $0.ownerKey == ownerKey })
            || exists(#Predicate<SyncPendingItem> { $0.ownerKey == ownerKey })
            || exists(#Predicate<TodayTrainingSchedule> { $0.ownerKey == ownerKey })
    }

    /// 同一 from→to 可重复调用；第二次没有 source 数据，结果为 0，不制造重复。
    @discardableResult
    func transfer(from sourceOwner: String,
                  to destinationOwner: String,
                  queuePolicy: QueuePolicy = .transfer) throws -> Result {
        precondition(!sourceOwner.isEmpty && sourceOwner != OwnerKey.unassigned)
        precondition(!destinationOwner.isEmpty && destinationOwner != OwnerKey.unassigned)
        guard sourceOwner != destinationOwner else { return Result() }

        // Keep implicit SwiftData saves out of this explicit transaction.
        let autosaveEnabled = context.autosaveEnabled
        context.autosaveEnabled = false
        defer { context.autosaveEnabled = autosaveEnabled }

        let sourceSessions = try sessions(sourceOwner)
        let separationPayloads = sourceSessions.filter { $0.kind == TrainingSessionKind.defensePractice || $0.kind == TrainingSessionKind.bankPractice || $0.kind == TrainingSessionKind.kickPractice || $0.kind == TrainingSessionKind.separationPractice || $0.kind == TrainingSessionKind.twoBallPractice || $0.kind == TrainingSessionKind.threeBallPractice || $0.kind == TrainingSessionKind.massePractice || $0.kind == TrainingSessionKind.jumpPractice }
            .map { ($0, $0.sourcePayloadSnapshot) }
        let sourceAngles = try angleTests(sourceOwner)
        let sourceFavorites = try favorites(sourceOwner)
        let sourceActivePlans = try activePlans(sourceOwner)
        let sourceCustomPlans = try customPlans(sourceOwner)
        let sourceQueueItems = try queueItems(sourceOwner)
        let sourceSchedules = try schedules(sourceOwner)
        let destinationSchedulesBeforeTransfer = try schedules(destinationOwner)
        let sourceScheduleSnapshots = sourceSchedules.map { schedule in
            (schedule, schedule.items.map { ($0, $0.orderIndex) })
        }
        let destinationScheduleSnapshots = destinationSchedulesBeforeTransfer.map { schedule in
            (schedule, schedule.items.map { ($0, $0.orderIndex) })
        }

        do {
            var result = Result()

            var destinationSessionIDs = Set(try sessions(destinationOwner).map(\.id))
            for session in sourceSessions {
                if destinationSessionIDs.contains(session.id) {
                    context.deleteTrainingModel(session)
                } else {
                    if session.kind == TrainingSessionKind.massePractice || session.kind == TrainingSessionKind.jumpPractice {
                        guard let payload = session.sourcePayloadSnapshot else { throw LocalSpatialQuizRepository.Failure.invalidRecord }
                        var record = try SpatialQuizRecord.decodePayload(payload)
                        guard record.ownerKey == sourceOwner, record.id == session.id, record.mode.kind == session.kind else {
                            throw LocalSpatialQuizRepository.Failure.invalidRecord
                        }
                        record.ownerKey = destinationOwner
                        session.sourcePayloadSnapshot = try record.encodedPayload()
                    }
                    if session.kind == TrainingSessionKind.separationPractice,
                       let payload = session.sourcePayloadSnapshot {
                        var record = try SeparationPracticeRecord.decodePayload(payload)
                        guard record.ownerKey == sourceOwner, record.id == session.id, record.isCompatible else {
                            throw LocalSeparationPracticeRepository.Failure.invalidRecord
                        }
                        record.ownerKey = destinationOwner
                        session.sourcePayloadSnapshot = try record.encodedPayload()
                    }
                    if session.kind == TrainingSessionKind.kickPractice {
                        guard let payload = session.sourcePayloadSnapshot else {
                            throw LocalKickPracticeRepository.Failure.invalidRecord
                        }
                        var record = try KickPracticeRecord.decodePayload(payload)
                        guard record.ownerKey == sourceOwner, record.id == session.id, record.isCompatible else {
                            throw LocalKickPracticeRepository.Failure.invalidRecord
                        }
                        record.ownerKey = destinationOwner
                        session.sourcePayloadSnapshot = try record.encodedPayload()
                    }
                    if session.kind == TrainingSessionKind.defensePractice {
                        guard let payload = session.sourcePayloadSnapshot else {
                            throw LocalDefensePracticeRepository.Failure.invalidRecord
                        }
                        var record = try DefensePracticeRecord.decodePayload(payload)
                        guard record.ownerKey == sourceOwner, record.id == session.id, record.isCompatible else {
                            throw LocalDefensePracticeRepository.Failure.invalidRecord
                        }
                        record.ownerKey = destinationOwner
                        session.sourcePayloadSnapshot = try record.encodedPayload()
                    }
                    if session.kind == TrainingSessionKind.bankPractice {
                        guard let payload = session.sourcePayloadSnapshot else {
                            throw LocalBankPracticeRepository.Failure.invalidRecord
                        }
                        var record = try BankPracticeRecord.decodePayload(payload)
                        guard record.ownerKey == sourceOwner, record.id == session.id, record.isCompatible else {
                            throw LocalBankPracticeRepository.Failure.invalidRecord
                        }
                        record.ownerKey = destinationOwner
                        session.sourcePayloadSnapshot = try record.encodedPayload()
                    }
                    if session.kind == TrainingSessionKind.twoBallPractice, let payload = session.sourcePayloadSnapshot {
                        var record = try TwoBallPracticeRecord.decodePayload(payload)
                        guard record.ownerKey == sourceOwner, record.id == session.id, record.isCompatible else {
                            throw LocalTwoBallPracticeRepository.Failure.invalidRecord
                        }
                        record.ownerKey = destinationOwner
                        session.sourcePayloadSnapshot = try record.encodedPayload()
                    }
                    if session.kind == TrainingSessionKind.threeBallPractice, let payload = session.sourcePayloadSnapshot {
                        var record = try ThreeBallPracticeRecord.decodePayload(payload)
                        guard record.ownerKey == sourceOwner, record.id == session.id, record.isCompatible else {
                            throw LocalThreeBallPracticeRepository.Failure.invalidRecord
                        }
                        record.ownerKey = destinationOwner
                        session.sourcePayloadSnapshot = try record.encodedPayload()
                    }
                    TrainingReadCommit.willChangeIdentity(session, in: context)
                    session.ownerKey = destinationOwner
                    destinationSessionIDs.insert(session.id)
                    result.sessions += 1
                }
            }

            var destinationAngleIDs = Set(try angleTests(destinationOwner).map(\.id))
            for angle in sourceAngles {
                if destinationAngleIDs.contains(angle.id) {
                    context.deleteTrainingModel(angle)
                } else {
                    TrainingReadCommit.willChangeIdentity(angle, in: context)
                    angle.ownerKey = destinationOwner
                    destinationAngleIDs.insert(angle.id)
                    result.angleTests += 1
                }
            }

            let destinationFavoriteIDs = Set(try favorites(destinationOwner).map(\.drillId))
            for favorite in sourceFavorites {
                if destinationFavoriteIDs.contains(favorite.drillId) {
                    context.deleteTrainingModel(favorite)
                } else {
                    favorite.ownerKey = destinationOwner
                    result.favorites += 1
                }
            }

            var destinationActivePlanKeys = Set(try activePlans(destinationOwner).map(Self.activePlanIdentity))
            for plan in sourceActivePlans {
                let key = Self.activePlanIdentity(plan)
                if destinationActivePlanKeys.contains(key) {
                    context.deleteTrainingModel(plan)
                } else {
                    plan.ownerKey = destinationOwner
                    destinationActivePlanKeys.insert(key)
                    result.activePlans += 1
                }
            }

            var destinationCustomPlanIDs = Set(try customPlans(destinationOwner).map(\.id))
            for plan in sourceCustomPlans {
                if destinationCustomPlanIDs.contains(plan.id) {
                    context.deleteTrainingModel(plan)
                } else {
                    plan.ownerKey = destinationOwner
                    destinationCustomPlanIDs.insert(plan.id)
                    result.customPlans += 1
                }
            }

            var destinationSchedules = Dictionary(
                uniqueKeysWithValues: destinationSchedulesBeforeTransfer.map {
                    (Self.scheduleIdentity($0), $0)
                }
            )
            for schedule in sourceSchedules.sorted(by: { $0.createdAt < $1.createdAt }) {
                let key = Self.scheduleIdentity(schedule)
                if let destination = destinationSchedules[key] {
                    var destinationItemKeys = Set(destination.items.map(Self.scheduleItemIdentity))
                    for item in schedule.items.sorted(by: { $0.orderIndex < $1.orderIndex }) {
                        let itemKey = Self.scheduleItemIdentity(item)
                        if destinationItemKeys.contains(itemKey) {
                            context.deleteTrainingModel(item)
                        } else {
                            item.schedule = destination
                            item.orderIndex = (destination.items.map(\.orderIndex).max() ?? -1) + 1
                            destination.items.append(item)
                            destinationItemKeys.insert(itemKey)
                        }
                    }
                    destination.updatedAt = max(destination.updatedAt, schedule.updatedAt)
                    context.deleteTrainingModel(schedule)
                } else {
                    schedule.ownerKey = destinationOwner
                    destinationSchedules[key] = schedule
                }
                result.schedules += 1
            }

            if case .discardSource = queuePolicy {
                sourceQueueItems.forEach(context.deleteTrainingModel)
            } else {
                let destinationQueueKeys = Set(try queueItems(destinationOwner).map(Self.queueIdentity))
                var seenQueueKeys = destinationQueueKeys
                for item in sourceQueueItems.sorted(by: { $0.createdAt < $1.createdAt }) {
                    let key = Self.queueIdentity(item)
                    if seenQueueKeys.contains(key) {
                        context.deleteTrainingModel(item)
                    } else {
                        item.ownerKey = destinationOwner
                        seenQueueKeys.insert(key)
                        result.queueItems += 1
                    }
                }
            }

            if TrainingReadCommit.supports(context) {
                // Source data has all moved or deduplicated. Remove old-owner
                // discovery/repair checkpoints as well as derived data rows.
                let oldRows = try context.fetch(FetchDescriptor<TrainingReadRecord>(predicate:
                    #Predicate { $0.ownerKey == sourceOwner }))
                oldRows.forEach(context.delete)
            }
            // Independent writers must explicitly publish the fields they changed
            // to already registered UI objects, without replacing unrelated drafts.
            let deleted = Set(context.deletedModelsArray.map(\.persistentModelID))
            var publish: [() -> Void] = []
            func owners<T: PersistentModel>(_ models: [T], _ key: ReferenceWritableKeyPath<T, String>) {
                guard let observingContext else { return }
                for model in models where !deleted.contains(model.persistentModelID) {
                    guard let observed: T = observingContext.registeredModel(for: model.persistentModelID) else { continue }
                    let value = model[keyPath: key]
                    publish.append { observed[keyPath: key] = value }
                }
            }
            owners(sourceSessions, \.ownerKey); owners(sourceAngles, \.ownerKey)
            owners(sourceFavorites, \.ownerKey); owners(sourceActivePlans, \.ownerKey)
            owners(sourceCustomPlans, \.ownerKey); owners(sourceQueueItems, \.ownerKey)
            owners(sourceSchedules, \.ownerKey)
            if let observingContext {
                for (row, originalPayload) in separationPayloads where !deleted.contains(row.persistentModelID) {
                    guard let observed: TrainingSession = observingContext.registeredModel(for: row.persistentModelID) else { continue }
                    // A live unsaved payload needs its own save decision first.
                    // Never replace it with a migrated durable snapshot.
                    guard observed.sourcePayloadSnapshot == originalPayload else { throw TransferFailure.pendingPayload }
                    let payload = row.sourcePayloadSnapshot
                    publish.append { observed.sourcePayloadSnapshot = payload }
                }
            }
            try TrainingReadCommit.save(context, persist: saveAction)
            publish.forEach { $0() }
            return result
        } catch {
            context.rollback()
            // SwiftData rollback restores the store transaction, but registered model objects can
            // retain their last in-memory owner until refreshed. Restore them explicitly so callers
            // cannot observe a half-transferred graph after a failed save.
            sourceSessions.forEach { $0.ownerKey = sourceOwner }
            separationPayloads.forEach { $0.0.sourcePayloadSnapshot = $0.1 }
            sourceAngles.forEach { $0.ownerKey = sourceOwner }
            sourceFavorites.forEach { $0.ownerKey = sourceOwner }
            sourceActivePlans.forEach { $0.ownerKey = sourceOwner }
            sourceCustomPlans.forEach { $0.ownerKey = sourceOwner }
            sourceQueueItems.forEach { $0.ownerKey = sourceOwner }
            sourceSchedules.forEach { $0.ownerKey = sourceOwner }
            for (schedule, itemSnapshots) in sourceScheduleSnapshots {
                schedule.items = itemSnapshots.map(\.0)
                for (item, orderIndex) in itemSnapshots {
                    item.schedule = schedule
                    item.orderIndex = orderIndex
                }
            }
            for (schedule, itemSnapshots) in destinationScheduleSnapshots {
                schedule.items = itemSnapshots.map(\.0)
                for (item, orderIndex) in itemSnapshots {
                    item.schedule = schedule
                    item.orderIndex = orderIndex
                }
            }
            throw error
        }
    }

    private enum TransferFailure: Error { case pendingPayload }

    private static func queueIdentity(_ item: SyncPendingItem) -> String {
        "\(item.entityType)|\(item.entityId.uuidString)|\(item.operation)"
    }

    private static func activePlanIdentity(_ plan: UserActivePlan) -> String {
        plan.planId
    }

    private static func scheduleIdentity(_ schedule: TodayTrainingSchedule) -> String {
        "\(schedule.localDayKey)|\(schedule.calendarIdentifier)|\(schedule.timeZoneIdentifier)"
    }

    private static func scheduleItemIdentity(_ item: TodayScheduleItem) -> String {
        item.migrationKey ?? item.id.uuidString
    }

    private func sessions(_ ownerKey: String) throws -> [TrainingSession] {
        try context.fetch(FetchDescriptor(predicate: #Predicate<TrainingSession> {
            $0.ownerKey == ownerKey
        }))
    }

    private func angleTests(_ ownerKey: String) throws -> [AngleTestResult] {
        try context.fetch(FetchDescriptor(predicate: #Predicate<AngleTestResult> {
            $0.ownerKey == ownerKey
        }))
    }

    private func favorites(_ ownerKey: String) throws -> [DrillFavorite] {
        try context.fetch(FetchDescriptor(predicate: #Predicate<DrillFavorite> {
            $0.ownerKey == ownerKey
        }))
    }

    private func activePlans(_ ownerKey: String) throws -> [UserActivePlan] {
        try context.fetch(FetchDescriptor(predicate: #Predicate<UserActivePlan> {
            $0.ownerKey == ownerKey
        }))
    }

    private func customPlans(_ ownerKey: String) throws -> [CustomPlan] {
        try context.fetch(FetchDescriptor(predicate: #Predicate<CustomPlan> {
            $0.ownerKey == ownerKey
        }))
    }

    private func queueItems(_ ownerKey: String) throws -> [SyncPendingItem] {
        try context.fetch(FetchDescriptor(predicate: #Predicate<SyncPendingItem> {
            $0.ownerKey == ownerKey
        }))
    }

    private func schedules(_ ownerKey: String) throws -> [TodayTrainingSchedule] {
        try context.fetch(FetchDescriptor(predicate: #Predicate<TodayTrainingSchedule> {
            $0.ownerKey == ownerKey
        }))
    }
}
