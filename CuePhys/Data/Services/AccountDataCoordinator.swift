import Foundation
import SwiftData
import Network

enum AccountSyncStatus: Equatable {
    case message(CueLanguage.Key)
    case added(sessions: Int, scores: Int)

    func text(in language: CueLanguage) -> String {
        switch self {
        case .message(let key):
            return language.text(key)
        case let .added(sessions, scores):
            let sessionKey: CueLanguage.Key = sessions == 1 ? .syncSessionOne : .syncSessionMany
            let scoreKey: CueLanguage.Key = scores == 1 ? .syncScoreOne : .syncScoreMany
            #if DEBUG
            let display = language.presentationLanguage(requiring: [.syncAdded, sessionKey, scoreKey])
            #else
            let display = language
            #endif
            let sessionCount = display.countText(sessionKey, sessions)
            let scoreCount = display.countText(scoreKey, scores)
            return display.text(.syncAdded)
                .replacingOccurrences(of: "{sessions}", with: sessionCount)
                .replacingOccurrences(of: "{scores}", with: scoreCount)
        }
    }
}

/// 认证身份与本地 owner 数据之间的唯一编排入口。
///
/// 登录后先检查 guest 数据；在用户明确选择之前不触碰 guest owner，也不发上传请求。
/// 每次身份事件递增 generation，旧账号的异步结果只能落回它自己的 owner，不能污染新账号。
@MainActor
final class AccountDataCoordinator: ObservableObject {
    private static let pendingDeletionCleanupKey = "account.pendingDeletionCleanupUserIds"

    private let ownerContext: CurrentOwnerContext
    private let defaults: UserDefaults
    private let formationService: CustomFormationSyncService
    private let formationDirectory: URL?
    private var context: ModelContext?
    // SwiftData contexts do not retain their container on every supported runtime.
    private var retainedContainer: ModelContainer?
    private var generation: UInt = 0
    enum SyncTrigger { case automatic, syncNow }
    private struct MigrationOffer {
        let userID: String
        let session: UInt
        let choice: UInt
        let trigger: SyncTrigger

        @MainActor func matches(_ userID: String, _ auth: AuthState) -> Bool {
            self.userID == userID && session == auth.sessionGeneration && choice == auth.syncChoiceRevision
        }
    }
    private var migrationOffer: MigrationOffer?
    private var retryTask: Task<Void, Never>?
    private var retryDelay: UInt64 = 5
    private var needsAnotherSync = false
    private var syncingSessionGeneration: UInt?
    private var syncingChoiceRevision: UInt?
    private let networkMonitor = NWPathMonitor()
    @Published private(set) var syncingOwnerKey: String?
    @Published private(set) var statusOwnerKey: String?
    @Published private(set) var syncStatus: AccountSyncStatus?
    // Preserve the existing simplified diagnostics independently of the app display language.
    var statusMessage: String? { syncStatus?.text(in: .simplified) }

    init(ownerContext: CurrentOwnerContext? = nil, defaults: UserDefaults = .standard,
         formationService: CustomFormationSyncService? = nil, formationDirectory: URL? = nil, monitorNetwork: Bool = true) {
        self.ownerContext = ownerContext ?? .shared
        self.defaults = defaults
        self.formationService = formationService ?? .shared
        self.formationDirectory = formationDirectory
        networkMonitor.pathUpdateHandler = { path in
            guard path.status == .satisfied else { return }
            Task { @MainActor in
                NotificationCenter.default.post(name: .formationNeedsSync, object: nil)
            }
        }
        if monitorNetwork { networkMonitor.start(queue: DispatchQueue(label: "formation.network")) }
    }

    deinit { networkMonitor.cancel(); retryTask?.cancel() }

    func requestSync(authState: AuthState) {
        guard authState.cloudSyncEnabled, authState.isLoggedIn else { return }
        if syncingOwnerKey != nil { needsAnotherSync = true; return }
        scheduleRetry(authState: authState, seconds: 1)
    }

    private func scheduleRetry(authState: AuthState, seconds: UInt64) {
        retryTask?.cancel()
        retryTask = Task { [weak self, weak authState] in
            do { try await Task.sleep(nanoseconds: seconds * 1_000_000_000) }
            catch { return }
            guard let self, let authState else { return }
            self.retryTask = nil
            await self.syncActiveAccount(mode: .incremental, authState: authState)
        }
    }

