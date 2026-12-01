import XCTest
import SwiftData
@testable import CuePhys

@MainActor
final class V53AccountDataCoordinatorTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext!
    private var defaults: UserDefaults!
    private var suiteName: String!
    private var ownerContext: CurrentOwnerContext!
    private var auth: AuthState!
    private var coordinator: AccountDataCoordinator!
    private var formationDirectory: URL!
    private var syncBackend: CoordinatorSyncBackend!
    private var restoreBackend: CoordinatorRestoreBackend!

    override func setUp() {
        super.setUp()
        suiteName = "V53AccountDataCoordinatorTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        ownerContext = CurrentOwnerContext(defaults: defaults)
        auth = AuthState(backend: CoordinatorAuthBackend(),
                         credentials: CoordinatorCredentialStore(),
                         defaults: defaults,
                         ownerContext: ownerContext)
        container = ModelContainerFactory.makeInMemoryContainer()
        context = container.mainContext
        formationDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        coordinator = makeCoordinator()
        coordinator.configure(context: context)
        SyncQueueManager.shared.configure(context: context)
        SyncRestoreService.shared.configure(context: context)
        SyncRestoreService.shared.defaults = defaults
        syncBackend = CoordinatorSyncBackend()
        restoreBackend = CoordinatorRestoreBackend()
        SyncQueueManager.shared.backend = syncBackend
        SyncRestoreService.shared.backend = restoreBackend
    }

    private func makeCoordinator() -> AccountDataCoordinator {
        AccountDataCoordinator(ownerContext: ownerContext, defaults: defaults,
            formationService: .init(backend: CoordinatorFormationBackend()), formationDirectory: formationDirectory, monitorNetwork: false)
    }
    override func tearDown() {
        if FileManager.default.fileExists(atPath: formationDirectory.path) { try? FileManager.default.removeItem(at: formationDirectory) }
        SyncQueueManager.shared.backend = LiveSyncBackend()
        SyncRestoreService.shared.backend = LiveSyncRestoreBackend()
        SyncRestoreService.shared.defaults = .standard
        defaults.removePersistentDomain(forName: suiteName)
        coordinator = nil
        auth = nil
        ownerContext = nil
        context = nil
        container = nil
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func test_guestFormationOnlyRequiresConsentThenMovesAndSyncs() async throws {
        let guest = CustomFormationRepository(ownerKey: ownerContext.guestOwnerKey, directory: formationDirectory)
        let key = PositionPlayBall.instanceKey(number: 1)
        let template = CustomFormationTemplate(name: "游客模板", ballKeys: [key],
            board: .init(onTable: ["cueBall": .init(x: 0.2, y: 0.3), key: .init(x: 0.5, y: 0.25)]))
        try guest.put(template)
        auth.login(user: AppUser(id: "user-a", provider: .apple)); auth.setCloudSyncEnabled(true)
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)
        XCTAssertTrue(auth.pendingMigration)
        let account = CustomFormationRepository(ownerKey: OwnerKey.account("user-a"), directory: formationDirectory)
        XCTAssertTrue(try account.load().templates.isEmpty); XCTAssertEqual(try guest.load().templates.count, 1)
        auth.confirmMigration(); await coordinator.confirmGuestMigration(userId: "user-a", authState: auth)
        XCTAssertTrue(try guest.load().templates.isEmpty)
        XCTAssertEqual(try account.load().templates.first?.id, template.id)
        XCTAssertEqual(try account.load().pendingCount, 0)
    }
    func test_loginWithGuestData_waitsForConsentAndUploadsNothing() async throws {
        let guest = ownerContext.guestOwnerKey
        let session = TrainingSession(ownerKey: guest)
        context.insert(session)
        context.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession,
                                       entityId: session.id,
                                       operation: SyncOperation.create,
                                       ownerKey: guest))
        try context.save()

        auth.login(user: AppUser(id: "user-a", provider: .apple))
        auth.setCloudSyncEnabled(true)
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)

        XCTAssertTrue(auth.showMigrationPrompt)
        XCTAssertTrue(auth.pendingMigration)
        let uploads = await syncBackend.uploadCount
        let fetches = await restoreBackend.fetchCount
        XCTAssertEqual(uploads, 0)
        XCTAssertEqual(fetches, 0)
        XCTAssertEqual(session.ownerKey, guest)
    }

    func test_declineMigration_onlyPullsAccount_andLeavesGuestData() async throws {
        let guest = ownerContext.guestOwnerKey
        let session = TrainingSession(ownerKey: guest)
        context.insert(session)
        context.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession,
                                       entityId: session.id,
                                       operation: SyncOperation.create,
                                       ownerKey: guest))
        try context.save()
        auth.login(user: AppUser(id: "user-a", provider: .apple))
        auth.setCloudSyncEnabled(true)
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)

        auth.dismissMigration()
        await coordinator.declineGuestMigration(userId: "user-a", authState: auth)

        let uploads = await syncBackend.uploadCount
        let fetches = await restoreBackend.fetchCount
        XCTAssertEqual(uploads, 0)
        XCTAssertEqual(fetches, 2) // sessions + angle tests
        XCTAssertEqual(session.ownerKey, guest)
        XCTAssertEqual(SyncQueueManager.shared.pendingCount(ownerKey: guest), 1)
    }

    func test_confirmMigration_transfersOnce_thenUploadsAccountQueue() async throws {
        let guest = ownerContext.guestOwnerKey
        let account = OwnerKey.account("user-a")
        let session = TrainingSession(ownerKey: guest)
        context.insert(session)
        context.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession,
                                       entityId: session.id,
                                       operation: SyncOperation.create,
                                       ownerKey: guest))
        try context.save()
        auth.login(user: AppUser(id: "user-a", provider: .apple))
        auth.setCloudSyncEnabled(true)
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)

        auth.confirmMigration()
        await coordinator.confirmGuestMigration(userId: "user-a", authState: auth)
        await coordinator.confirmGuestMigration(userId: "user-a", authState: auth)

        XCTAssertEqual(session.ownerKey, account)
        let uploads = await syncBackend.uploadCount
        XCTAssertEqual(uploads, 1)
        XCTAssertEqual(SyncQueueManager.shared.pendingCount(ownerKey: account), 0)
        XCTAssertEqual(SyncQueueManager.shared.pendingCount(ownerKey: guest), 0)
    }

    func test_delayedRestoreFromA_isDiscardedAfterSwitchToB() async throws {
        let remote = TrainingSession(ownerKey: ownerContext.guestOwnerKey)
        let dto = TrainingSessionDTO(from: remote)
        let delayed = DelayedCoordinatorRestoreBackend(dto: dto)
        SyncRestoreService.shared.backend = delayed

        auth.login(user: AppUser(id: "user-a", provider: .apple))
        auth.setCloudSyncEnabled(true)
        let task = Task {
            await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)
        }
        await delayed.waitUntilRequested()

        auth.login(user: AppUser(id: "user-b", provider: .apple))
        await delayed.resume()
        await task.value

        let rows = try context.fetch(FetchDescriptor<TrainingSession>())
            .filter { $0.id.uuidString == dto.clientId }
        XCTAssertTrue(rows.isEmpty)
        XCTAssertEqual(ownerContext.ownerKey, OwnerKey.account("user-b"))
    }

    func testDuplicateLoginAndForegroundJoinCurrentFullRestore() async throws {
        let row = TrainingSession(ownerKey: OwnerKey.account("user-a"))
        let delayed = DelayedCoordinatorRestoreBackend(dto: TrainingSessionDTO(from: row))
        SyncRestoreService.shared.backend = delayed
        auth.login(user: AppUser(id: "user-a", provider: .apple)); auth.setCloudSyncEnabled(true)
        let task = Task { await coordinator.handleCompletedLogin(userId: "user-a", authState: auth) }
        await delayed.waitUntilRequested()
        await coordinator.syncActiveAccount(mode: .incremental, authState: auth)
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)
        await delayed.resume(); await task.value
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 1)
        XCTAssertNotNil(SyncRestoreService.shared.anchor(.sessions, userId: "user-a"))
        let angleRequests = await delayed.angleFetchCount
        XCTAssertEqual(angleRequests, 1); XCTAssertNil(coordinator.syncingOwnerKey)
        XCTAssertNil(auth.errorMessage)
    }

    func test_cloudSyncDeclined_blocksLoginForegroundAndKeepsQueue() async throws {
        let account = OwnerKey.account("user-a")
        let session = TrainingSession(ownerKey: account)
        context.insert(session)
        context.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession,
                                      entityId: session.id, operation: SyncOperation.create, ownerKey: account))
        try context.save()
        auth.login(user: AppUser(id: "user-a", provider: .apple))
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)
        auth.setCloudSyncEnabled(false)
        await coordinator.syncActiveAccount(mode: .incremental, authState: auth)
        auth.login(user: AppUser(id: "user-a", provider: .apple))
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)
        XCTAssertFalse(auth.showCloudSyncPrompt)
        let uploads = await syncBackend.uploadCount
        let fetches = await restoreBackend.fetchCount
        XCTAssertEqual(uploads, 0)
        XCTAssertEqual(fetches, 0)
        XCTAssertEqual(SyncQueueManager.shared.pendingCount(ownerKey: account), 1)
        auth.setCloudSyncEnabled(true)
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)
        let enabledUploads = await syncBackend.uploadCount
        let enabledFetches = await restoreBackend.fetchCount
        XCTAssertEqual(enabledUploads, 1)
        XCTAssertEqual(enabledFetches, 2)
    }

    func test_disableWhileDownloading_discardsResponseAndStopsNextRequest() async throws {
        let remote = TrainingSession(ownerKey: ownerContext.guestOwnerKey)
        let delayed = DelayedCoordinatorRestoreBackend(dto: TrainingSessionDTO(from: remote))
        SyncRestoreService.shared.backend = delayed
        auth.login(user: AppUser(id: "user-a", provider: .apple))
        auth.setCloudSyncEnabled(true)
        let task = Task { await coordinator.handleCompletedLogin(userId: "user-a", authState: auth) }
        await delayed.waitUntilRequested()
        auth.setCloudSyncEnabled(false)
        await delayed.resume()
        await task.value
        XCTAssertTrue(try context.fetch(FetchDescriptor<TrainingSession>()).isEmpty)
        XCTAssertNil(SyncRestoreService.shared.anchor(.sessions, userId: "user-a"))
        let angles = await delayed.angleFetchCount
        XCTAssertEqual(angles, 0)
    }

    func test_declineLogoutReloginEnable_restoresRemoteRecordAndNotifiesAfterSave() async throws {
        let remote = TrainingSession(ownerKey: OwnerKey.account("user-a"))
        remote.note = "来自云端的训练心得"
        let delayed = DelayedCoordinatorRestoreBackend(dto: TrainingSessionDTO(from: remote))
        SyncRestoreService.shared.backend = delayed
        auth.login(user: AppUser(id: "user-a", provider: .apple))
        auth.setCloudSyncEnabled(false)
        await auth.logout()
        auth.login(user: AppUser(id: "user-a", provider: .apple))
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)
        XCTAssertFalse(auth.cloudSyncEnabled)
        XCTAssertTrue(try context.fetch(FetchDescriptor<TrainingSession>()).isEmpty)

        let notification = expectation(forNotification: .didRestoreAccountData, object: nil) {
            $0.object as? String == OwnerKey.account("user-a")
        }
        auth.setCloudSyncEnabled(true)
        let task = Task { await coordinator.handleCompletedLogin(userId: "user-a", authState: auth) }
        await delayed.waitUntilRequested()
        // Foreground activation during a full restore must not invalidate that restore.
        await coordinator.syncActiveAccount(mode: .incremental, authState: auth)
        await delayed.resume()
        await task.value
        await fulfillment(of: [notification], timeout: 2)
        let stored = try context.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(stored.count, 1)
        XCTAssertEqual(stored.first?.id, remote.id)
        XCTAssertEqual(stored.first?.note, remote.note)
        XCTAssertEqual(stored.first?.ownerKey, OwnerKey.account("user-a"))
        XCTAssertNil(auth.errorMessage)
        XCTAssertNil(coordinator.syncingOwnerKey)
        XCTAssertTrue(coordinator.statusMessage?.contains("恢复 1 条训练记录") == true)
    }

    func test_failedRestoreIsVisible_andRetryClearsFailure() async throws {
        SyncRestoreService.shared.backend = FailingCoordinatorRestoreBackend()
        auth.login(user: AppUser(id: "user-a", provider: .apple))
        auth.setCloudSyncEnabled(true)
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)
        XCTAssertNotNil(auth.errorMessage)
        XCTAssertEqual(coordinator.statusMessage, "同步未完成，请重试。本机记录已保留。")
        XCTAssertNil(coordinator.syncingOwnerKey)
        SyncRestoreService.shared.backend = restoreBackend
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)
        XCTAssertNil(auth.errorMessage)
        XCTAssertTrue(coordinator.statusMessage?.hasPrefix("同步完成") == true)
    }

    func test_declinedGuestMerge_canBeOfferedAgainWithoutChangingOwner() async throws {
        let guest = TrainingSession(ownerKey: ownerContext.guestOwnerKey)
        context.insert(guest)
        try context.save()
        auth.login(user: AppUser(id: "user-a", provider: .apple))
        auth.setCloudSyncEnabled(true)
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)
        auth.dismissMigration()
        await coordinator.declineGuestMigration(userId: "user-a", authState: auth)
        XCTAssertEqual(guest.ownerKey, ownerContext.guestOwnerKey)
        await auth.logout()
        auth.login(user: AppUser(id: "user-a", provider: .apple))
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth, offerGuestMigration: false)
        // Manual sync offers the separate guest decision again.
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)
        XCTAssertTrue(auth.showMigrationPrompt)
        auth.confirmMigration()
        await coordinator.confirmGuestMigration(userId: "user-a", authState: auth)
        XCTAssertEqual(guest.ownerKey, OwnerKey.account("user-a"))
        XCTAssertEqual(try context.fetch(FetchDescriptor<TrainingSession>()).count, 1)
    }

    func test_rejectedUploadRemainsRetryable_andDisabledQueueDoesNotUpload() async throws {
        let account = OwnerKey.account("user-a")
        let record = TrainingSession(ownerKey: account)
        context.insert(record)
        try context.save()
        SyncQueueManager.shared.enqueue(entityType: SyncEntityType.trainingSession,
                                        entityId: record.id, operation: SyncOperation.create,
                                        ownerKey: account)
        auth.login(user: AppUser(id: "user-a", provider: .apple))
        auth.setCloudSyncEnabled(false)
        await SyncQueueManager.shared.processQueue(authState: auth)
        let disabledCalls = await syncBackend.uploadCount
        XCTAssertEqual(disabledCalls, 0)
        XCTAssertEqual(SyncQueueManager.shared.pendingCount(ownerKey: account), 1)
        await syncBackend.setFailure(.serverError(statusCode: 400, message: "rejected"))
        auth.setCloudSyncEnabled(true)
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)
        XCTAssertNotNil(auth.errorMessage)
        XCTAssertEqual(SyncQueueManager.shared.pendingCount(ownerKey: account), 1)
        await syncBackend.setFailure(nil)
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)
        XCTAssertNil(auth.errorMessage)
        XCTAssertEqual(SyncQueueManager.shared.pendingCount(ownerKey: account), 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<TrainingSession>()).first?.id, record.id)
    }

    func test_pendingDeletionCleanupRetriesOnNextConfigure() async throws {
        let account = OwnerKey.account("deleted-user")
        let session = TrainingSession(ownerKey: account)
        context.insert(session)
        context.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession,
                                       entityId: session.id,
                                       operation: SyncOperation.update,
                                       ownerKey: account))
        try context.save()

        let beforeRestart = makeCoordinator()
        beforeRestart.markAccountDeletionForLocalCleanup(userId: "deleted-user")
        XCTAssertEqual(beforeRestart.pendingDeletionCleanupUserIds, Set(["deleted-user"]))

        let afterRestart = makeCoordinator()
        afterRestart.configure(context: context)
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while !afterRestart.pendingDeletionCleanupUserIds.isEmpty && ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        let id = session.id
        let durable = try XCTUnwrap(ModelContext(container).fetch(FetchDescriptor<TrainingSession>(predicate: #Predicate { $0.id == id })).first)
        XCTAssertEqual(durable.ownerKey, ownerContext.guestOwnerKey)
        XCTAssertEqual(SyncQueueManager.shared.pendingCount(ownerKey: account), 0)
        XCTAssertEqual(SyncQueueManager.shared.pendingCount(ownerKey: ownerContext.guestOwnerKey), 0)
        XCTAssertTrue(afterRestart.pendingDeletionCleanupUserIds.isEmpty)
    }
}

private struct CoordinatorAuthBackend: AuthSessionBackend {
    func fetchProfile() async throws -> UserDTO { throw AppError.authRequired }
    func logout() async {}
}

private struct CoordinatorCredentialStore: AuthCredentialStore {
    var hasRefreshToken: Bool { false }
    func clearAll() {}
}

private actor CoordinatorSyncBackend: SyncBackend {
    private(set) var uploadCount = 0
    private var failure: AppError?
    func setFailure(_ error: AppError?) { failure = error }
    func uploadSession(_ dto: TrainingSessionDTO, accountID: String) async throws {
        uploadCount += 1
        if let failure { throw failure }
    }
    func uploadAngleTest(_ dto: AngleTestDTO, accountID: String) async throws { uploadCount += 1 }
    func deleteSession(clientId: String, accountID: String) async throws { uploadCount += 1 }
}

private actor CoordinatorRestoreBackend: SyncRestoreBackend {
    private(set) var fetchCount = 0
    func fetchSessions(after: Date?, accountID: String) async throws -> [SyncedRecord<TrainingSessionDTO>] {
        fetchCount += 1
        return []
    }
    func fetchAngleTests(after: Date?, accountID: String) async throws -> [SyncedRecord<AngleTestDTO>] {
        fetchCount += 1
        return []
    }
}

private actor DelayedCoordinatorRestoreBackend: SyncRestoreBackend {
    private let dto: TrainingSessionDTO
    private(set) var angleFetchCount = 0
    private var requested = false
    private var requestWaiters: [CheckedContinuation<Void, Never>] = []
    private var resumeContinuation: CheckedContinuation<Void, Never>?

    init(dto: TrainingSessionDTO) { self.dto = dto }

    func fetchSessions(after: Date?, accountID: String) async throws -> [SyncedRecord<TrainingSessionDTO>] {
        requested = true
        requestWaiters.forEach { $0.resume() }
        requestWaiters.removeAll()
        await withCheckedContinuation { resumeContinuation = $0 }
        return try Self.records(dto)
    }

    func fetchAngleTests(after: Date?, accountID: String) async throws -> [SyncedRecord<AngleTestDTO>] { angleFetchCount += 1; return [] }

    func waitUntilRequested() async {
        if requested { return }
        await withCheckedContinuation { requestWaiters.append($0) }
    }

    func resume() {
        resumeContinuation?.resume()
        resumeContinuation = nil
    }

    private static func records(_ dto: TrainingSessionDTO) throws
        -> [SyncedRecord<TrainingSessionDTO>] {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(dto)
        var object = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        object["updatedAt"] = "2026-09-03T00:00:00.000Z"
        let payload = try JSONSerialization.data(withJSONObject: [object])
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = APIDateCoding.decodingStrategy
        return try decoder.decode([SyncedRecord<TrainingSessionDTO>].self, from: payload)
    }
}

private struct FailingCoordinatorRestoreBackend: SyncRestoreBackend {
    func fetchSessions(after: Date?, accountID: String) async throws -> [SyncedRecord<TrainingSessionDTO>] {
        throw AppError.networkError("offline")
    }
    func fetchAngleTests(after: Date?, accountID: String) async throws -> [SyncedRecord<AngleTestDTO>] {
        throw AppError.networkError("offline")
    }
}

@MainActor
private struct CoordinatorFormationBackend: CustomFormationSyncBackend {
    func mutate(_ operation: FormationMutation, userID: String) async throws -> FormationMutationResponse {
        .init(conflict: false, record: .init(clientId: operation.clientId, revision: operation.baseRevision + 1,
            deleted: operation.deleted, schemaVersion: 1, template: operation.template, modifiedAt: Date()))
    }
    func changes(after: Int, through: Int?, userID: String) async throws -> FormationChangePage {
        .init(records: [], next: after, through: after, hasMore: false)
    }
}
