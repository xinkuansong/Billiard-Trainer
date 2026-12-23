import StoreKit
import StoreKitTest
import Combine
import Security
import XCTest
@testable import CuePhys

@MainActor
final class AuthStateTests: XCTestCase {
    private actor MockBackend: AuthSessionBackend {
        enum Behavior {
            case success(UserDTO)
            case authRequired
            case networkFailure
        }

        var behavior: Behavior
        func setBehavior(_ behavior: Behavior) { self.behavior = behavior }
        let delayNanoseconds: UInt64
        private(set) var fetchCount = 0
        private(set) var logoutCount = 0

        init(behavior: Behavior, delayNanoseconds: UInt64 = 0) {
            self.behavior = behavior
            self.delayNanoseconds = delayNanoseconds
        }

        func fetchProfile() async throws -> UserDTO {
            fetchCount += 1
            if delayNanoseconds > 0 {
                try? await Task.sleep(nanoseconds: delayNanoseconds)
            }
            switch behavior {
            case .success(let user): return user
            case .authRequired: throw AppError.authRequired
            case .networkFailure: throw AppError.networkError("offline")
            }
        }

        func logout() async {
            logoutCount += 1
            if delayNanoseconds > 0 {
                try? await Task.sleep(nanoseconds: delayNanoseconds)
            }
        }
    }

    private final class MockCredentials: AuthCredentialStore, @unchecked Sendable {
        private let lock = NSLock()
        var hasAgeDeclaration = true
        private var refreshTokenPresent: Bool
        private(set) var clearCount = 0
        var trustedLocalAccount: LocalAccountIdentity?
        func saveTrustedLocalAccount(_ identity: LocalAccountIdentity) { trustedLocalAccount = identity }

        init(hasRefreshToken: Bool) {
            self.refreshTokenPresent = hasRefreshToken
        }

        var hasRefreshToken: Bool {
            lock.lock()
            defer { lock.unlock() }
            return refreshTokenPresent
        }

