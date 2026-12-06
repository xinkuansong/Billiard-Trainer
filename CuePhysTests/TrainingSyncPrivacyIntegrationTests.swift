import SwiftData
import XCTest
@testable import CuePhys

/// Launch with the private fixture produced by tasks/launch-20261110/verify-sync-privacy.cjs.
@MainActor
final class TrainingSyncPrivacyIntegrationTests: XCTestCase {
    private struct Actor: Decodable { let id: String; let token: String }
    private struct Fixture: Decodable { let url: URL; let A: Actor; let B: Actor }
    private struct TokenStore: APITokenStore {
        let token: String?
        func load(_ key: KeychainService.Key) -> String? { key == .accessToken ? token : nil }
        func save(_ value: String, for key: KeychainService.Key) -> Bool { false }
    }
    private struct Session: AuthSessionBackend, AuthCredentialStore {
        var hasRefreshToken: Bool { false }
        func clearAll() {}
        func logout() async {}
        func fetchProfile() async throws -> UserDTO { throw AppError.authRequired }
    }

    func testGuestConsentAndOwnerIsolationAgainstLocalDatabase() async throws {
        let env = ProcessInfo.processInfo.environment
        guard let path = env["CUEPHYS_SYNC_FIXTURE"] ?? env["TEST_RUNNER_CUEPHYS_SYNC_FIXTURE"] else {
            throw XCTSkip("Requires the disposable loopback MongoDB fixture")
        }
        let f = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: URL(fileURLWithPath: path)))
        XCTAssertEqual(f.url.host, "127.0.0.1")
        guard f.url.host == "127.0.0.1", f.url.scheme == "http" else { throw URLError(.badURL) }

        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let owner = CurrentOwnerContext.shared
        let guest = owner.guestOwnerKey
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        let history = LocalTrainingSessionRepository(context: context, ownerContext: owner)
        let auth = AuthState(backend: Session(), credentials: Session(), defaults: defaults, ownerContext: owner)
        let queue = SyncQueueManager.shared
        let restore = SyncRestoreService.shared
        let previousDefaults = restore.defaults
        queue.configure(context: context)
        restore.configure(context: context)
        restore.defaults = defaults
        defer {
            queue.backend = LiveSyncBackend()
            restore.backend = LiveSyncRestoreBackend()
            restore.defaults = previousDefaults
            owner.useGuest()
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: folder)
        }

        // Real REST clients. Change the synthetic credential only on a login transition.
        func connect(_ actor: Actor?) -> AccountDataCoordinator {
            let api = APIClient(baseURL: f.url, tokenStore: TokenStore(token: actor?.token), notificationCenter: NotificationCenter())
            let service = BackendSyncService(api: api)
            queue.backend = LiveSyncBackend(service: service)
            restore.backend = LiveSyncRestoreBackend(service: service)
            let coordinator = AccountDataCoordinator(ownerContext: owner, defaults: defaults,
                formationService: CustomFormationSyncService(backend: FormationRESTBackend(client: api)),
                formationDirectory: folder, monitorNetwork: false)
            coordinator.configure(context: context)
            return coordinator
        }
        func checkpoint(_ phase: String) async throws {
            var request = URLRequest(url: f.url.appendingPathComponent("fixture/" + phase))
            request.httpMethod = "POST"
            let (_, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                XCTFail("Unexpected request or server record in the phase preceding " + phase)
                throw URLError(.badServerResponse)
            }
        }
        func practice(_ note: String) async throws {
            let vm = ActiveTrainingViewModel(mode: .free)
            defer { vm.cleanup() }
            vm.restDuration = 0
            await vm.loadDrills()
            vm.addDrill(try XCTUnwrap(DrillContentService.decodeDrillFromBundle(id: "drill_c001")))
            XCTAssertFalse(vm.drillSetsData.first?.isEmpty ?? true)
            vm.completeSet(drillIndex: 0, setIndex: 0)
            vm.saveTrainingNote(note)
            await vm.saveTraining(context: context)
            XCTAssertTrue(vm.didSaveSuccessfully, vm.saveError ?? note)
        }
        func visible(_ notes: [String]) async throws {
            let rows = try await history.fetchAll()
            XCTAssertEqual(rows.map(\.note).sorted(), notes.sorted())
            XCTAssertTrue(rows.allSatisfy { $0.ownerKey == owner.ownerKey })
        }

        try await checkpoint("guest")
        var sync = connect(nil)
        auth.loginAnonymously()
        try await practice("guest")
        await sync.syncActiveAccount(mode: .full, authState: auth)
        try await visible(["guest"])

        try await checkpoint("offA")
        sync = connect(f.A)
        auth.login(user: AppUser(id: f.A.id, provider: .apple))
        XCTAssertFalse(auth.cloudSyncEnabled)
        auth.setCloudSyncEnabled(false)
        await sync.handleCompletedLogin(userId: f.A.id, authState: auth)
        try await visible([])
        try await practice("account-a")
        await sync.syncActiveAccount(mode: .incremental, authState: auth)

        try await checkpoint("offB")
        await auth.logout()
        try await visible(["guest"])
        sync = connect(f.B)
        auth.login(user: AppUser(id: f.B.id, provider: .wechat))
        XCTAssertFalse(auth.cloudSyncEnabled)
        try await visible([])
        try await practice("account-b")
        await sync.syncActiveAccount(mode: .full, authState: auth)
        try await visible(["account-b"])

        try await checkpoint("beforeDecline")
        await auth.logout()
        sync = connect(f.A)
        auth.login(user: AppUser(id: f.A.id, provider: .apple))
        try await visible(["account-a"])
        auth.setCloudSyncEnabled(true)
        await sync.handleCompletedLogin(userId: f.A.id, authState: auth)
        XCTAssertTrue(auth.showMigrationPrompt)
        await sync.syncActiveAccount(mode: .incremental, authState: auth)

        try await checkpoint("decline")
        auth.dismissMigration()
        await sync.declineGuestMigration(userId: f.A.id, authState: auth)
        try await visible(["account-a"])
        XCTAssertEqual(queue.pendingCount(ownerKey: guest), 1)

        try await checkpoint("disabled")
        auth.setCloudSyncEnabled(false)
        try await practice("deferred-a")
        await sync.syncActiveAccount(mode: .full, authState: auth)
        try await visible(["account-a","deferred-a"])

        try await checkpoint("beforeAccept")
        auth.setCloudSyncEnabled(true)
        await sync.handleCompletedLogin(userId: f.A.id, authState: auth)
        XCTAssertTrue(auth.showMigrationPrompt)
        await sync.syncActiveAccount(mode: .incremental, authState: auth)

        try await checkpoint("accept")
        auth.confirmMigration()
        await sync.confirmGuestMigration(userId: f.A.id, authState: auth)
        try await visible(["account-a","deferred-a","guest"])
        XCTAssertEqual(queue.pendingCount(ownerKey: guest), 0)
        XCTAssertEqual(queue.pendingCount(ownerKey: owner.ownerKey), 0)

        try await checkpoint("syncB")
        await auth.logout()
        try await visible([])
        sync = connect(f.B)
        auth.login(user: AppUser(id: f.B.id, provider: .wechat))
        XCTAssertFalse(auth.cloudSyncEnabled)
        auth.setCloudSyncEnabled(true)
        await sync.handleCompletedLogin(userId: f.B.id, authState: auth)
        try await visible(["account-b","cloud-b"])

        try await checkpoint("offAgain")
        auth.setCloudSyncEnabled(false)
        try await practice("only-local-b")
        await sync.syncActiveAccount(mode: .incremental, authState: auth)
        try await visible(["account-b","cloud-b","only-local-b"])
        try await checkpoint("childGuest")
        await auth.logout()
        sync = connect(nil)
        auth.chooseLocalTrainingForAge()
        try await practice("private-child")
        await sync.syncActiveAccount(mode: .full, authState: auth)
        try await visible(["private-child"])
        XCTAssertFalse(auth.canImportGuestData)

        // A later eligible login on this installation may sync its own account only.
        try await checkpoint("afterChildGuest")
        defaults.set("2000-01-01", forKey: AuthState.localOnlyDayKey(in: defaults))
        sync = connect(f.A)
        auth.login(user: AppUser(id: f.A.id, provider: .apple))
        XCTAssertNil(auth.initialProfileImport)
        await sync.handleCompletedLogin(userId: f.A.id, authState: auth)
        XCTAssertFalse(auth.showMigrationPrompt)
        await sync.confirmGuestMigration(userId: f.A.id, authState: auth)
        try await visible(["account-a","deferred-a","guest"])
        await auth.logout()
        try await visible(["private-child"])
        try await checkpoint("done")
    }
}

