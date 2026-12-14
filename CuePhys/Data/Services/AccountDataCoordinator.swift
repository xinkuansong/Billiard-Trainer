import Foundation
import SwiftData
import Network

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
    private var offeredMigrationUserId: String?
    private var retryTask: Task<Void, Never>?
    private var retryDelay: UInt64 = 5
    private var needsAnotherSync = false
    private var syncingSessionGeneration: UInt?
    private var syncingChoiceRevision: UInt?
    private let networkMonitor = NWPathMonitor()
    @Published private(set) var syncingOwnerKey: String?
    @Published private(set) var statusOwnerKey: String?
    @Published private(set) var statusMessage: String?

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

    func handleCompletedLogin(userId: String, authState: AuthState, offerGuestMigration: Bool = true) async {
        // Duplicate identity/foreground events must not restart an in-flight full traversal.
        if authState.cloudSyncEnabled, isSameSync(userId: userId, authState: authState) { return }
        // Ignore delayed notifications for another identity before revoking any
        // active restore. The notification is process-wide; its recipient may
        // already have signed out or switched accounts.
        guard isAuthenticated(userId: userId, authState: authState), let context else { return }
        let operation = beginOperation()
        guard authState.cloudSyncEnabled else { return }
        let guestOwner = ownerContext.guestOwnerKey
        do {
            let hasGuestRecords = try OwnerTransferService(context: context).hasOwnedData(ownerKey: guestOwner)
            let hasGuestFormations = try !formationRepository(guestOwner).load().templates.isEmpty
            if offerGuestMigration && authState.canImportGuestData && (hasGuestRecords || hasGuestFormations) {
                // 硬门禁：这里只展示确认；0 次 transfer，0 次 guest upload。
                offeredMigrationUserId = userId
                statusOwnerKey = OwnerKey.account(userId)
                statusMessage = "请选择是否合并游客记录，再继续同步"
                authState.offerMigration()
                return
            }
        } catch {
            authState.pendingMigration = false
            authState.errorMessage = "无法检查本机训练数据，请稍后重试"
            return
        }

        authState.pendingMigration = false
        await pushThenPull(userId: userId, mode: .full,
                           operation: operation, authState: authState)
    }

    func confirmGuestMigration(userId: String, authState: AuthState) async {
        guard authState.canImportGuestData, authState.cloudSyncEnabled, offeredMigrationUserId == userId,
              isAuthenticated(userId: userId, authState: authState), let context else { return }
        let operation = beginOperation()
        let guestOwner = ownerContext.guestOwnerKey
        let accountOwner = OwnerKey.account(userId)
        do {
            try await TrainingWriteAdmission.perform(in: context.container) {
                guard authState.canImportGuestData, authState.cloudSyncEnabled,
                      isCurrent(userId: userId, operation: operation, authState: authState) else { throw CancellationError() }
                _ = try OwnerTransferService(context: ModelContext(context.container), publishingTo: context)
                    .transfer(from: guestOwner, to: accountOwner)
                try CustomFormationRepository.transfer(from: formationRepository(guestOwner), to: formationRepository(accountOwner))
            }
        } catch {
            authState.errorMessage = "本机数据迁移失败，尚未上传，请稍后重试"
            return
        }
        offeredMigrationUserId = nil
        guard isCurrent(userId: userId, operation: operation, authState: authState) else { return }
        NotificationCenter.default.post(name: .didRestoreAccountData, object: accountOwner)
        await pushThenPull(userId: userId, mode: .full,
                           operation: operation, authState: authState)
    }

    /// 用户拒绝合并时仍同步账号数据；guest 数据和 guest 队列均保持原样。
    func declineGuestMigration(userId: String, authState: AuthState) async {
        guard authState.cloudSyncEnabled, offeredMigrationUserId == userId,
              isAuthenticated(userId: userId, authState: authState) else { return }
        let operation = beginOperation()
        offeredMigrationUserId = nil
        await pushThenPull(userId: userId, mode: .full,
                           operation: operation, authState: authState)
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
                           operation: operation, authState: authState)
    }

    private func pushThenPull(userId: String,
                              mode: SyncRestoreService.Mode,
                              operation: UInt,
                              authState: AuthState) async {
        guard isCurrent(userId: userId, operation: operation, authState: authState) else { return }
        let ownerKey = OwnerKey.account(userId)
        syncingOwnerKey = ownerKey
        syncingSessionGeneration = authState.sessionGeneration
        syncingChoiceRevision = authState.syncChoiceRevision
        statusOwnerKey = ownerKey
        statusMessage = "正在同步训练数据和自定义球形…"
        authState.errorMessage = nil
        defer {
            if generation == operation {
                syncingOwnerKey = nil
                if !authState.cloudSyncEnabled || authState.sessionGeneration != syncingSessionGeneration ||
                    authState.syncChoiceRevision != syncingChoiceRevision {
                    statusMessage = "同步已停止，本机记录已保留。"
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
            statusMessage = "测试账号未连接云端"
            return
        }
        #endif
        let choiceRevision = authState.syncChoiceRevision
        let session = authState.sessionGeneration
        let isCurrentSync: @MainActor @Sendable () -> Bool = {
            authState.sessionGeneration == session && authState.syncChoiceRevision == choiceRevision &&
                authState.cloudSyncEnabled && self.isCurrent(userId: userId, operation: operation, authState: authState)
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
                statusMessage = "同步未完成，请重试。本机记录已保留。"
                authState.errorMessage = statusMessage
                scheduleRetry(authState: authState, seconds: retryDelay)
                retryDelay = min(retryDelay * 2, 300)
            } else {
                do {
                    // Edits may commit while upload or download is suspended.
                    // A successful old acknowledgement is not the latest version.
                    let pending = try SyncQueueManager.shared.durablePendingCount(ownerKey: ownerKey)
                    retryDelay = 5
                    if pending > 0 {
                        statusMessage = "本机有新记录待上传，正在继续同步…"
                        needsAnotherSync = true
                    } else if restore.insertedSessions == 0 && restore.insertedAngleTests == 0 {
                        statusMessage = "同步完成，本次没有新增训练记录或成绩，自定义球形已同步。"
                    } else {
                        statusMessage = "同步完成，本次新增 \(restore.insertedSessions) 条训练记录、\(restore.insertedAngleTests) 条成绩，自定义球形已同步。"
                    }
                } catch {
                    statusMessage = "同步未完成，请重试。本机记录已保留。"
                    authState.errorMessage = statusMessage
                    scheduleRetry(authState: authState, seconds: retryDelay)
                    retryDelay = min(retryDelay * 2, 300)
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
        retryTask?.cancel(); retryTask = nil
        needsAnotherSync = false
        statusMessage = nil; statusOwnerKey = nil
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