        func clearAll() {
            lock.lock()
            refreshTokenPresent = false
            trustedLocalAccount = nil
            clearCount += 1
            lock.unlock()
        }
    }

    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "AuthStateTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        UserDefaults.standard.removeSuite(named: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    private func makeSubscriptionAuthState() -> AuthState {
        AuthState(
            backend: MockBackend(behavior: .networkFailure),
            credentials: MockCredentials(hasRefreshToken: false),
            defaults: defaults,
            ownerContext: CurrentOwnerContext(defaults: defaults)
        )
    }

    private var purchasedEntitlements: [StoreEntitlementSnapshot] {
        [StoreEntitlementSnapshot(productID: StoreKitService.lifetimeID,
                                  expirationDate: nil, revocationDate: nil, appAccountToken: StoreKitService.accountToken(for: "pro-user"))]
    }

    func testOfflineColdLaunchUsesTrustedOwnerButDoesNotAuthorizeSync() async {
        let credentials = MockCredentials(hasRefreshToken: true)
        credentials.trustedLocalAccount = .init(userID: "offline-A", provider: .apple)
        let owner = CurrentOwnerContext(defaults: defaults)
        let state = AuthState(backend: MockBackend(behavior: .networkFailure), credentials: credentials,
                              defaults: defaults, ownerContext: owner)
        let snapshots = [StoreEntitlementSnapshot(productID: StoreKitService.lifetimeID,
            expirationDate: nil, revocationDate: nil, appAccountToken: StoreKitService.accountToken(for: "offline-A"))]
        let manager = SubscriptionManager(entitlementLoader: { snapshots }, listenForUpdates: false, useDebugOverrides: false)
        manager.bind(to: state)
        await state.bootstrap()
        await manager.checkEntitlements()
        XCTAssertTrue(state.hasLocalAccount)
        XCTAssertFalse(state.isLoggedIn)
        XCTAssertFalse(state.cloudSyncEnabled)
        XCTAssertEqual(owner.ownerKey, OwnerKey.account("offline-A"))
        XCTAssertTrue(manager.isPremium)
        state.invalidateSession()
        XCTAssertNil(credentials.trustedLocalAccount)
        XCTAssertFalse(manager.isPremium)
        XCTAssertEqual(owner.ownerKey, owner.guestOwnerKey)
    }

    func testTrustedIdentityWithoutRefreshCredentialCannotRestoreOffline() async {
        let credentials = MockCredentials(hasRefreshToken: false)
        credentials.trustedLocalAccount = .init(userID: "stale-A", provider: .apple)
        let owner = CurrentOwnerContext(defaults: defaults)
        let state = AuthState(backend: MockBackend(behavior: .networkFailure), credentials: credentials,
                              defaults: defaults, ownerContext: owner)
        await state.bootstrap()
        XCTAssertFalse(state.hasLocalAccount)
        XCTAssertEqual(owner.ownerKey, owner.guestOwnerKey)
    }

    func testDefinitiveAuthFailureDiscardsTrustedOfflineIdentity() async {
        let credentials = MockCredentials(hasRefreshToken: true)
        credentials.trustedLocalAccount = .init(userID: "invalid-A", provider: .apple)
        let state = AuthState(backend: MockBackend(behavior: .authRequired), credentials: credentials,
                              defaults: defaults, ownerContext: CurrentOwnerContext(defaults: defaults))
        await state.bootstrap()
        XCTAssertEqual(state.phase, .signedOut)
        XCTAssertNil(credentials.trustedLocalAccount)
        XCTAssertFalse(state.hasLocalAccount)
    }

    func testAccountSwitchReplacesOfflineIdentityAndLogoutClearsIt() async {
        let credentials = MockCredentials(hasRefreshToken: true)
        let state = AuthState(backend: MockBackend(behavior: .networkFailure), credentials: credentials,
                              defaults: defaults, ownerContext: CurrentOwnerContext(defaults: defaults))
        state.login(user: AppUser(id: "A", provider: .apple))
        XCTAssertEqual(credentials.trustedLocalAccount?.userID, "A")
        state.login(user: AppUser(id: "B", provider: .phone))
        XCTAssertEqual(credentials.trustedLocalAccount?.userID, "B")
        await state.logout()
        XCTAssertNil(credentials.trustedLocalAccount)
        XCTAssertFalse(state.hasLocalAccount)
    }

    func testProLogoutClearsEntitlementsAndReloginRefreshesPurchase() async {
        let state = makeSubscriptionAuthState()
        let snapshots = purchasedEntitlements
        let manager = SubscriptionManager(entitlementLoader: { snapshots },
                                          listenForUpdates: false, useDebugOverrides: false)
        manager.bind(to: state)
        state.login(user: AppUser(id: "pro-user", provider: .apple))
        await manager.checkEntitlements()
        XCTAssertTrue(manager.isPremium)
        XCTAssertEqual(manager.entitlementStatusLabel, "永久有效")

        await state.logout()
        XCTAssertFalse(manager.isPremium)
        XCTAssertTrue(manager.purchasedProductIDs.isEmpty)
        XCTAssertTrue(manager.entitlementSnapshots.isEmpty)
        XCTAssertEqual(manager.entitlementStatusLabel, "未订阅")
        await manager.checkEntitlements() // A transaction update after logout must stay locked.
        XCTAssertFalse(manager.isPremium)
        let restored = await manager.restorePurchases()
        XCTAssertFalse(restored)
        XCTAssertEqual(manager.errorMessage, "请先登录后再恢复购买")

        state.login(user: AppUser(id: "pro-user", provider: .apple))
        await manager.checkEntitlements()
        XCTAssertTrue(manager.isPremium)
    }

    func testProIsClearedForExpiredSessionAndAccountDeletion() async {
        for deleteAccount in [false, true] {
            let state = makeSubscriptionAuthState()
            let snapshots = purchasedEntitlements
            let manager = SubscriptionManager(entitlementLoader: { snapshots },
                                              recoveryDefaults: defaults, listenForUpdates: false, useDebugOverrides: false)
            manager.bind(to: state)
            state.login(user: AppUser(id: "pro-user", provider: .apple))
            await manager.checkEntitlements()
            XCTAssertTrue(manager.isPremium)
            let marker = "storekit.lifetime.lastVerifiedOwner"
            XCTAssertNotNil(defaults.string(forKey: marker))
            if deleteAccount { state.finishAccountDeletion() }
            else { state.invalidateSession() }
            XCTAssertFalse(manager.isPremium)
            await manager.checkEntitlements()
            XCTAssertEqual(defaults.string(forKey: marker) == nil, deleteAccount)
            XCTAssertFalse(manager.isPremium)
        }
    }

    func testGuestColdLaunchCannotReuseAppleEntitlement() async {
        let state = makeSubscriptionAuthState()
        var reads = 0
        let snapshots = purchasedEntitlements
        let manager = SubscriptionManager(entitlementLoader: { reads += 1; return snapshots },
                                          listenForUpdates: false, useDebugOverrides: false)
        manager.bind(to: state)
        state.loginAnonymously()
        await manager.checkEntitlements()
        XCTAssertFalse(manager.isPremium)
        XCTAssertEqual(reads, 0)
    }

    func testProLateEntitlementResultCannotUnlockLoggedOutSession() async {
        let state = makeSubscriptionAuthState()
        var pending: [CheckedContinuation<[StoreEntitlementSnapshot], Never>] = []
        let loginRead = expectation(description: "login read suspended")
        let explicitRead = expectation(description: "explicit read suspended")
        let manager = SubscriptionManager(entitlementLoader: {
            await withCheckedContinuation {
                pending.append($0)
                if pending.count == 1 { loginRead.fulfill() }
                if pending.count == 2 { explicitRead.fulfill() }
            }
        }, listenForUpdates: false, useDebugOverrides: false)
        manager.bind(to: state)
        state.login(user: AppUser(id: "pro-user", provider: .apple))
        await fulfillment(of: [loginRead], timeout: 2)
        let refresh = Task { await manager.checkEntitlements() }
        // Both the login read and explicit refresh are suspended until after logout.
        await fulfillment(of: [explicitRead], timeout: 2)
        await state.logout()
        for continuation in pending { continuation.resume(returning: purchasedEntitlements) }
        await refresh.value
        await manager.checkEntitlements()
        XCTAssertFalse(manager.isPremium)
        XCTAssertTrue(manager.purchasedProductIDs.isEmpty)
    }

    @MainActor
    private final class ControlledEntitlementLoader {
        var initial: [StoreEntitlementSnapshot] = []
        var suspends = false
        var onRead: ((Int) -> Void)?
        private(set) var suspendedReads = 0
        private var pending: [Int: CheckedContinuation<[StoreEntitlementSnapshot], Never>] = [:]

        func load() async -> [StoreEntitlementSnapshot] {
            guard suspends else { return initial }
            suspendedReads += 1
            let index = suspendedReads
            // Deliberately ignores cancellation, as a framework response may arrive late.
            return await withCheckedContinuation {
                pending[index] = $0
                onRead?(index)
            }
        }

        func resolve(_ index: Int, with snapshots: [StoreEntitlementSnapshot]) {
            guard let continuation = pending.removeValue(forKey: index) else {
                XCTFail("No suspended entitlement request \(index)")
                return
            }
            continuation.resume(returning: snapshots)
        }

        func finishAll() {
            let continuations = Array(pending.values)
            pending.removeAll()
            for continuation in continuations { continuation.resume(returning: []) }
        }
    }

    private func readyEntitlementManager(initial: [StoreEntitlementSnapshot] = []) async
        -> (AuthState, SubscriptionManager, ControlledEntitlementLoader) {
        let state = makeSubscriptionAuthState()
        let loader = ControlledEntitlementLoader()
        loader.initial = initial
        let manager = SubscriptionManager(entitlementLoader: { await loader.load() },
                                          listenForUpdates: false, useDebugOverrides: false)
        let ready = expectation(description: "initial real auth binding resolved")
        let observation = manager.$hasResolvedEntitlements.filter { $0 }.prefix(1).sink { _ in ready.fulfill() }
        manager.bind(to: state)
        state.login(user: AppUser(id: "pro-user", provider: .apple))
        await fulfillment(of: [ready], timeout: 2)
        observation.cancel()
        loader.suspends = true
        return (state, manager, loader)
    }

    private func assertLatestEntitlementResponseWins(old: [StoreEntitlementSnapshot],
                                                   latest: [StoreEntitlementSnapshot]) async {
        let (state, manager, loader) = await readyEntitlementManager()
        defer { loader.finishAll(); withExtendedLifetime(state) {} }
        let firstStarted = expectation(description: "older query started")
        let secondStarted = expectation(description: "newer query started")
        loader.onRead = { index in
            if index == 1 { firstStarted.fulfill() }
            if index == 2 { secondStarted.fulfill() }
        }
        let first = Task { await manager.checkEntitlements() }
        await fulfillment(of: [firstStarted], timeout: 2)
        let second = Task { await manager.checkEntitlements() }
        await fulfillment(of: [secondStarted], timeout: 2)
        loader.resolve(2, with: latest)
        await second.value
        XCTAssertEqual(manager.isPremium, !latest.isEmpty)
        XCTAssertFalse(manager.isRefreshingEntitlements)
        loader.resolve(1, with: old)
        await first.value
        XCTAssertEqual(manager.entitlementSnapshots, latest)
        XCTAssertEqual(manager.isPremium, !latest.isEmpty)
        XCTAssertTrue(manager.hasResolvedEntitlements)
    }

    func testProOverlappingRefreshWaitsForRevocationBeforeReturning() async {
        let (state, manager, loader) = await readyEntitlementManager(initial: purchasedEntitlements)
        defer { loader.finishAll(); withExtendedLifetime(state) {} }
        XCTAssertTrue(manager.isPremium)
        let firstStarted = expectation(description: "manual check started")
        let newerStarted = expectation(description: "refund update started")
        loader.onRead = { index in
            if index == 1 { firstStarted.fulfill() }
            if index == 2 { newerStarted.fulfill() }
        }
        let manual = Task {
            await manager.checkEntitlements()
            return manager.isPremium
        }
        await fulfillment(of: [firstStarted], timeout: 2)
        let transaction = Task { await manager.checkEntitlements() }
        await fulfillment(of: [newerStarted], timeout: 2)
        loader.resolve(1, with: purchasedEntitlements)
        // Deliver the older response first. The suspended caller must not
        // report the previous membership while the refund is still in flight.
        try? await Task.sleep(for: .milliseconds(30))
        XCTAssertTrue(manager.isRefreshingEntitlements)
        loader.resolve(2, with: [])
        let accessAtReturn = await manual.value
        await transaction.value
        XCTAssertFalse(accessAtReturn)
        XCTAssertFalse(manager.isPremium)
        XCTAssertFalse(manager.isRefreshingEntitlements)
        XCTAssertEqual(loader.suspendedReads, 2)
    }

    func testProOlderValidResponseCannotUndoNewerRevocation() async {
        await assertLatestEntitlementResponseWins(old: purchasedEntitlements, latest: [])
    }

    func testProOlderEmptyResponseCannotUndoNewerPurchase() async {
        await assertLatestEntitlementResponseWins(old: [], latest: purchasedEntitlements)
    }

    func testProLifecycleQueriesCoalesceButTransactionRefreshSupersedesThem() async {
        let (state, manager, loader) = await readyEntitlementManager()
        defer { loader.finishAll(); withExtendedLifetime(state) {} }
        let firstStarted = expectation(description: "foreground query started")
        let transactionStarted = expectation(description: "transaction query started")
        loader.onRead = { index in
            if index == 1 { firstStarted.fulfill() }
            if index == 2 { transactionStarted.fulfill() }
        }
        let first = Task { await manager.checkEntitlements(coalescing: true) }
        await fulfillment(of: [firstStarted], timeout: 2)
        let joined = expectation(description: "second lifecycle caller entered")
        let second = Task {
            joined.fulfill()
            await manager.checkEntitlements(coalescing: true)
        }
        await fulfillment(of: [joined], timeout: 2)
        XCTAssertEqual(loader.suspendedReads, 1)
        let transaction = Task { await manager.checkEntitlements() }
        await fulfillment(of: [transactionStarted], timeout: 2)
        XCTAssertEqual(loader.suspendedReads, 2)
        loader.resolve(2, with: purchasedEntitlements)
        await transaction.value
        loader.resolve(1, with: [])
        await first.value
        await second.value
        XCTAssertTrue(manager.isPremium)
        XCTAssertFalse(manager.isRefreshingEntitlements)
    }

    func testProAccountSwitchRejectsOldResultAndPreservesNewRefreshState() async {
        let (state, manager, loader) = await readyEntitlementManager(initial: purchasedEntitlements)
        defer { loader.finishAll() }
        let firstStarted = expectation(description: "A query started")
        let secondStarted = expectation(description: "B login query started")
        loader.onRead = { index in
            if index == 1 { firstStarted.fulfill() }
            if index == 2 { secondStarted.fulfill() }
        }
        let first = Task { await manager.checkEntitlements() }
        await fulfillment(of: [firstStarted], timeout: 2)
        state.login(user: AppUser(id: "pro-b", provider: .apple))
        XCTAssertFalse(manager.isPremium)
        XCTAssertFalse(manager.hasResolvedEntitlements)
        await fulfillment(of: [secondStarted], timeout: 2)
        loader.resolve(1, with: purchasedEntitlements)
        await first.value
        XCTAssertFalse(manager.isPremium)
        XCTAssertTrue(manager.isRefreshingEntitlements)
        let resolved = expectation(description: "B query resolved")
        let observation = manager.$hasResolvedEntitlements.filter { $0 }.prefix(1).sink { _ in resolved.fulfill() }
        loader.resolve(2, with: [])
        await fulfillment(of: [resolved], timeout: 2)
        observation.cancel()
        XCTAssertFalse(manager.isPremium)
        XCTAssertFalse(manager.isRefreshingEntitlements)
    }

    func testProRefreshRetainsVerifiedAccessUntilNewQueryCompletes() async {
        let (state, manager, loader) = await readyEntitlementManager(initial: purchasedEntitlements)
        defer { loader.finishAll(); withExtendedLifetime(state) {} }
        let started = expectation(description: "foreground refresh started")
        loader.onRead = { _ in started.fulfill() }
        let refresh = Task { await manager.checkEntitlements(coalescing: true) }
        await fulfillment(of: [started], timeout: 2)
        XCTAssertTrue(manager.isRefreshingEntitlements)
        XCTAssertTrue(manager.isPremium)
        XCTAssertEqual(manager.accessDecision(requiresPremium: true), .allowed)
        loader.resolve(1, with: [])
        await refresh.value
        XCTAssertFalse(manager.isPremium)
        XCTAssertEqual(manager.accessDecision(requiresPremium: true), .requiresPro)
    }

    func testProOnlyVerifiedCurrentCatalogProductsContributeAccess() async {
        let state = makeSubscriptionAuthState()
        let unknown = StoreEntitlementSnapshot(productID: "future.unrelated.product", expirationDate: nil, revocationDate: nil)
        let revoked = StoreEntitlementSnapshot(productID: StoreKitService.lifetimeID, expirationDate: nil, revocationDate: .now)
        var snapshots = [unknown, revoked]
        let manager = SubscriptionManager(entitlementLoader: { snapshots }, listenForUpdates: false, useDebugOverrides: false)
        state.login(user: AppUser(id: "pro-user", provider: .apple))
        manager.bind(to: state)
        await manager.checkEntitlements(coalescing: true)
        XCTAssertFalse(manager.isPremium)
        XCTAssertTrue(manager.purchasedProductIDs.isEmpty)
        for id in StoreKitService.allProductIDs {
            let valid = StoreEntitlementSnapshot(productID: id, expirationDate: nil, revocationDate: nil, appAccountToken: StoreKitService.accountToken(for: "pro-user"))
            snapshots = [unknown, revoked, valid]
            await manager.checkEntitlements()
            XCTAssertTrue(manager.isPremium)
            XCTAssertEqual(manager.purchasedProductIDs, [id])
            XCTAssertEqual(manager.entitlementSnapshots, [valid])
        }
    }

    func testProCurrentEntitlementGracePeriodIsNotFilteredByPastExpiration() async {
        // Models a verified currentEntitlements result during billing grace, not history.
        let grace = StoreEntitlementSnapshot(productID: StoreKitService.monthlyID,
                                            expirationDate: .distantPast, revocationDate: nil, appAccountToken: StoreKitService.accountToken(for: "pro-user"))
        let (state, manager, loader) = await readyEntitlementManager(initial: [grace])
        defer { loader.finishAll(); withExtendedLifetime(state) {} }
        XCTAssertTrue(manager.isPremium)
        XCTAssertEqual(manager.entitlementSnapshots, [grace])
        XCTAssertEqual(manager.accessDecision(requiresPremium: true), .allowed)
    }

    func testProAccessPolicyDistinguishesGuestCheckingAndConfirmedFree() {
        XCTAssertEqual(ProAccessPolicy.decision(requiresPremium: false, hasSession: false,
                                               isPremium: false, hasResolvedEntitlements: false), .allowed)
        XCTAssertEqual(ProAccessPolicy.decision(requiresPremium: true, hasSession: false,
                                               isPremium: true, hasResolvedEntitlements: true), .requiresLogin)
        XCTAssertEqual(ProAccessPolicy.decision(requiresPremium: true, hasSession: true,
                                               isPremium: false, hasResolvedEntitlements: false), .checkingEntitlements)
        XCTAssertEqual(ProAccessPolicy.decision(requiresPremium: true, hasSession: true,
                                               isPremium: false, hasResolvedEntitlements: true), .requiresPro)
    }

    func testAgeCutoffChangesOnFourteenthBirthdayInBeijing() throws {
        let instant = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-11-10T16:00:00Z"))
        XCTAssertTrue(AuthState.requiresLocalTraining(birthday: "2012-11-11", now: instant.addingTimeInterval(-1)))
        XCTAssertFalse(AuthState.requiresLocalTraining(birthday: "2012-11-11", now: instant))
        XCTAssertTrue(AuthState.requiresLocalTraining(birthday: "2012-11-12", now: instant))
    }

    func testChildOrLegacySessionStaysGuestBeforeProfileRequest() async {
        for legacy in [false, true] {
            let backend = MockBackend(behavior: .success(fixtureUser()))
            let credentials = MockCredentials(hasRefreshToken: true)
            credentials.hasAgeDeclaration = !legacy
            let guest = DeviceGuestIdentity.ownerKey(in: defaults)
            defaults.set(legacy ? nil : AuthState.beijingDay(), forKey: "ownerProfile.\(guest).birthDate")
            defaults.removeObject(forKey: AuthState.localOnlyDayKey(in: defaults))
            let state = AuthState(backend: backend, credentials: credentials, defaults: defaults)
            let manager = SubscriptionManager(entitlementLoader: { [] }, listenForUpdates: false, useDebugOverrides: false)
            manager.bind(to: state)
            await state.bootstrap()
            state.setCloudSyncEnabled(true)
            let fetches = await backend.fetchCount
            XCTAssertEqual(fetches, 0)
            XCTAssertTrue(state.isAnonymous)
            XCTAssertFalse(state.cloudSyncEnabled)
            XCTAssertFalse(credentials.hasRefreshToken)
            let restored = await manager.restorePurchases()
            XCTAssertFalse(restored)
        }
    }

    func testGuestSyncGuidanceDistinguishesTemporaryAgeGateFromLocalOnlyRecords() async {
        defaults.set(true, forKey: "hasCompletedOnboarding")
        let backend = MockBackend(behavior: .networkFailure)
        let state = AuthState(backend: backend, credentials: MockCredentials(hasRefreshToken: false), defaults: defaults)
        await state.bootstrap()
        XCTAssertTrue(state.isAnonymous)
        XCTAssertNil(state.guestSyncRestriction)
        state.chooseLocalTrainingForAge()
        XCTAssertEqual(state.guestSyncRestriction, .loginAgeLocal)
        let owner = DeviceGuestIdentity.ownerKey(in: defaults)
        defaults.set("2000-01-01", forKey: AuthState.localOnlyDayKey(in: defaults))
        XCTAssertFalse(state.localTrainingOnly)
        XCTAssertFalse(state.canImportGuestData)
        XCTAssertEqual(state.guestSyncRestriction, .syncGuestLocalOnly)
        XCTAssertEqual(DeviceGuestIdentity.ownerKey(in: defaults), owner)
        XCTAssertFalse(state.cloudSyncEnabled)
        let fetches = await backend.fetchCount
        XCTAssertEqual(fetches, 0)
    }

    func testGuestExitPersistsWithoutRevokingOrChangingAge() async {
        let backend = MockBackend(behavior: .networkFailure)
        let credentials = MockCredentials(hasRefreshToken: false)
        let owner = CurrentOwnerContext(defaults: defaults)
        let state = AuthState(backend: backend, credentials: credentials, defaults: defaults, ownerContext: owner)
        state.loginAnonymously()
        let guest = state.currentUser?.id
        GuestAgeAnswer.save(.from25to34, in: defaults)
        let cleared = credentials.clearCount
        state.exitGuestMode()
        state.exitGuestMode()
        XCTAssertTrue(state.hasExitedGuestMode)
        XCTAssertFalse(state.isAnonymous)
        XCTAssertNil(state.currentUser)
        XCTAssertFalse(state.canExitGuestMode)
        let restarted = AuthState(backend: backend, credentials: credentials, defaults: defaults, ownerContext: owner)
        await restarted.bootstrap()
        XCTAssertTrue(restarted.hasExitedGuestMode)
        XCTAssertTrue(restarted.hasEligibleGuestAgeAnswer)
        XCTAssertEqual(GuestAgeAnswer.eligibleBand(in: defaults), .from25to34)
        XCTAssertEqual(credentials.clearCount, cleared)
        let calls = await (backend.fetchCount, backend.logoutCount)
        XCTAssertEqual(calls.0, 0)
        XCTAssertEqual(calls.1, 0)
        restarted.reenterGuestMode()
        XCTAssertEqual(credentials.clearCount, cleared)
        XCTAssertEqual(restarted.currentUser?.id, guest)
        XCTAssertFalse(restarted.hasExitedGuestMode)
        restarted.exitGuestMode()
        restarted.login(user: AppUser(id: "test-account", provider: .apple))
        restarted.exitGuestMode()
        XCTAssertTrue(restarted.isLoggedIn)
        XCTAssertFalse(restarted.canExitGuestMode)
        XCTAssertEqual(owner.ownerKey, OwnerKey.account("test-account"))
    }

    func testRestrictedGuestExitPreservesAgeAndLocalOnlyOwnership() async {
        let state = makeSubscriptionAuthState()
        state.chooseLocalTrainingForAge()
        let key = AuthState.localOnlyDayKey(in: defaults)
        let birthKey = "ownerProfile." + DeviceGuestIdentity.ownerKey(in: defaults) + ".birthDate"
        state.exitGuestMode()
        XCTAssertEqual(defaults.string(forKey: key), AuthState.beijingDay())
        let restarted = makeSubscriptionAuthState()
        await restarted.bootstrap()
        XCTAssertTrue(restarted.hasExitedGuestMode)
        XCTAssertTrue(restarted.localTrainingOnly)
        XCTAssertFalse(restarted.canImportGuestData)
        restarted.login(user: AppUser(id: "not-allowed", provider: .apple))
        XCTAssertTrue(restarted.isAnonymous)
        XCTAssertFalse(restarted.isLoggedIn)
        restarted.exitGuestMode()
        defaults.set("2020-01-01", forKey: birthKey)
        defaults.set("2000-01-01", forKey: key)
        XCTAssertTrue(restarted.localTrainingOnly)
        restarted.reenterGuestMode()
        XCTAssertTrue(restarted.localTrainingOnly)
        XCTAssertEqual(defaults.string(forKey: birthKey), "2020-01-01")
        defaults.removeObject(forKey: birthKey)
        XCTAssertFalse(restarted.localTrainingOnly)
        XCTAssertFalse(restarted.hasEligibleGuestAgeAnswer)
        XCTAssertFalse(restarted.canImportGuestData)
    }

    func testOnlyExplicitGuestExitAllowsAgeReselection() async {
        let state = makeSubscriptionAuthState()
        state.chooseLocalTrainingForAge()
        XCTAssertFalse(state.canStartLogin)
        state.exitGuestMode()
        XCTAssertTrue(state.canStartLogin)
        XCTAssertTrue(state.localTrainingOnly)
        XCTAssertFalse(state.hasEligibleGuestAgeAnswer)
        state.reenterGuestMode()
        XCTAssertFalse(state.canStartLogin)
        state.exitGuestMode()
        let restarted = makeSubscriptionAuthState()
        await restarted.bootstrap()
        XCTAssertTrue(restarted.canStartLogin)
        XCTAssertTrue(restarted.localTrainingOnly)
        restarted.login(user: AppUser(id: "corrected", provider: .wechat), ageReconfirmedAfterExit: true)
        XCTAssertTrue(restarted.isLoggedIn)
        XCTAssertFalse(restarted.localTrainingOnly)
        XCTAssertFalse(restarted.canImportGuestData)
        XCTAssertNil(defaults.string(forKey: AuthState.localOnlyDayKey(in: defaults)))
    }

    func testReselectionCannotOverrideKnownBirthdays() async {
        let state = makeSubscriptionAuthState()
        let key = "ownerProfile." + DeviceGuestIdentity.ownerKey(in: defaults) + ".birthDate"
        state.chooseLocalTrainingForAge()
        state.exitGuestMode()
        defaults.set("2020-01-01", forKey: key)
        XCTAssertFalse(state.canStartLogin)
        defaults.removeObject(forKey: key)
        XCTAssertTrue(state.canStartLogin)
        let child = AppUser(id: "child", provider: .apple, birthDate: "2020-01-01")
        state.login(user: child, ageReconfirmedAfterExit: true)
        XCTAssertFalse(state.isLoggedIn)
        state.exitGuestMode()
        let restarted = makeSubscriptionAuthState()
        await restarted.bootstrap()
        XCTAssertFalse(restarted.canStartLogin)
        restarted.login(user: AppUser(id: "other", provider: .apple), ageReconfirmedAfterExit: true)
        XCTAssertTrue(restarted.localTrainingOnly)
        XCTAssertFalse(restarted.isLoggedIn)
        XCTAssertFalse(restarted.canImportGuestData)
    }

    func testBootstrapWithoutTokenReturnsStableGuestAfterOnboarding() async {
        defaults.set(true, forKey: "hasCompletedOnboarding")
        let backend = MockBackend(behavior: .networkFailure)
        let credentials = MockCredentials(hasRefreshToken: false)
        let state = AuthState(backend: backend, credentials: credentials, defaults: defaults)

        await state.bootstrap()
        let firstID = state.currentUser?.id

        XCTAssertTrue(state.isAnonymous)
        XCTAssertFalse(state.isLoggedIn)
        XCTAssertNotNil(firstID)
        let fetchCount = await backend.fetchCount
        XCTAssertEqual(fetchCount, 0)

        let second = AuthState(backend: backend, credentials: credentials, defaults: defaults)
        await second.bootstrap()
        XCTAssertEqual(second.currentUser?.id, firstID)
    }

    func testBootstrapRestoresNormalizedServerUser() async {
        let user = fixtureUser()
        let backend = MockBackend(behavior: .success(user))
        let state = AuthState(
            backend: backend,
            credentials: MockCredentials(hasRefreshToken: true),
            defaults: defaults
        )

        await state.bootstrap()

        XCTAssertEqual(state.phase, .authenticated(AppUser(dto: user)))
        XCTAssertEqual(state.currentUser?.displayName, "球徒")
        XCTAssertFalse(state.showCloudSyncPrompt)
        XCTAssertFalse(state.cloudSyncEnabled)
        let fetchCount = await backend.fetchCount
        XCTAssertEqual(fetchCount, 1)
    }

    func testDefinitiveAuthFailureClearsCredentialsAndSignsOut() async {
        let credentials = MockCredentials(hasRefreshToken: true)
        let state = AuthState(
            backend: MockBackend(behavior: .authRequired),
            credentials: credentials,
            defaults: defaults
        )

        await state.bootstrap()

        XCTAssertEqual(state.phase, .signedOut)
        XCTAssertEqual(credentials.clearCount, 1)
        XCTAssertFalse(credentials.hasRefreshToken)
    }

    func testTemporaryNetworkFailureDoesNotClearCredentialsOrClaimAccount() async {
        let credentials = MockCredentials(hasRefreshToken: true)
        let state = AuthState(
            backend: MockBackend(behavior: .networkFailure),
            credentials: credentials,
            defaults: defaults
        )

        await state.bootstrap()

        guard case .sessionUnavailable = state.phase else {
            return XCTFail("网络失败应进入 sessionUnavailable")
        }
        XCTAssertFalse(state.isLoggedIn)
        XCTAssertEqual(credentials.clearCount, 0)
        XCTAssertTrue(credentials.hasRefreshToken)
    }

    func testConcurrentBootstrapOnlyFetchesOnce() async {
        let backend = MockBackend(
            behavior: .success(fixtureUser()),
            delayNanoseconds: 100_000_000
        )
        let state = AuthState(
            backend: backend,
            credentials: MockCredentials(hasRefreshToken: true),
            defaults: defaults
        )

        async let first: Void = state.bootstrap()
        async let second: Void = state.bootstrap()
        _ = await (first, second)

        let fetchCount = await backend.fetchCount
        XCTAssertEqual(fetchCount, 1)
        XCTAssertTrue(state.isLoggedIn)
    }

    func testConcurrentLogoutRevokesOnceAndAlwaysClearsLocalSession() async {
        defaults.set(true, forKey: "hasCompletedOnboarding")
        let backend = MockBackend(
            behavior: .success(fixtureUser()),
            delayNanoseconds: 100_000_000
        )
        let credentials = MockCredentials(hasRefreshToken: true)
        let state = AuthState(backend: backend, credentials: credentials, defaults: defaults)
        state.login(user: AppUser(dto: fixtureUser()))

        async let first: Void = state.logout()
        async let second: Void = state.logout()
        _ = await (first, second)

        let logoutCount = await backend.logoutCount
        XCTAssertEqual(logoutCount, 1)
        XCTAssertEqual(credentials.clearCount, 1)
        XCTAssertTrue(state.isAnonymous)
    }

    func testSyncChoiceIsPerAccountAndPersistsAcrossAuthStateInstances() {
        let state = makeSubscriptionAuthState()
        state.login(user: AppUser(id: "choice-a", provider: .apple))
        XCTAssertFalse(state.cloudSyncEnabled)
        XCTAssertTrue(state.showCloudSyncPrompt)
        state.setCloudSyncEnabled(false)
        state.login(user: AppUser(id: "choice-b", provider: .apple))
        XCTAssertTrue(state.showCloudSyncPrompt)
        state.setCloudSyncEnabled(true)
        state.login(user: AppUser(id: "choice-a", provider: .apple))
        XCTAssertFalse(state.cloudSyncEnabled)
        XCTAssertFalse(state.showCloudSyncPrompt)
        let second = makeSubscriptionAuthState()
        second.login(user: AppUser(id: "choice-b", provider: .apple))
        XCTAssertTrue(second.cloudSyncEnabled)
        XCTAssertFalse(second.showCloudSyncPrompt)
    }

    func testLateBootstrapCannotReplaceUserWhoJustLoggedIn() async {
        let backend = MockBackend(behavior: .success(fixtureUser()), delayNanoseconds: 100_000_000)
        let state = AuthState(backend: backend, credentials: MockCredentials(hasRefreshToken: true), defaults: defaults)
        let task = Task { await state.bootstrap() }
        while await backend.fetchCount == 0 { await Task.yield() }
        state.login(user: AppUser(id: "new-user", provider: .apple))
        await task.value
        XCTAssertEqual(state.currentUser?.id, "new-user")
    }

    private actor RecoveryClock {
        private var waiters: [(UUID, CheckedContinuation<Void, Error>)] = []
        private(set) var delays: [UInt64] = []
        var pendingCount: Int { waiters.count }

        func sleep(_ seconds: UInt64) async throws {
            let id = UUID()
            try await withTaskCancellationHandler {
                try Task.checkCancellation()
                try await withCheckedThrowingContinuation { continuation in
                    delays.append(seconds)
                    waiters.append((id, continuation))
                }
            } onCancel: {
                Task { await self.cancel(id) }
            }
        }

        private func cancel(_ id: UUID) {
            guard let index = waiters.firstIndex(where: { $0.0 == id }) else { return }
            waiters.remove(at: index).1.resume(throwing: CancellationError())
        }

        func advance() {
            guard !waiters.isEmpty else { return }
            waiters.removeFirst().1.resume()
        }
    }

    private func waitForRecovery(_ condition: @escaping @MainActor () async -> Bool,
                                 file: StaticString = #filePath, line: UInt = #line) async {
        for _ in 0..<200 {
            if await condition() { return }
            do { try await Task.sleep(nanoseconds: 5_000_000) }
            catch { XCTFail("Wait cancelled", file: file, line: line); return }
        }
        XCTFail("Expected recovery event did not occur", file: file, line: line)
    }

    private func recoveryState(backend: MockBackend, clock: RecoveryClock,
                               credentials: MockCredentials? = nil) -> AuthState {
        let store = credentials ?? MockCredentials(hasRefreshToken: true)
        if credentials == nil { store.trustedLocalAccount = .init(userID: "account-1", provider: .apple) }
        return AuthState(backend: backend, credentials: store, defaults: defaults,
                         ownerContext: CurrentOwnerContext(defaults: defaults),
                         recoverySleep: { try await clock.sleep($0) })
    }

    func testColdLaunchKeepsTrustedIdentityVisibleUntilServerRestores() async {
        for provider in [AuthProvider.apple, .wechat] {
            let store = MockCredentials(hasRefreshToken: true)
            store.trustedLocalAccount = .init(userID: "account-1", provider: provider)
            let user = fixtureUser(provider: provider)
            let backend = MockBackend(behavior: .success(user), delayNanoseconds: 100_000_000)
            let state = recoveryState(backend: backend, clock: RecoveryClock(), credentials: store)
            let restore = Task { await state.bootstrap() }
            await waitForRecovery { await backend.fetchCount == 1 }
            XCTAssertTrue(state.hasLocalAccount)
            XCTAssertEqual(state.currentUser?.id, "account-1")
            XCTAssertEqual(state.currentUser?.provider, provider)
            XCTAssertFalse(state.isLoggedIn)
            XCTAssertFalse(state.cloudSyncEnabled)
            await restore.value
            XCTAssertTrue(state.isLoggedIn)
            XCTAssertEqual(store.clearCount, 0)
        }
    }

    func testTransientStartupFailureAutomaticallyRecoversWithoutSyncConsent() async {
        let clock = RecoveryClock()
        let backend = MockBackend(behavior: .networkFailure)
        let state = recoveryState(backend: backend, clock: clock)
        state.setApplicationActive(true)
        defer { state.setApplicationActive(false) }
        await state.bootstrap()
        await waitForRecovery { await clock.pendingCount == 1 }
        XCTAssertTrue(state.hasLocalAccount)
        XCTAssertFalse(state.isLoggedIn)
        await backend.setBehavior(.success(fixtureUser()))
        await clock.advance()
        await waitForRecovery { state.isLoggedIn }
        XCTAssertEqual(state.currentUser?.id, "account-1")
        XCTAssertFalse(state.cloudSyncEnabled)
        XCTAssertFalse(state.showCloudSyncPrompt)
        let requests = await backend.fetchCount
        XCTAssertEqual(requests, 2)
        let timers = await clock.pendingCount
        XCTAssertEqual(timers, 0)
    }

    func testNetworkRestorationReconnectsAndCoalescesConcurrentTriggers() async {
        let clock = RecoveryClock()
        let backend = MockBackend(behavior: .networkFailure, delayNanoseconds: 100_000_000)
        let state = recoveryState(backend: backend, clock: clock)
        state.networkAvailabilityChanged(isAvailable: false)
        state.setApplicationActive(true)
        defer { state.setApplicationActive(false) }
        await state.bootstrap()
        XCTAssertTrue(state.hasLocalAccount)
        let offlineTimers = await clock.pendingCount
        XCTAssertEqual(offlineTimers, 0)
        await backend.setBehavior(.success(fixtureUser()))
        state.networkAvailabilityChanged(isAvailable: true)
        state.networkAvailabilityChanged(isAvailable: true)
        await waitForRecovery { await clock.pendingCount == 1 }
        let delays = await clock.delays
        XCTAssertEqual(delays, [0])
        await clock.advance()
        await waitForRecovery { await backend.fetchCount == 2 }
        async let manual: Void = state.retryBootstrap()
        async let duplicate: Void = state.retryBootstrap()
        _ = await (manual, duplicate)
        XCTAssertTrue(state.hasLocalAccount)
        await waitForRecovery { state.isLoggedIn }
        let requests = await backend.fetchCount
        XCTAssertEqual(requests, 2)
    }

    func testBackgroundStopsRetryAndForegroundReconnects() async {
        let clock = RecoveryClock()
        let backend = MockBackend(behavior: .networkFailure)
        let state = recoveryState(backend: backend, clock: clock)
        state.setApplicationActive(true)
        defer { state.setApplicationActive(false) }
        await state.bootstrap()
        await waitForRecovery { await clock.pendingCount == 1 }
        state.setApplicationActive(false)
        await waitForRecovery { await clock.pendingCount == 0 }
        await backend.setBehavior(.success(fixtureUser()))
        state.networkAvailabilityChanged(isAvailable: true)
        let before = await backend.fetchCount
        XCTAssertEqual(before, 1)
        state.setApplicationActive(true)
        await waitForRecovery { await clock.pendingCount == 1 }
        let delays = await clock.delays
        XCTAssertEqual(delays, [2, 0])
        await clock.advance()
        await waitForRecovery { state.isLoggedIn }
    }

    func testPersistentFailureBacksOffAndRetainsCredentials() async {
        let clock = RecoveryClock()
        let backend = MockBackend(behavior: .networkFailure)
        let store = MockCredentials(hasRefreshToken: true)
        store.trustedLocalAccount = .init(userID: "account-1", provider: .wechat)
        let state = recoveryState(backend: backend, clock: clock, credentials: store)
        state.setApplicationActive(true)
        defer { state.setApplicationActive(false) }
        await state.bootstrap()
        for count in 1...7 {
            await waitForRecovery { await clock.delays.count == count }
            if count < 7 { await clock.advance() }
        }
        let delays = await clock.delays
        XCTAssertEqual(delays, [2, 4, 8, 16, 32, 60, 60])
        XCTAssertEqual(store.clearCount, 0)
        XCTAssertTrue(store.hasRefreshToken)
        XCTAssertTrue(state.hasLocalAccount)
        XCTAssertFalse(state.isLoggedIn)
    }

    func testExpiredRefreshCredentialStopsAutomaticRecovery() async {
        let clock = RecoveryClock()
        let backend = MockBackend(behavior: .networkFailure)
        let store = MockCredentials(hasRefreshToken: true)
        store.trustedLocalAccount = .init(userID: "account-1", provider: .apple)
        let state = recoveryState(backend: backend, clock: clock, credentials: store)
        state.setApplicationActive(true)
        defer { state.setApplicationActive(false) }
        await state.bootstrap()
        await waitForRecovery { await clock.pendingCount == 1 }
        await backend.setBehavior(.authRequired)
        await clock.advance()
        await waitForRecovery { state.phase == .signedOut }
        state.networkAvailabilityChanged(isAvailable: false)
        state.networkAvailabilityChanged(isAvailable: true)
        state.setApplicationActive(false)
        state.setApplicationActive(true)
        await state.retryBootstrap()
        XCTAssertEqual(store.clearCount, 1)
        let requests = await backend.fetchCount
        XCTAssertEqual(requests, 2)
        let timers = await clock.pendingCount
        XCTAssertEqual(timers, 0)
    }

    func testLogoutRejectsInFlightRecoveryAndFutureReconnects() async {
        defaults.set(true, forKey: "hasCompletedOnboarding")
        let clock = RecoveryClock()
        let backend = MockBackend(behavior: .networkFailure, delayNanoseconds: 100_000_000)
        let store = MockCredentials(hasRefreshToken: true)
        store.trustedLocalAccount = .init(userID: "account-1", provider: .apple)
        let state = recoveryState(backend: backend, clock: clock, credentials: store)
        state.setApplicationActive(true)
        defer { state.setApplicationActive(false) }
        await state.bootstrap()
        await waitForRecovery { await clock.pendingCount == 1 }
        await backend.setBehavior(.success(fixtureUser()))
        await clock.advance()
        await waitForRecovery { await backend.fetchCount == 2 }
        await state.logout()
        XCTAssertTrue(state.isAnonymous)
        XCTAssertFalse(state.hasLocalAccount)
        XCTAssertFalse(store.hasRefreshToken)
        state.setApplicationActive(false)
        state.setApplicationActive(true)
        state.networkAvailabilityChanged(isAvailable: true)
        await state.retryBootstrap()
        let requests = await backend.fetchCount
        XCTAssertEqual(requests, 2)
        let timers = await clock.pendingCount
        XCTAssertEqual(timers, 0)
    }

    func testUnknownLocalIdentityCanRecoverButGuestCannotAutoLogin() async {
        let clock = RecoveryClock()
        let backend = MockBackend(behavior: .networkFailure)
        let store = MockCredentials(hasRefreshToken: true)
        let state = recoveryState(backend: backend, clock: clock, credentials: store)
        state.setApplicationActive(true)
        defer { state.setApplicationActive(false) }
        await state.bootstrap()
        XCTAssertFalse(state.hasLocalAccount)
        await waitForRecovery { await clock.pendingCount == 1 }
        state.continueAsGuest()
        await waitForRecovery { await clock.pendingCount == 0 }
        await backend.setBehavior(.success(fixtureUser()))
        state.networkAvailabilityChanged(isAvailable: true)
        await state.retryBootstrap()
        XCTAssertTrue(state.isAnonymous)
        let requests = await backend.fetchCount
        XCTAssertEqual(requests, 1)
    }

    private func fixtureUser(provider: AuthProvider = .apple) -> UserDTO {
        UserDTO(
            id: "account-1",
            displayName: "球徒",
            email: "player@example.com",
            provider: provider.rawValue,
            avatarRevision: 2,
            preferredSport: "chinese8",
            skillLevel: "intermediate",
            yearsPlaying: "threeToFive",
            weeklyGoalDays: 4
        )
    }
}

