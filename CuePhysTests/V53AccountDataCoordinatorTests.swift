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

    func test_deletionNotice_blocksOtherSheetsUntilDismissal() throws {
        auth.accountNotice = try XCTUnwrap(AccountNotice.deletion(appleRevocation: nil, wasAppleUser: true,
                                                    localDataPreserved: true, clearedAvatarCache: true))
        XCTAssertNotNil(auth.errorMessage)
        XCTAssertEqual(auth.accountNotice?.title, .deletionComplete)
        auth.accountNotice = nil
        XCTAssertNil(auth.errorMessage)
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
    func testGuestExitLeavesTrainingAndQueueWithSameOwner() async throws {
        let guest = ownerContext.guestOwnerKey
        let session = TrainingSession(ownerKey: guest)
        session.note = "本机训练"
        context.insert(session)
        context.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession, entityId: session.id,
                                       operation: SyncOperation.create, ownerKey: guest))
        try context.save()
        func checkLocalData() throws {
            let reader = ModelContext(container)
            let records = try reader.fetch(FetchDescriptor<TrainingSession>())
            XCTAssertEqual(records.map(\.id), [session.id])
            XCTAssertEqual(records.first?.note, "本机训练")
            XCTAssertEqual(records.first?.ownerKey, guest)
            let queue = try reader.fetch(FetchDescriptor<SyncPendingItem>())
            XCTAssertEqual(queue.map(\.entityId), [session.id])
            XCTAssertEqual(queue.first?.ownerKey, guest)
            XCTAssertEqual(ownerContext.ownerKey, guest)
            XCTAssertFalse(auth.pendingMigration)
            XCTAssertFalse(auth.cloudSyncEnabled)
        }
        auth.loginAnonymously()
        for restricted in [false, true] {
            if restricted { auth.chooseLocalTrainingForAge() }
            auth.exitGuestMode()
            XCTAssertTrue(auth.hasExitedGuestMode)
            try checkLocalData()
            auth.reenterGuestMode()
            XCTAssertEqual(auth.localTrainingOnly, restricted)
            try checkLocalData()
        }
        let uploads = await syncBackend.uploadCount
        let fetches = await restoreBackend.fetchCount
        XCTAssertEqual(uploads, 0)
        XCTAssertEqual(fetches, 0)
    }

    func testRestrictedGuestExitNeverMakesProtectedRecordsImportable() async throws {
        try await verifyProtectedRecordsAfterLogin(reconfirmToday: false)
    }

    func testCorrectedAgeDoesNotTransferProtectedRecords() async throws {
        try await verifyProtectedRecordsAfterLogin(reconfirmToday: true)
    }

    private func verifyProtectedRecordsAfterLogin(reconfirmToday: Bool) async throws {
        auth.chooseLocalTrainingForAge()
        let guest = ownerContext.guestOwnerKey
        let session = TrainingSession(ownerKey: guest)
        context.insert(session)
        context.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession, entityId: session.id,
                                       operation: SyncOperation.create, ownerKey: guest))
        try context.save()
        auth.exitGuestMode()
        if !reconfirmToday {
            defaults.set("2000-01-01", forKey: AuthState.localOnlyDayKey(in: defaults))
        }
        XCTAssertTrue(auth.hasExitedGuestMode)
        XCTAssertEqual(auth.localTrainingOnly, reconfirmToday)
        auth.login(user: AppUser(id: "user-a", provider: .apple), ageReconfirmedAfterExit: reconfirmToday)
        auth.setCloudSyncEnabled(true)
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)
        XCTAssertTrue(auth.isLoggedIn)
        XCTAssertFalse(auth.canImportGuestData)
        XCTAssertFalse(auth.showMigrationPrompt)
        XCTAssertEqual(session.ownerKey, guest)
        XCTAssertEqual(SyncQueueManager.shared.pendingCount(ownerKey: guest), 1)
        let uploads = await syncBackend.uploadCount
        XCTAssertEqual(uploads, 0)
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
        XCTAssertFalse(auth.showCloudSyncPrompt)
        XCTAssertEqual(coordinator.syncStatus, .message(.syncAwaitingMerge))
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

    #if DEBUG
    func test_confirmMigration_corruptGuestPayload_retriesOnceAfterLocalRepair() async throws {
        // Login notifications are process-wide. Use only this fixture's identity and store.
        let host = CurrentOwnerContext.shared, originalOwner = host.ownerKey
        guard ownerContext !== host, container.configurations.allSatisfy({ $0.isStoredInMemoryOnly }) else {
            return XCTFail("Guest migration requires an isolated owner and an in-memory store")
        }
        defer {
            XCTAssertTrue(CurrentOwnerContext.shared === host)
            XCTAssertEqual(host.ownerKey, originalOwner)
        }
        let userID = "migration-" + UUID().uuidString
        let guest = ownerContext.guestOwnerKey, account = OwnerKey.account(userID)
        let bank = try SpatialQuizBank.load(.masse)
        guard !bank.questions.isEmpty else { return XCTFail("Missing spatial quiz questions") }
        var record = SpatialQuizRecord(owner: guest, mode: .masse, configuration: .init(),
                                       bank: bank, questions: Array(bank.questions.prefix(15)))
        let question = record.current
        let pending = SpatialQuizRecord.Pending(id: UUID(), questionID: question.id, input: question.source.reference,
                                                submittedAt: Date(), premium: true)
        record.pending = pending
        record.draft = pending.input
        record.phase = .calculating
        let result = SpatialQuizPhysics.solve(board: question.source.board, input: pending.input)
        record.accept(try SpatialQuizShot.make(result, pending: pending, question: question))
        let first = try XCTUnwrap(record.firstAnswers.first)
        let valid = try record.encodedPayload()
        let damaged = Data(valid.prefix(3))
        XCTAssertThrowsError(try SpatialQuizRecord.decodePayload(damaged))
        let quiz = TrainingSession(kind: record.mode.kind, ownerKey: guest)
        quiz.id = record.id
        quiz.date = record.startedAt
        quiz.sourceKind = record.mode.kind
        quiz.sourceId = record.mode.kind
        quiz.sourceTitleSnapshot = record.displayName
        quiz.sourcePayloadVersion = SpatialQuizRecord.version
        quiz.sourcePayloadSnapshot = damaged
        let ordinary = TrainingSession(ownerKey: guest)
        quiz.note = "旧记录 · masse"
        ordinary.note = "保留原筆記 · 8"
        let notes = [quiz.id: quiz.note, ordinary.id: ordinary.note]
        let items = [quiz, ordinary].map { row in
            context.insert(row)
            let item = SyncPendingItem(entityType: SyncEntityType.trainingSession, entityId: row.id,
                                       operation: SyncOperation.create, ownerKey: guest)
            context.insert(item)
            return item
        }
        try context.save()
        let queueIDs = items.map { ($0.id, $0.entityId) }

        auth.login(user: AppUser(id: userID, provider: .apple))
        auth.setCloudSyncEnabled(true)
        await coordinator.handleCompletedLogin(userId: userID, authState: auth)
        XCTAssertTrue(auth.showMigrationPrompt && auth.pendingMigration)
        auth.confirmMigration()
        await coordinator.confirmGuestMigration(userId: userID, authState: auth)
        XCTAssertNil(auth.accountNotice)
        XCTAssertEqual(coordinator.syncStatus, .message(.syncMigrationFailed))
        await coordinator.handleCompletedLogin(userId: userID, authState: auth, trigger: .syncNow)
        XCTAssertTrue(auth.showMigrationPrompt && auth.pendingMigration)
        auth.confirmMigration()
        await coordinator.confirmGuestMigration(userId: userID, authState: auth)
        let notice = try XCTUnwrap(auth.accountNotice)
        XCTAssertEqual(notice, .migrationFailed)
        for (language, title, message) in [
            (CueLanguage.simplified, "同步失败", "本机数据迁移失败，尚未上传，请稍后重试"),
            (.traditional, "同步失敗", "無法移轉此裝置上的資料，尚未上傳。請稍後再試。"),
            (.english, "Sync failed", "Couldn’t transfer local data. Nothing was uploaded. Try again later.")
        ] {
            let display = language.presentationLanguage(requiring: notice.requiredKeys)
            XCTAssertEqual(display, language)
            XCTAssertEqual(display.text(notice.title), title)
            XCTAssertEqual(notice.message(in: display), message)
        }
        let failedUploads = await syncBackend.uploadCount, failedReads = await restoreBackend.fetchCount
        XCTAssertEqual(failedUploads, 0)
        XCTAssertEqual(failedReads, 0)
        XCTAssertEqual(quiz.ownerKey, guest)
        XCTAssertEqual(ordinary.ownerKey, guest)
        XCTAssertEqual(quiz.sourcePayloadSnapshot, damaged)
        let reader = ModelContext(container)
        let rows = try reader.fetch(FetchDescriptor<TrainingSession>())
        let queue = try reader.fetch(FetchDescriptor<SyncPendingItem>())
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(queue.count, 2)
        for (key, sessionID) in queueIDs {
            let item = try XCTUnwrap(queue.first { $0.id == key })
            XCTAssertEqual(item.ownerKey, guest)
            XCTAssertEqual(item.entityType, SyncEntityType.trainingSession)
            XCTAssertEqual(item.operation, SyncOperation.create)
            XCTAssertEqual(item.entityId, sessionID)
            let row = try XCTUnwrap(rows.first { $0.id == sessionID })
            XCTAssertEqual(row.ownerKey, guest)
            XCTAssertEqual(row.note, notes[sessionID])
            XCTAssertEqual(row.sourcePayloadSnapshot, sessionID == record.id ? damaged : nil)
        }

        // Only this test restores the original bytes. A manual sync asks for consent again.
        auth.accountNotice = nil
        quiz.sourcePayloadSnapshot = valid
        try context.save()
        await coordinator.handleCompletedLogin(userId: userID, authState: auth, trigger: .syncNow)
        XCTAssertTrue(auth.showMigrationPrompt && auth.pendingMigration)
        let beforeConsent = await syncBackend.uploadCount, beforeReads = await restoreBackend.fetchCount
        XCTAssertEqual(beforeConsent, 0)
        XCTAssertEqual(beforeReads, 0)
        auth.confirmMigration()
        await coordinator.confirmGuestMigration(userId: userID, authState: auth)
        await coordinator.confirmGuestMigration(userId: userID, authState: auth)
        XCTAssertNil(auth.accountNotice)
        XCTAssertEqual(quiz.ownerKey, account)
        XCTAssertEqual(ordinary.ownerKey, account)
        let uploads = await syncBackend.sessionUploads
        let total = await syncBackend.uploadCount, reads = await restoreBackend.fetchCount
        XCTAssertEqual(total, 2)
        XCTAssertEqual(reads, 2)
        XCTAssertEqual(uploads.count, 2)
        let verified = ModelContext(container)
        XCTAssertEqual(try verified.fetchCount(FetchDescriptor<SyncPendingItem>()), 0)
        let migrated = try verified.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(migrated.count, 2)
        for (sessionID, note) in notes {
            let row = try XCTUnwrap(migrated.first { $0.id == sessionID })
            let sent = try XCTUnwrap(uploads.first { $0.dto.clientId == sessionID.uuidString })
            XCTAssertEqual(row.ownerKey, account)
            XCTAssertEqual(row.note, note)
            XCTAssertEqual(sent.accountID, userID)
            XCTAssertEqual(sent.dto.note, note)
            XCTAssertEqual(sent.dto.sourcePayloadSnapshot, row.sourcePayloadSnapshot)
        }
        let stored = try XCTUnwrap(migrated.first { $0.id == record.id })
        let payload = try SpatialQuizRecord.decodePayload(XCTUnwrap(stored.sourcePayloadSnapshot))
        XCTAssertEqual(payload.ownerKey, account)
        XCTAssertEqual(payload.id, record.id)
        XCTAssertEqual(payload.firstAnswers.map(\.id), [first.id])
        XCTAssertEqual(payload.firstAnswers.first?.input, first.input)
        XCTAssertEqual(payload.firstAnswers.first?.outcome, first.outcome)
    }
    #endif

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

    func testStaleIdentityAndMigrationNotificationsDoNotCancelCurrentRestore() async throws {
        let row = TrainingSession(ownerKey: OwnerKey.account("user-a"))
        let delayed = DelayedCoordinatorRestoreBackend(dto: TrainingSessionDTO(from: row))
        SyncRestoreService.shared.backend = delayed
        auth.login(user: AppUser(id: "user-a", provider: .apple))
        auth.setCloudSyncEnabled(true)
        let task = Task { await coordinator.handleCompletedLogin(userId: "user-a", authState: auth) }
        await delayed.waitUntilRequested()

        // A delayed login from the previous account and duplicate migration
        // callbacks must not revoke the active account's download.
        await coordinator.handleCompletedLogin(userId: "old-user", authState: auth)
        await coordinator.confirmGuestMigration(userId: "user-a", authState: auth)
        await coordinator.declineGuestMigration(userId: "user-a", authState: auth)
        await delayed.resume()
        await task.value

        let rows = try ModelContext(container).fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(rows.map(\.id), [row.id])
        let angleRequests = await delayed.angleFetchCount
        XCTAssertEqual(angleRequests, 1)
        XCTAssertNotNil(SyncRestoreService.shared.anchor(.sessions, userId: "user-a"))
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
        XCTAssertFalse(auth.cloudSyncEnabled)
        XCTAssertFalse(auth.pendingMigration)
        XCTAssertFalse(auth.showMigrationPrompt)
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
        XCTAssertEqual(coordinator.statusMessage, "同步完成，本次新增 1 条训练记录、0 条成绩，自定义球形已同步。")
    }

    func test_failedRestoreIsVisible_andRetryClearsFailure() async throws {
        SyncRestoreService.shared.backend = FailingCoordinatorRestoreBackend()
        auth.login(user: AppUser(id: "user-a", provider: .apple))
        auth.setCloudSyncEnabled(true)
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)
        XCTAssertNil(auth.accountNotice)
        XCTAssertEqual(coordinator.syncStatus, .message(.syncIncomplete))
        await coordinator.syncActiveAccount(mode: .incremental, authState: auth)
        XCTAssertNil(auth.accountNotice)
        XCTAssertEqual(coordinator.syncStatus, .message(.syncIncomplete))
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth, trigger: .syncNow)
        XCTAssertNotNil(auth.errorMessage)
        XCTAssertEqual(coordinator.statusMessage, "同步未完成，请重试。本机记录已保留。")
        XCTAssertEqual(auth.accountNotice, .syncIncomplete)
        XCTAssertEqual(coordinator.syncStatus, .message(.syncIncomplete))
        for language in CueLanguage.available {
            XCTAssertEqual(coordinator.syncStatus?.text(in: language), auth.accountNotice?.message(in: language))
        }
        XCTAssertNil(coordinator.syncingOwnerKey)
        auth.accountNotice = nil
        await coordinator.syncActiveAccount(mode: .incremental, authState: auth)
        XCTAssertNil(auth.accountNotice)
        XCTAssertEqual(coordinator.syncStatus, .message(.syncIncomplete))
        SyncRestoreService.shared.backend = restoreBackend
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)
        XCTAssertNil(auth.errorMessage)
        XCTAssertTrue(coordinator.statusMessage?.hasPrefix("同步完成") == true)
    }

    func testManualSyncKeepsItsTriggerThroughDeclineButAutomaticRetryIsSilent() async throws {
        context.insert(TrainingSession(ownerKey: ownerContext.guestOwnerKey))
        try context.save()
        SyncRestoreService.shared.backend = FailingCoordinatorRestoreBackend()
        auth.login(user: AppUser(id: "user-a", provider: .apple))
        auth.setCloudSyncEnabled(true)
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth, trigger: .syncNow)
        XCTAssertTrue(auth.showMigrationPrompt)
        auth.dismissMigration()
        await coordinator.declineGuestMigration(userId: "user-a", authState: auth)
        XCTAssertEqual(auth.accountNotice, .syncIncomplete)
        auth.accountNotice = nil
        SyncRestoreService.shared.backend = restoreBackend
        await syncBackend.setFailure(.networkError("offline"))
        let owner = OwnerKey.account("user-a")
        let session = TrainingSession(ownerKey: owner)
        context.insert(session)
        context.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession, entityId: session.id,
                                       operation: SyncOperation.create, ownerKey: owner))
        try context.save()
        // Let the manual failure's own retry fire, without a new foreground or network event.
        let deadline = ContinuousClock.now.advanced(by: .seconds(8))
        while await restoreBackend.fetchCount < 2 || coordinator.syncingOwnerKey != nil {
            guard ContinuousClock.now < deadline else { return XCTFail("Automatic retry did not finish") }
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertNil(auth.accountNotice)
        XCTAssertEqual(coordinator.syncStatus, .message(.syncIncomplete))
        XCTAssertEqual(try SyncQueueManager.shared.durablePendingCount(ownerKey: owner), 1)
    }

    func testBusyLocalStoreDefersBothUploadsThenAutomaticallyDrainsQueue() async throws {
        let owner = OwnerKey.account("user-a")
        let session = TrainingSession(ownerKey: owner)
        let score = AngleTestResult(actualAngle: 30, userAngle: 31, pocketType: "corner", ownerKey: owner)
        context.insert(session)
        context.insert(score)
        for (kind, id) in [(SyncEntityType.trainingSession, session.id), (SyncEntityType.angleTestResult, score.id)] {
            context.insert(SyncPendingItem(entityType: kind, entityId: id, operation: SyncOperation.create, ownerKey: owner))
        }
        try context.save()
        auth.login(user: AppUser(id: "user-a", provider: .apple))
        auth.setCloudSyncEnabled(true)
        let store = try XCTUnwrap(container)
        let busy = expectation(description: "Local database transaction is active")
        let release = DispatchSemaphore(value: 0)
        defer { release.signal() }
        let writer = Task.detached {
            TrainingReadCommit.transaction(in: store) {
                busy.fulfill()
                XCTAssertEqual(release.wait(timeout: .now() + 5), .success)
            }
        }
        await fulfillment(of: [busy], timeout: 5)
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth, trigger: .syncNow)
        release.signal()
        await writer.value
        let initialUploads = await syncBackend.uploadCount
        XCTAssertEqual(initialUploads, 0)
        XCTAssertNil(auth.accountNotice)
        XCTAssertEqual(coordinator.syncStatus, .message(.syncContinuing))
        XCTAssertEqual(try SyncQueueManager.shared.durablePendingCount(ownerKey: owner), 2)
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while coordinator.syncStatus != .message(.syncUpToDate) {
            guard ContinuousClock.now < deadline else { return XCTFail("Pending uploads did not resume") }
            try await Task.sleep(for: .milliseconds(20))
        }
        let finalUploads = await syncBackend.uploadCount
        XCTAssertEqual(finalUploads, 2)
        XCTAssertEqual(try SyncQueueManager.shared.durablePendingCount(ownerKey: owner), 0)
        XCTAssertNil(auth.accountNotice)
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
        XCTAssertTrue(auth.cloudSyncEnabled)
        XCTAssertFalse(auth.pendingMigration)
        XCTAssertFalse(auth.showMigrationPrompt)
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
        XCTAssertNil(auth.accountNotice)
        XCTAssertEqual(coordinator.syncStatus, .message(.syncIncomplete))
        XCTAssertEqual(try SyncQueueManager.shared.durablePendingCount(ownerKey: account), 1)
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth, trigger: .syncNow)
        XCTAssertNotNil(auth.errorMessage)
        XCTAssertEqual(coordinator.statusOwnerKey, account)
        XCTAssertEqual(coordinator.syncStatus, .message(.syncIncomplete))
        let notice = try XCTUnwrap(auth.accountNotice)
        XCTAssertEqual(notice, .syncIncomplete)
        for language in CueLanguage.available {
            XCTAssertEqual(notice.message(in: language), language.text(.syncIncomplete))
            XCTAssertEqual(coordinator.syncStatus?.text(in: language), notice.message(in: language))
            XCTAssertFalse(notice.message(in: language).contains("rejected"))
        }
        XCTAssertEqual(SyncQueueManager.shared.pendingCount(ownerKey: account), 1)
        await syncBackend.setFailure(nil)
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth, trigger: .syncNow)
        XCTAssertNil(auth.errorMessage)
        XCTAssertNil(auth.accountNotice)
        XCTAssertEqual(coordinator.syncStatus, .message(.syncUpToDate))
        XCTAssertEqual(SyncQueueManager.shared.pendingCount(ownerKey: account), 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<TrainingSession>()).first?.id, record.id)
    }

    func testNoNewRecordsMessageDoesNotImplyEmptyAccount() async throws {
        auth.login(user: AppUser(id: "user-a", provider: .apple)); auth.setCloudSyncEnabled(true)
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)
        XCTAssertEqual(coordinator.statusMessage, "同步完成，本次没有新增训练记录或成绩，自定义球形已同步。")
    }

    func testNewSavedVersionDuringUploadSurvivesOldAcknowledgement() async throws {
        auth.login(user: AppUser(id: "user-a", provider: .apple)); auth.setCloudSyncEnabled(true)
        let key = ownerContext.ownerKey
        let row = TrainingSession(ownerKey: key); row.totalDurationMinutes = 1
        context.insert(row)
        context.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession, entityId: row.id, operation: SyncOperation.update, ownerKey: key))
        try context.saveTrainingChanges()
        let delayed = HeldCoordinatorUploadBackend()
        SyncQueueManager.shared.backend = delayed
        let task = Task { await coordinator.handleCompletedLogin(userId: "user-a", authState: auth) }
        await delayed.waitUntilRequested()
        row.totalDurationMinutes = 3
        context.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession, entityId: row.id, operation: SyncOperation.update, ownerKey: key))
        try context.saveTrainingChanges()
        await delayed.resume(); await task.value
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<SyncPendingItem>()), 1)
        XCTAssertFalse(coordinator.statusMessage?.hasPrefix("同步完成") == true)
        await coordinator.handleCompletedLogin(userId: "user-a", authState: auth)
        let values = await delayed.minutes
        XCTAssertEqual(values, [1, 3])
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<SyncPendingItem>()), 0)
        XCTAssertTrue(coordinator.statusMessage?.hasPrefix("同步完成") == true)
    }

    func testAccountSwitchDuringUploadKeepsOriginalOwnerQueue() async throws {
        try await verifyRevokedUpload(logout: false)
    }

    func testLogoutDuringUploadKeepsOriginalOwnerQueue() async throws {
        try await verifyRevokedUpload(logout: true)
    }

    private func verifyRevokedUpload(logout: Bool) async throws {
        auth.login(user: AppUser(id: "user-a", provider: .apple)); auth.setCloudSyncEnabled(true)
        let key = ownerContext.ownerKey
        let row = TrainingSession(ownerKey: key); context.insert(row)
        context.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession, entityId: row.id, operation: SyncOperation.update, ownerKey: key))
        try context.saveTrainingChanges()
        let delayed = HeldCoordinatorUploadBackend(); SyncQueueManager.shared.backend = delayed
        let task = Task { await coordinator.handleCompletedLogin(userId: "user-a", authState: auth) }
        await delayed.waitUntilRequested()
        if logout { await auth.logout() }
        else { auth.login(user: AppUser(id: "user-b", provider: .apple)) }
        await delayed.resume(); await task.value
        let reader = ModelContext(container)
        XCTAssertEqual(try reader.fetch(FetchDescriptor<SyncPendingItem>()).map(\.ownerKey), [key])
        XCTAssertEqual(try reader.fetch(FetchDescriptor<TrainingSession>()).map(\.ownerKey), [key])
        XCTAssertFalse(coordinator.statusMessage?.hasPrefix("同步完成") == true)
        XCTAssertNil(coordinator.syncingOwnerKey)
        let fetches = await restoreBackend.fetchCount; XCTAssertEqual(fetches, 0)
    }

    func testRevokingConsentDuringUploadKeepsWorkAndDoesNotReportSuccess() async throws {
        auth.login(user: AppUser(id: "user-a", provider: .apple)); auth.setCloudSyncEnabled(true)
        let key = ownerContext.ownerKey
        let row = TrainingSession(ownerKey: key); context.insert(row)
        context.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession, entityId: row.id, operation: SyncOperation.update, ownerKey: key))
        try context.saveTrainingChanges()
        let delayed = HeldCoordinatorUploadBackend(); SyncQueueManager.shared.backend = delayed
        let task = Task { await coordinator.handleCompletedLogin(userId: "user-a", authState: auth) }
        await delayed.waitUntilRequested(); auth.setCloudSyncEnabled(false)
        await delayed.resume(); await task.value
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<SyncPendingItem>()), 1)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 1)
        XCTAssertNil(coordinator.syncingOwnerKey)
        XCTAssertEqual(coordinator.statusMessage, "同步已停止，本机记录已保留。")
        let fetches = await restoreBackend.fetchCount
        XCTAssertEqual(fetches, 0)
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
    private(set) var sessionUploads: [(accountID: String, dto: TrainingSessionDTO)] = []
    private var failure: AppError?
    func setFailure(_ error: AppError?) { failure = error }
    func uploadSession(_ dto: TrainingSessionDTO, accountID: String) async throws {
        uploadCount += 1
        sessionUploads.append((accountID, dto))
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

private actor HeldCoordinatorUploadBackend: SyncBackend {
    private(set) var minutes: [Int] = []
    private var requested = false
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var release: CheckedContinuation<Void, Never>?
    func uploadSession(_ dto: TrainingSessionDTO, accountID: String) async throws {
        minutes.append(dto.totalDurationMinutes)
        if !requested {
            requested = true
            await withCheckedContinuation { continuation in
                release = continuation
                waiters.forEach { $0.resume() }; waiters.removeAll()
            }
        }
    }
    func uploadAngleTest(_ dto: AngleTestDTO, accountID: String) async throws {}
    func deleteSession(clientId: String, accountID: String) async throws {}
    func waitUntilRequested() async {
        if requested { return }
        await withCheckedContinuation { waiters.append($0) }
    }
    func resume() { release?.resume(); release = nil }
}

final class AccountNoticeTests: XCTestCase {
    func test_deletionOnlyReportsPendingStepsAndNeverEchoesServerText() throws {
        for state: String? in [nil, "alreadyDeleted", "revoked", "unknown server value"] {
            XCTAssertNil(AccountNotice.deletion(appleRevocation: state, wasAppleUser: false,
                                                localDataPreserved: true, clearedAvatarCache: true))
        }
        for state: String? in [nil, "alreadyDeleted", "manual"] {
            let notice = try XCTUnwrap(AccountNotice.deletion(appleRevocation: state, wasAppleUser: state != "manual",
                                                              localDataPreserved: true, clearedAvatarCache: true))
            XCTAssertEqual(notice.title, .deletionComplete)
            XCTAssertEqual(notice.message(in: .simplified), CueLanguage.simplified.text(.deletionAppleManual))
        }
        let cache = try XCTUnwrap(AccountNotice.deletion(appleRevocation: "unknown server value", wasAppleUser: true,
                                                         localDataPreserved: true, clearedAvatarCache: false))
        XCTAssertEqual(cache.title, .deletionComplete)
        XCTAssertEqual(cache.message(in: .simplified), CueLanguage.simplified.text(.deletionAvatarCache))
    }

    func test_deletionKeepsAppleFirstAndRecoveryTakesPrecedenceOverCache() throws {
        let pending = try XCTUnwrap(AccountNotice.deletion(appleRevocation: "pending", wasAppleUser: true,
                                                          localDataPreserved: false, clearedAvatarCache: false))
        let manual = try XCTUnwrap(AccountNotice.deletion(appleRevocation: "manual", wasAppleUser: true,
                                                         localDataPreserved: true, clearedAvatarCache: false))
        for language in CueLanguage.available {
            XCTAssertEqual(pending.message(in: language),
                           language.text(.deletionApplePending) + "\n" + language.text(.deletionGuestRecovery))
            XCTAssertEqual(manual.message(in: language),
                           language.text(.deletionAppleManual) + "\n" + language.text(.deletionAvatarCache))
            XCTAssertNotEqual(language.text(pending.title), language.text(.syncFailureTitle))
        }
        #if DEBUG
        XCTAssertEqual(CueLanguage.english.text(pending.title), "Account deleted")
        XCTAssertTrue(pending.message(in: .english).contains("guest mode"))
        XCTAssertEqual(CueLanguage.traditional.text(manual.title), "帳號已刪除")
        XCTAssertTrue(manual.message(in: .traditional).contains("快取"))
        var incomplete = CueLanguage.translations
        incomplete["en"]?.removeValue(forKey: CueLanguage.Key.deletionApplePending.rawValue)
        XCTAssertEqual(CueLanguage.english.presentationLanguage(requiring: pending.requiredKeys, in: incomplete), .simplified)
        #endif
    }

    func test_syncKeepsInspectionMigrationAndUploadFailuresDistinct() {
        let notices: [AccountNotice] = [.inspectionFailed, .migrationFailed, .syncIncomplete]
        for language in CueLanguage.available {
            XCTAssertTrue(notices.allSatisfy { $0.title == .syncFailureTitle })
            XCTAssertEqual(Set(notices.map { $0.message(in: language) }).count, 3)
            XCTAssertNotEqual(language.text(.syncConsentDecline), language.text(.syncMergeDecline))
        }
        #if DEBUG
        XCTAssertTrue(AccountNotice.migrationFailed.message(in: .english).contains("Nothing was uploaded"))
        XCTAssertTrue(AccountNotice.migrationFailed.message(in: .traditional).contains("尚未上傳"))
        XCTAssertTrue(AccountNotice.syncIncomplete.message(in: .english).contains("still on this device"))
        XCTAssertTrue(AccountSyncStatus.added(sessions: 1, scores: 0).text(in: .english).contains("1 practice session and 0 scores"))
        XCTAssertTrue(AccountSyncStatus.added(sessions: 3, scores: 1).text(in: .english).contains("3 practice sessions and 1 score."))
        XCTAssertTrue(AccountSyncStatus.added(sessions: 1, scores: 2).text(in: .traditional).contains("1 筆訓練紀錄、2 筆成績"))
        #endif
    }
}