    func configure(context: ModelContext) {
        self.retainedContainer = context.container
        self.context = context
        Task { [weak self] in await self?.retryPendingDeletionCleanups() }
    }

    /// 云端删号成功后先持久化补偿标记，再进行本地 owner 迁移。
    /// 即使 App 在迁移中退出，下次 configure 也会幂等重试，避免训练数据成为孤儿。
    func markAccountDeletionForLocalCleanup(userId: String) {
        guard !userId.isEmpty else { return }
        var ids = pendingDeletionCleanupUserIds
        ids.insert(userId)
        persistPendingDeletionCleanupUserIds(ids)
    }

    func preserveDeletedAccountDataAwaitingAdmission(userId: String) async throws {
        guard let context else { throw AccountDeletionCleanupError.notConfigured }
        try await TrainingWriteAdmission.perform(in: context.container) {
            try preserveDeletedAccountDataAsGuest(userId: userId)
        }
    }

    func preserveDeletedAccountDataAsGuest(userId: String) throws {
        guard let context else { throw AccountDeletionCleanupError.notConfigured }
        _ = try OwnerTransferService(context: ModelContext(context.container), publishingTo: context)
            .transfer(from: OwnerKey.account(userId),
                      to: ownerContext.guestOwnerKey,
                      queuePolicy: .discardSource)
        try CustomFormationRepository.transfer(
            from: formationRepository(OwnerKey.account(userId)),
            to: formationRepository(ownerContext.guestOwnerKey))
        var ids = pendingDeletionCleanupUserIds
        ids.remove(userId)
        persistPendingDeletionCleanupUserIds(ids)
    }

    var pendingDeletionCleanupUserIds: Set<String> {
        Set(defaults.stringArray(forKey: Self.pendingDeletionCleanupKey) ?? [])
    }

    private func retryPendingDeletionCleanups() async {
        for userId in pendingDeletionCleanupUserIds.sorted() {
            try? await preserveDeletedAccountDataAwaitingAdmission(userId: userId)
        }
    }

    private func persistPendingDeletionCleanupUserIds(_ ids: Set<String>) {
        if ids.isEmpty {
            defaults.removeObject(forKey: Self.pendingDeletionCleanupKey)
        } else {
            defaults.set(ids.sorted(), forKey: Self.pendingDeletionCleanupKey)
        }
    }

    func handleCompletedLogin(userId: String, authState: AuthState, offerGuestMigration: Bool = true,
                              trigger: SyncTrigger = .automatic) async {
        // Duplicate identity/foreground events must not restart an in-flight full traversal.
        if authState.cloudSyncEnabled, isSameSync(userId: userId, authState: authState) { return }
        // Ignore delayed notifications for another identity before revoking any
        // active restore. The notification is process-wide; its recipient may
        // already have signed out or switched accounts.
        guard isAuthenticated(userId: userId, authState: authState), let context else { return }
        let operation = beginOperation()
        guard authState.cloudSyncEnabled else { return }
        if trigger == .syncNow, authState.accountNotice?.title == .syncFailureTitle {
            authState.accountNotice = nil
        }
        let guestOwner = ownerContext.guestOwnerKey
        do {
            let hasGuestRecords = try OwnerTransferService(context: context).hasOwnedData(ownerKey: guestOwner)
            let hasGuestFormations = try !formationRepository(guestOwner).load().templates.isEmpty
            if offerGuestMigration && authState.canImportGuestData && (hasGuestRecords || hasGuestFormations) {
                // 硬门禁：这里只展示确认；0 次 transfer，0 次 guest upload。
                migrationOffer = MigrationOffer(userID: userId, session: authState.sessionGeneration,
                                                choice: authState.syncChoiceRevision, trigger: trigger)
                statusOwnerKey = OwnerKey.account(userId)
                syncStatus = .message(.syncAwaitingMerge)
                authState.offerMigration()
                return
            }
        } catch {
            authState.pendingMigration = false
            statusOwnerKey = OwnerKey.account(userId)
            syncStatus = .message(.syncInspectionFailed)
            if trigger == .syncNow { authState.accountNotice = .inspectionFailed }
            return
        }

        authState.pendingMigration = false
        await pushThenPull(userId: userId, mode: .full,
                           operation: operation, authState: authState, trigger: trigger)
    }