/// Exercise the signed app's real default Keychain group without touching account credentials.
final class SignedKeychainAccessTests: XCTestCase {
    func testCurrentSignedGroupCanWriteUpdateReadAndDeleteIsolatedItem() throws {
        XCTAssertEqual(Bundle.main.bundleIdentifier, "com.youbilliards.cuephys")
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: "com.youbilliards.cuephys.validation." + UUID().uuidString
        ]
        defer { SecItemDelete(query as CFDictionary) }
        var attributes = query
        attributes[kSecValueData as String] = Data("initial".utf8)
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        XCTAssertEqual(SecItemAdd(attributes as CFDictionary, nil), errSecSuccess)
        XCTAssertEqual(SecItemUpdate(query as CFDictionary,
            [kSecValueData as String: Data("updated".utf8)] as CFDictionary), errSecSuccess)
        var read = query
        read[kSecReturnData as String] = true
        read[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        XCTAssertEqual(SecItemCopyMatching(read as CFDictionary, &result), errSecSuccess)
        XCTAssertEqual(result as? Data, Data("updated".utf8))
        XCTAssertEqual(SecItemDelete(query as CFDictionary), errSecSuccess)
        XCTAssertEqual(SecItemCopyMatching(read as CFDictionary, &result), errSecItemNotFound)
    }
}