/// Uses a separate disposable HTTP/Mongo server; never a production account.
@MainActor final class AccountDataRoundTripTests: XCTestCase {
    private struct Actor: Decodable { let id: String; let token: String }
    private struct Fixture: Decodable { let url: URL; let A: Actor }
    private struct Tokens: APITokenStore {
        let token: String
        func load(_ key: KeychainService.Key) -> String? { key == .accessToken ? token : nil }
        func save(_ value: String, for key: KeychainService.Key) -> Bool { false }
    }

    func testAllThirteenKindsThroughRealHTTPIntoFreshSQLite() async throws {
        let env = ProcessInfo.processInfo.environment
        guard let path = env["CUEPHYS_ACCOUNT_DATA_FIXTURE"] ?? env["TEST_RUNNER_CUEPHYS_ACCOUNT_DATA_FIXTURE"] else {
            throw XCTSkip("Requires the disposable account-data HTTP fixture")
        }
        let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: URL(fileURLWithPath: path)))
        guard fixture.url.host == "127.0.0.1", fixture.url.scheme == "http" else { throw URLError(.badURL) }
        let suite = "account-roundtrip-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults); owner.useAccount(userID: fixture.A.id)
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = ModelContext(container); context.autosaveEnabled = false
        try await seed(context: context, owner: owner)
        let rows = try context.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(rows.count, 13)
        XCTAssertEqual(Set(rows.map(\.kind)), Set(TrainingReadKind.allCases.map(\.rawValue)))
        let originals = rows.map { TrainingSessionDTO(from: $0) }
        let answers = try context.fetch(FetchDescriptor<AngleTestResult>()).map { AngleTestDTO(from: $0) }
        let api = APIClient(baseURL: fixture.url, tokenStore: Tokens(token: fixture.A.token), notificationCenter: NotificationCenter())
        let backend = BackendSyncService(api: api)
        for _ in 0..<2 {
            for dto in originals { try await backend.uploadSession(dto, accountID: fixture.A.id) }
            for dto in answers { try await backend.uploadAngleTest(dto, accountID: fixture.A.id) }
        }
        let downloaded = try await backend.fetchSessionsAfter(nil, accountID: fixture.A.id)
        let downloadedAnswers = try await backend.fetchAngleTestsAfter(nil, accountID: fixture.A.id)
        XCTAssertEqual(downloaded.count, 13)
        XCTAssertEqual(downloadedAnswers.count, answers.count)
        XCTAssertEqual(Set(downloaded.map { $0.payload.clientId }), Set(originals.map(\.clientId)))
        for dto in originals {
            let remote = try XCTUnwrap(downloaded.first { $0.payload.clientId == dto.clientId }?.payload)
            try assertTransport(dto, remote)
        }
        let folder = URL(fileURLWithPath: path).deletingLastPathComponent()
        let schema = Schema(versionedSchema: QiuJiSchemaV7.self)
        let destination = try ModelContainer(for: schema,
            configurations: ModelConfiguration(schema: schema, url: folder.appendingPathComponent("restored.store")))
        let lease = TrainingReadLease(ownerKey: owner.ownerKey)
        let worker = await SyncRestoreWorker.make(container: destination)
        var remaining = downloaded[...]
        while !remaining.isEmpty {
            let result = try await worker.sessions(remaining, limits: .init(), lease: lease, authorize: {}, persist: { try $0.save() })
            XCTAssertGreaterThan(result.processed, 0)
            guard result.processed > 0 else { throw URLError(.cannotParseResponse) }
            remaining = remaining.dropFirst(result.processed)
        }
        var angleRemaining = downloadedAnswers[...]
        while !angleRemaining.isEmpty {
            let result = try await worker.angles(angleRemaining, limits: .init(), lease: lease, authorize: {}, persist: { try $0.save() })
            XCTAssertGreaterThan(result.processed, 0)
            guard result.processed > 0 else { throw URLError(.cannotParseResponse) }
            angleRemaining = angleRemaining.dropFirst(result.processed)
        }
        let reader = ModelContext(destination)
        let restored = try reader.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(restored.count, 13)
        for row in restored {
            try assertTransport(try XCTUnwrap(originals.first { $0.clientId == row.id.uuidString }), TrainingSessionDTO(from: row))
            XCTAssertEqual(row.ownerKey, owner.ownerKey)
        }
        let restoredAnswers = try reader.fetch(FetchDescriptor<AngleTestResult>())
        XCTAssertEqual(Set(restoredAnswers.map(\.sessionId)), Set(answers.compactMap { $0.sessionId.flatMap(UUID.init(uuidString:)) }.map(Optional.some)))
        let store = await TrainingReadStore.make(container: destination)
        var complete = false
        for _ in 0..<100 { if try await store.step(lease: lease).complete { complete = true; break } }
        XCTAssertTrue(complete)
        let generation = TrainingReadCommit.generation(in: destination)
        let page = try await store.page(lease: lease, generation: generation)
        XCTAssertEqual(page.sessions.count, 13)
        XCTAssertTrue(page.sessions.allSatisfy { $0.state == .recorded && $0.appearsInHistory })
        let now = Date(), calendar = Calendar.current
        let interval = try XCTUnwrap(calendar.dateInterval(of: .month, for: now))
        let scope = TrainingReadScope(ownerKey: owner.ownerKey, now: now, calendar: calendar, contentVersion: "roundtrip")
        let monthly = try await TrainingAnalyticsRead.monthly(store: store, lease: lease, generation: generation, scope: scope, interval: interval)
        XCTAssertEqual(monthly.value.durationMinutes, originals.reduce(0) { $0 + $1.totalDurationMinutes })
        let stats = try await TrainingAnalyticsRead.statistics(store: store, lease: lease, generation: generation, scope: scope,
            start: interval.start, previousStart: calendar.date(byAdding: .month, value: -1, to: interval.start)!, range: .month, mapping: ["drill_c001": "fundamentals"])
        XCTAssertEqual(stats.totalDurationMinutes, 10)
        XCTAssertEqual(stats.minutesByKind.tool, 2)
        XCTAssertEqual(stats.durationBars.reduce(0) { $0 + $1.minutes }, 10)
        let accuracy = try XCTUnwrap(restored.first { $0.kind == TrainingSessionKind.simulatedAccuracy })
        let payload = try JSONDecoder().decode(AccuracyPracticeRecord.self, from: XCTUnwrap(accuracy.sourcePayloadSnapshot))
        XCTAssertEqual(payload.activeSeconds, 181.25)
        XCTAssertEqual(accuracy.totalDurationMinutes, 3)
        struct Ledger: Encodable {
            let accountID: String
            let records: [TrainingSessionDTO]
            let answers: [AngleTestDTO]
            let summaryMinutes: Int
            let trainingMinutes: Int
            let toolMinutes: Int
            let restoredKinds: [String]
        }
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(Ledger(accountID: fixture.A.id, records: downloaded.map(\.payload), answers: downloadedAnswers.map(\.payload),
            summaryMinutes: monthly.value.durationMinutes, trainingMinutes: stats.totalDurationMinutes,
            toolMinutes: stats.minutesByKind.tool, restoredKinds: page.sessions.map(\.kind).sorted()))
            .write(to: folder.appendingPathComponent("roundtrip-ledger.json"), options: .atomic)
    }

    private func assertTransport(_ expected: TrainingSessionDTO, _ actual: TrainingSessionDTO) throws {
        XCTAssertEqual(actual.date.timeIntervalSince1970, floor(expected.date.timeIntervalSince1970), accuracy: 0.001)
        let encoder = JSONEncoder()
        var a = try XCTUnwrap(JSONSerialization.jsonObject(with: encoder.encode(expected)) as? [String: Any])
        var b = try XCTUnwrap(JSONSerialization.jsonObject(with: encoder.encode(actual)) as? [String: Any])
        a.removeValue(forKey: "date"); b.removeValue(forKey: "date")
        XCTAssertEqual(a as NSDictionary, b as NSDictionary, expected.kind)
    }

    private func seed(context: ModelContext, owner: CurrentOwnerContext) async throws {
        let drill = TrainingSession(ownerKey: owner.ownerKey); context.insert(drill)
        drill.totalDurationMinutes = 7; drill.note = "隔离验收球台"
        let entry = DrillEntry(drillId: "drill_c001", drillNameZh: "直线练习"); context.insert(entry)
        entry.session = drill; drill.drillEntries = [entry]
        let set = DrillSet(setNumber: 1, targetBalls: 10, madeBalls: 6); context.insert(set)
        set.entry = entry; entry.sets = [set]
        let tool = TrainingSession(kind: TrainingSessionKind.tool, ownerKey: owner.ownerKey); context.insert(tool)
        tool.sourceId = "separationAngle"; tool.totalDurationMinutes = 2
        try context.saveTrainingChanges()
        let angles = LocalAngleTestRepository(context: context, ownerContext: owner)
        let first = AngleTestResult(actualAngle: 30, userAngle: 31, pocketType: "corner", ownerKey: owner.ownerKey)
        first.date = Date().addingTimeInterval(-180)
        try await angles.save(first)
        let last = AngleTestResult(actualAngle: 40, userAngle: 42, pocketType: "corner", ownerKey: owner.ownerKey)
        last.date = first.date.addingTimeInterval(180)
        try await angles.save(last)
        let prepared = try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 31)
        var accuracy = try AccuracyPracticeRecord(ownerKey: owner.ownerKey, is3D: false, configuration: .init(), bankFingerprint: prepared.fingerprint, questions: prepared.questions)
        accuracy.activeSeconds = 181.25
        let attempt = try accuracy.freezeAttempt()
        var prediction = ShotPrediction(); prediction.termination = .settled; prediction.recorder = TrajectoryRecorder()
        _ = accuracy.accept(.init(prediction: prediction, pocketIndex: 0), attemptID: attempt.id)
        try LocalAccuracyPracticeRepository(context: context, owner: owner).save(accuracy)
        let board = try XCTUnwrap(TrainingBankStore.load().draw(.init(), seed: 77).boards.first)
        let question = SeparationQuestion(id: UUID(), board: board, minimumCenterSpeed: 1, answer: .init(),
            answerDirection: .init(AccuracyTipSelector.referenceDirection(board)), target: [], audit: .init())
        var separation = SeparationPracticeRecord(ownerKey: owner.ownerKey, is3D: false, configuration: .init(), prepared: .init(fingerprint: "fixture", question: question))
        prediction.strikeDirection = AccuracyTipSelector.referenceDirection(board)
        separation.accept(try SeparationShot(question: question, input: .init(), prediction: prediction, surfaceY: BTTablePhysics.surfaceY))
        separation.activeSeconds = 125
        try LocalSeparationPracticeRepository(context: context, owner: owner).save(separation)
        do {
            print("ACCOUNT_ROUNDTRIP_SEED Bank")
            let prepared = try BankQuestionPreparer.prepare(.init(), seed: 31)
            var record = BankPracticeRecord(ownerKey: owner.ownerKey, is3D: false, configuration: .init(), prepared: prepared)
            record.accept(try BankShot(question: prepared.question, input: .init(), prediction: prediction, surfaceY: BTTablePhysics.surfaceY))
            record.activeSeconds = 125
            try LocalBankPracticeRepository(context: context, owner: owner).save(record)
        }
        do {
            print("ACCOUNT_ROUNDTRIP_SEED Kick")
            let prepared = try KickQuestionPreparer.prepare(.init(), seed: 31)
            var record = KickPracticeRecord(ownerKey: owner.ownerKey, is3D: false, configuration: .init(), prepared: prepared)
            record.accept(try KickShot(question: prepared.question, input: .init(), prediction: prediction, surfaceY: BTTablePhysics.surfaceY))
            record.activeSeconds = 125
            try LocalKickPracticeRepository(context: context, owner: owner).save(record)
        }
        do {
            print("ACCOUNT_ROUNDTRIP_SEED KBall")
            let prepared = try KBallQuestionPreparer.prepare(.init(), seed: 31)
            var record = KBallPracticeRecord(ownerKey: owner.ownerKey, is3D: false, configuration: .init(), prepared: prepared)
            record.accept(try KBallShot(question: prepared.question, input: .init(), prediction: prediction, surfaceY: BTTablePhysics.surfaceY))
            record.activeSeconds = 125
            try LocalKBallPracticeRepository(context: context, owner: owner).save(record)
        }
        do {
            print("ACCOUNT_ROUNDTRIP_SEED Defense")
            let prepared = try DefenseQuestionPreparer.prepare(.init(), seed: 31)
            var record = DefensePracticeRecord(ownerKey: owner.ownerKey, is3D: false, configuration: .init(), prepared: prepared)
            let parameters = try XCTUnwrap(prepared.question.reference).parameters
            let input = SeparationInput(spinX: Float(parameters.spinX), spinY: Float(parameters.spinY), velocity: Float(parameters.velocity))
            let result = try DefenseQuestionPreparer.solve(question: prepared.question, input: input,
                direction: .init(Float(parameters.direction[0]), 0, Float(parameters.direction[1])),
                surfaceY: BTTablePhysics.surfaceY, profile: AccuracyTipSelector.renderedProfile())
            record.accept(try DefenseShot(question: prepared.question, input: input, prediction: result, surfaceY: BTTablePhysics.surfaceY))
            record.activeSeconds = 125
            try LocalDefensePracticeRepository(context: context, owner: owner).save(record)
        }
        do {
            print("ACCOUNT_ROUNDTRIP_SEED TwoBall")
            let prepared = try TwoBallQuestionPreparer.prepare(.init(), seed: 31)
            var record = TwoBallPracticeRecord(ownerKey: owner.ownerKey, is3D: false, configuration: .init(), mode: .free, prepared: prepared)
            record.accept(try TwoBallShot(question: prepared.question, input: .init(), prediction: prediction, surfaceY: BTTablePhysics.surfaceY))
            record.activeSeconds = 125
            try LocalTwoBallPracticeRepository(context: context, owner: owner).save(record)
        }
        do {
            print("ACCOUNT_ROUNDTRIP_SEED ThreeBall")
            let prepared = try ThreeBallQuestionPreparer.prepare(.init())
            var record = ThreeBallPracticeRecord(ownerKey: owner.ownerKey, is3D: false, configuration: .init(), prepared: prepared)
            record.selectPocket(5)
            record.accept(try ThreeBallShot(question: XCTUnwrap(record.current), input: .init(), prediction: prediction, surfaceY: BTTablePhysics.surfaceY))
            record.activeSeconds = 125
            try LocalThreeBallPracticeRepository(context: context, owner: owner).save(record)
        }
        for mode in SpatialQuizMode.allCases {
            print("ACCOUNT_ROUNDTRIP_SEED \(mode.kind)")
            let bank = try SpatialQuizBank.load(mode)
            var record = SpatialQuizRecord(owner: owner.ownerKey, mode: mode, configuration: .init(), bank: bank,
                questions: Array(bank.questions.prefix(15)), now: Date())
            let question = record.current
            let pending = SpatialQuizRecord.Pending(id: UUID(), questionID: question.id, input: question.source.reference, submittedAt: Date(), premium: true)
            record.pending = pending; record.draft = pending.input; record.phase = .calculating
            let result = SpatialQuizPhysics.solve(board: question.source.board, input: pending.input)
            record.accept(try SpatialQuizShot.make(result, pending: pending, question: question))
            record.activeSeconds = 125
            try LocalSpatialQuizRepository(context: context, owner: owner).save(record)
        }
    }
}