    func confirmGuestMigration(userId: String, authState: AuthState) async {
        guard authState.canImportGuestData, authState.cloudSyncEnabled,
              let offer = migrationOffer, offer.matches(userId, authState),
              isAuthenticated(userId: userId, authState: authState), let context else { return }
        let operation = beginOperation()
        let guestOwner = ownerContext.guestOwnerKey
        let accountOwner = OwnerKey.account(userId)
        do {
            try await TrainingWriteAdmission.perform(in: context.container) {
                guard authState.canImportGuestData, authState.cloudSyncEnabled, offer.matches(userId, authState),
                      isCurrent(userId: userId, operation: operation, authState: authState) else { throw CancellationError() }
                _ = try OwnerTransferService(context: ModelContext(context.container), publishingTo: context)
                    .transfer(from: guestOwner, to: accountOwner)
                try CustomFormationRepository.transfer(from: formationRepository(guestOwner), to: formationRepository(accountOwner))
            }
        } catch {
            guard offer.matches(userId, authState), isCurrent(userId: userId, operation: operation, authState: authState) else { return }
            statusOwnerKey = accountOwner
            syncStatus = .message(.syncMigrationFailed)
            if offer.trigger == .syncNow { authState.accountNotice = .migrationFailed }
            return
        }
        guard offer.matches(userId, authState), isCurrent(userId: userId, operation: operation, authState: authState) else { return }
        NotificationCenter.default.post(name: .didRestoreAccountData, object: accountOwner)
        await pushThenPull(userId: userId, mode: .full,
                           operation: operation, authState: authState, trigger: offer.trigger)
    }

    /// 用户拒绝合并时仍同步账号数据；guest 数据和 guest 队列均保持原样。
    func declineGuestMigration(userId: String, authState: AuthState) async {
        guard authState.cloudSyncEnabled, let offer = migrationOffer, offer.matches(userId, authState),
              isAuthenticated(userId: userId, authState: authState) else { return }
        let operation = beginOperation()
        await pushThenPull(userId: userId, mode: .full,
                           operation: operation, authState: authState, trigger: offer.trigger)
    }

    func syncActiveAccount(mode: SyncRestoreService.Mode, authState: AuthState) async {
        guard authState.cloudSyncEnabled, authState.isLoggedIn, let userId = authState.currentUser?.id else {
            _ = beginOperation()
            return
        }
        // 有迁移选择尚未完成时，前台激活同样不得绕过同意门禁。
        guard !authState.pendingMigration && !authState.showMigrationPrompt else { return }
        // 前台事件不能作废尚在下载的全量恢复。
        guard !isSameSync(userId: userId, authState: authState) else { return }
        let operation = beginOperation()
        await pushThenPull(userId: userId, mode: mode,
                           operation: operation, authState: authState, trigger: .automatic)
    }