extension AuthStateTests {
    // LifetimeAgeTests verifies purchase dates on macOS. Here the variable is
    // the server response at launch, independent of the StoreKit transaction age.
    func testProColdLaunchAfterSessionRenewal() async throws { try await checkReturningMember(status: 200) }
    func testProColdLaunchAfterSessionExpiry() async throws { try await checkReturningMember(status: 401) }
    func testProColdLaunchWithoutNetwork() async throws { try await checkReturningMember(status: nil) }

    private func checkReturningMember(status: Int?) async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        defer { session.clearTransactions() }
        let user = AppUser(id: "returning-owner", provider: .apple)
        let id = StoreKitService.lifetimeID
        let token = StoreKitService.accountToken(for: user.id)
        let tx = try await session.buyProduct(identifier: id, options: [.appAccountToken(token)])
        XCTAssertEqual(tx.productType, .nonConsumable)
        XCTAssertNil(tx.expirationDate)
        XCTAssertEqual(tx.appAccountToken, token)

        func makeManager(_ auth: AuthState) -> SubscriptionManager {
            let manager = SubscriptionManager(recoveryDefaults: defaults, listenForUpdates: false,
                useDebugOverrides: false, restoreOperation: { XCTFail("Unexpected manual restore") },
                purchaseOperation: { _, _ in XCTFail("Unexpected purchase") })
            manager.bind(to: auth)
            return manager
        }
        func verify(_ manager: SubscriptionManager) async {
            await manager.checkEntitlements(coalescing: true)
            XCTAssertTrue(manager.isPremium)
            XCTAssertFalse(manager.needsLifetimeRecovery)
            XCTAssertFalse(manager.canPurchase(productID: id))
            XCTAssertEqual(manager.accessDecision(requiresPremium: true), .allowed)
            XCTAssertEqual(manager.entitlementSnapshots.first?.transactionID, tx.id)
        }

        do {
            let first = makeSubscriptionAuthState()
            let manager = makeManager(first)
            first.login(user: user)
            await verify(manager)
        }

        let credentials = MockCredentials(hasRefreshToken: true)
        credentials.trustedLocalAccount = .init(userID: user.id, provider: user.provider)
        let backend = APIClientProfileTests.returningMemberBackend(refreshStatus: status, userID: user.id)
        let auth = AuthState(backend: backend, credentials: credentials, defaults: defaults,
                             ownerContext: CurrentOwnerContext(defaults: defaults))
        let manager = makeManager(auth)
        XCTAssertFalse(manager.isPremium)
        await auth.bootstrap()
        var paths = ["/user/profile"]
        if status != nil { paths.append("/auth/refresh") }
        if status == 200 { paths.append("/user/profile") }
        XCTAssertEqual(APIClientProfileTests.returningMemberPaths, paths)
        if status == 401 {
            XCTAssertEqual(auth.phase, .signedOut)
            XCTAssertNil(credentials.trustedLocalAccount)
            XCTAssertFalse(manager.isPremium)
            XCTAssertEqual(manager.accessDecision(requiresPremium: true), .requiresLogin)
            auth.login(user: user)
        } else if status == nil {
            XCTAssertEqual(auth.phase, .offlineAccount(user))
        } else {
            XCTAssertTrue(auth.isLoggedIn)
            XCTAssertEqual(auth.currentUser?.id, user.id)
        }
        await verify(manager)
        XCTAssertEqual(session.allTransactions().filter { $0.state == .purchased }.count, 1)
    }
}