    private func pushThenPull(userId: String,
                              mode: SyncRestoreService.Mode,
                              operation: UInt,
                              authState: AuthState,
                              trigger: SyncTrigger) async {
        guard isCurrent(userId: userId, operation: operation, authState: authState) else { return }
        let ownerKey = OwnerKey.account(userId)
        syncingOwnerKey = ownerKey
        syncingSessionGeneration = authState.sessionGeneration
        syncingChoiceRevision = authState.syncChoiceRevision
        statusOwnerKey = ownerKey
        syncStatus = .message(.syncInProgress)
        defer {
            if generation == operation {
                syncingOwnerKey = nil
                if !authState.cloudSyncEnabled || authState.sessionGeneration != syncingSessionGeneration ||
                    authState.syncChoiceRevision != syncingChoiceRevision {
                    syncStatus = .message(.syncStopped)
                    needsAnotherSync = false
                }
                if needsAnotherSync {
                    needsAnotherSync = false
                    scheduleRetry(authState: authState, seconds: 1)
                }
            }
        }
        #if DEBUG
        // Identity-only UI fixtures have no server credential. Exercise the controls offline.
        if ProcessInfo.processInfo.arguments.contains("-v53.authenticatedProfileFixture") {
            syncStatus = .message(.syncTestAccount)
            return
        }
        #endif
        let choiceRevision = authState.syncChoiceRevision
        let session = authState.sessionGeneration
        let isCurrentSync: @MainActor @Sendable () -> Bool = {
            authState.sessionGeneration == session && authState.syncChoiceRevision == choiceRevision &&
                authState.cloudSyncEnabled && self.isCurrent(userId: userId, operation: operation, authState: authState)
        }
        func reportFailure() {
            syncStatus = .message(.syncIncomplete)
            if trigger == .syncNow { authState.accountNotice = .syncIncomplete }
            scheduleRetry(authState: authState, seconds: retryDelay)
            retryDelay = min(retryDelay * 2, 300)
        }
        await APIClient.$syncIsCurrent.withValue(isCurrentSync) {
            let upload = await SyncQueueManager.shared.processQueue(authState: authState, shouldContinue: isCurrentSync)
            guard isCurrentSync() else { return }
            let restore = await pull(userId: userId, mode: mode, operation: operation, authState: authState)
            guard isCurrentSync(), let restore else { return }
            let formations = await formationService.sync(
                userID: userId, repository: formationRepository(ownerKey), full: mode == .full,
                shouldContinue: isCurrentSync)
            guard isCurrentSync() else { return }
            if upload.failedItems > 0 || restore.hasFailures || formations.failed {
                reportFailure()
            } else {
                do {
                    // Edits may commit while upload or download is suspended.
                    // A successful old acknowledgement is not the latest version.
                    let pending = try SyncQueueManager.shared.durablePendingCount(ownerKey: ownerKey)
                    retryDelay = 5
                    if pending > 0 {
                        syncStatus = .message(.syncContinuing)
                        needsAnotherSync = true
                    } else if restore.insertedSessions == 0 && restore.insertedAngleTests == 0 {
                        syncStatus = .message(.syncUpToDate)
                    } else {
                        syncStatus = .added(sessions: restore.insertedSessions, scores: restore.insertedAngleTests)
                    }
                } catch {
                    reportFailure()
                }
            }
        }
    }

    private func pull(userId: String,
                      mode: SyncRestoreService.Mode,
                      operation: UInt,
                      authState: AuthState) async -> SyncRestoreService.RestoreSummary? {
        guard isCurrent(userId: userId, operation: operation, authState: authState) else { return nil }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-v53.authenticatedProfileFixture") { return nil }
        #endif
        let choiceRevision = authState.syncChoiceRevision
        let session = authState.sessionGeneration
        return await SyncRestoreService.shared.restore(
            userId: userId,
            mode: mode,
            expectedOwnerContext: ownerContext,
            shouldContinue: {
                authState.sessionGeneration == session && authState.syncChoiceRevision == choiceRevision && authState.cloudSyncEnabled && self.isCurrent(userId: userId, operation: operation, authState: authState)
            }
        )
    }

    private func formationRepository(_ owner: String) -> CustomFormationRepository {
        .init(ownerKey: owner, directory: formationDirectory)
    }

    private func beginOperation() -> UInt {
        migrationOffer = nil
        retryTask?.cancel(); retryTask = nil
        needsAnotherSync = false
        syncStatus = nil; statusOwnerKey = nil
        SyncRestoreService.shared.cancelActiveRestores()
        generation &+= 1
        syncingOwnerKey = nil
        return generation
    }

    private func isSameSync(userId: String, authState: AuthState) -> Bool {
        syncingOwnerKey == OwnerKey.account(userId) &&
            syncingSessionGeneration == authState.sessionGeneration &&
            syncingChoiceRevision == authState.syncChoiceRevision
    }

    private func isCurrent(userId: String, operation: UInt, authState: AuthState) -> Bool {
        generation == operation && isAuthenticated(userId: userId, authState: authState)
    }

    private func isAuthenticated(userId: String, authState: AuthState) -> Bool {
        authState.isLoggedIn && authState.currentUser?.id == userId
            && ownerContext.ownerKey == OwnerKey.account(userId)
    }
}

private enum AccountDeletionCleanupError: Error {
    case notConfigured
}
