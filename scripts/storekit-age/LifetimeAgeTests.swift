import XCTest
import StoreKit
import StoreKitTest
@testable import AgeHost

@MainActor
final class LifetimeAgeTests: XCTestCase {
    func testPurchaseErrorPrivacy() {
        let nested = NSError(domain: "AMSErrorDomain", code: 305, userInfo: [
            "AMSServerErrorCode": 123, "AMSStatusCode": "private", NSLocalizedDescriptionKey: "sensitive",
            NSUnderlyingErrorKey: NSError(domain: "secret", code: 98765)
        ])
        let error = StoreKitError.systemError(NSError(domain: "ASDErrorDomain", code: 500,
            userInfo: [NSUnderlyingErrorKey: nested]))
        XCTAssertEqual(PurchaseFailure.diagnostic(error), "system/ASDErrorDomain-500/AMSErrorDomain-305-AMSServerErrorCode-123/other")
        XCTAssertEqual(PurchaseFailure.notice(for: error), .proFailed)
        XCTAssertEqual(PurchaseFailure.notice(for: Product.PurchaseError.purchaseNotAllowed), .proPurchaseRestricted)
        XCTAssertEqual(PurchaseFailure.notice(for: Product.PurchaseError.productUnavailable), .proPurchaseUnavailable)
        XCTAssertEqual(PurchaseFailure.notice(for: StoreKitError.notAvailableInStorefront), .proPurchaseUnavailable)
    }

    func testPurchaseErrorReconciliation() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState()
        session.disableDialogs = true
        let id = StoreKitService.lifetimeID
        let products = try await Product.products(for: [id])
        let product = try XCTUnwrap(products.first)
        let auth = AuthState()
        auth.phase = .authenticated(TestOwner(id: "owner"))
        for owner in [nil, "owner", "other"] {
            var attempts = 0
            let manager = SubscriptionManager(entitlementLoader: {
                guard attempts > 0, let owner else { return [] }
                return [.init(productID: id, expirationDate: nil, revocationDate: nil,
                              appAccountToken: StoreKitService.accountToken(for: owner), transactionID: 45)]
            }, lifetimeLookup: { .init() }, retryDelays: [], listenForUpdates: false,
            useDebugOverrides: false, restoreOperation: { XCTFail("Unexpected sync") },
            purchaseOperation: { _, _ in
                attempts += 1
                throw StoreKitError.systemError(URLError(.timedOut))
            })
            manager.bind(to: auth)
            await manager.checkEntitlements()
            let outcome = await manager.purchaseResult(product)
            XCTAssertEqual(attempts, 1)
            XCTAssertEqual(outcome, owner == "owner" ? .unlocked : .failed)
            XCTAssertEqual(manager.isPremium, owner == "owner")
            if owner == nil { XCTAssertEqual(manager.transactionErrorKey, .proPurchaseNetwork) }
            if owner == "other" { XCTAssertEqual(manager.transactionErrorKey, .proOtherOwner) }
        }
    }

    func testNextDay() async throws { try await verify(days: 1) }
    func testNextMonth() async throws { try await verify(days: 31) }
    func testNextYear() async throws { try await verify(days: 365) }

    func testReconnectDuringOfflineReadRechecksSameOwner() async throws {
        let user = TestOwner(id: "same-owner")
        let auth = AuthState()
        let id = StoreKitService.lifetimeID
        let token = StoreKitService.accountToken(for: user.id)
        var reads = 0
        var release: CheckedContinuation<Void, Never>?
        let manager = SubscriptionManager(entitlementLoader: {
            reads += 1
            if reads == 1 {
                await withCheckedContinuation { release = $0 }
                return []
            }
            return [.init(productID: id, expirationDate: nil, revocationDate: nil, appAccountToken: token, transactionID: 37)]
        }, lifetimeLookup: { .init() }, retryDelays: [], listenForUpdates: false, useDebugOverrides: false)
        manager.bind(to: auth)
        auth.phase = .offlineAccount(user)
        for _ in 0..<100 where release == nil { try await Task.sleep(for: .milliseconds(10)) }
        let resume = try XCTUnwrap(release)
        let revision = manager.accessSessionRevision
        auth.phase = .authenticated(user)
        await Task.yield()
        resume.resume()
        for _ in 0..<100 where !manager.isPremium { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(reads, 2)
        XCTAssertTrue(manager.isPremium)
        XCTAssertEqual(manager.accessSessionRevision, revision)
        XCTAssertFalse(manager.canPurchase(productID: id))
    }

    func testUnresolvedRetriesAreBoundedAndCancelOnSwitch() async throws {
        let auth = AuthState()
        let owner = TestOwner(id: "previous-owner")
        let token = StoreKitService.accountToken(for: owner.id)
        let id = StoreKitService.lifetimeID
        var lookups = 0
        let manager = SubscriptionManager(entitlementLoader: { [] }, lifetimeLookup: {
            lookups += 1
            return StoreEntitlementRead(lifetimeHistory: [token])
        }, retryDelays: [.milliseconds(60)], listenForUpdates: false, useDebugOverrides: false)
        manager.bind(to: auth)
        auth.phase = .authenticated(owner)
        await manager.checkEntitlements(coalescing: true)
        XCTAssertTrue(manager.needsLifetimeRecovery)
        XCTAssertFalse(manager.isPremium)
        XCTAssertFalse(manager.canPurchase(productID: id))
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(lookups, 2)
        XCTAssertFalse(manager.isRefreshingEntitlements)
        manager.setApplicationActive(false)
        manager.setApplicationActive(true)
        await manager.checkEntitlements(coalescing: true)
        auth.phase = .guest
        XCTAssertFalse(manager.needsLifetimeRecovery)
        auth.phase = .authenticated(TestOwner(id: "other-owner"))
        await manager.checkEntitlements(coalescing: true)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(lookups, 4)
        XCTAssertFalse(manager.isPremium)
        XCTAssertEqual(manager.ownershipKey, .proOtherOwner)
    }

    func testDelayedLifetimeCanRecoverButVerifiedRevocationStopsRetry() async throws {
        let user = TestOwner(id: "late-owner")
        let token = StoreKitService.accountToken(for: user.id)
        let id = StoreKitService.lifetimeID
        for revoked in [false, true] {
            let auth = AuthState()
            var lookups = 0
            let manager = SubscriptionManager(entitlementLoader: { [] }, lifetimeLookup: {
                lookups += 1
                if lookups == 1 { return .init(lifetimeUnverified: true) }
                if revoked { return .init(revokedOwners: [token]) }
                return .init(records: [.init(productID: id, expirationDate: nil, revocationDate: nil,
                                              appAccountToken: token, transactionID: 29)])
            }, retryDelays: [.milliseconds(50), .milliseconds(50)], listenForUpdates: false, useDebugOverrides: false)
            manager.bind(to: auth)
            auth.phase = .authenticated(user)
            await manager.checkEntitlements(coalescing: true)
            XCTAssertTrue(manager.needsLifetimeRecovery)
            XCTAssertFalse(manager.isPremium)
            try await Task.sleep(for: .milliseconds(300))
            XCTAssertEqual(lookups, 2)
            XCTAssertFalse(manager.needsLifetimeRecovery)
            XCTAssertEqual(manager.isPremium, !revoked)
        }
    }

    func testManualSyncDistinguishesEmptyResultAndLateDelivery() async throws {
        let owner = TestOwner(id: "known-owner")
        let token = StoreKitService.accountToken(for: owner.id)
        let id = StoreKitService.lifetimeID
        for late in [false, true] {
            var syncs = 0
            var queriesAfterSync = 0
            var available = false
            let auth = AuthState()
            let manager = SubscriptionManager(entitlementLoader: { [] }, lifetimeLookup: {
                if syncs > 0 { queriesAfterSync += 1 }
                if available || (late && queriesAfterSync >= 2) {
                    return .init(records: [.init(productID: id, expirationDate: nil, revocationDate: nil,
                                                appAccountToken: token, transactionID: 57)])
                }
                return .init(lifetimeHistory: [token])
            }, retryDelays: [], listenForUpdates: false, useDebugOverrides: false,
               restoreOperation: { syncs += 1 }, purchaseOperation: { _, _ in XCTFail("Unexpected payment") })
            manager.bind(to: auth)
            auth.phase = .authenticated(owner)
            await manager.checkEntitlements(coalescing: true)
            let result = await manager.restoreResult()
            XCTAssertEqual(result, late ? .restored : .failed(.proRestoreUnresolved))
            XCTAssertEqual(manager.isPremium, late)
            XCTAssertFalse(manager.canPurchase(productID: id))
            if !late {
                XCTAssertEqual(manager.transactionErrorKey, .proRestoreUnresolved)
                available = true
                await manager.checkEntitlements()
                XCTAssertNil(manager.transactionErrorKey)
                XCTAssertTrue(manager.isPremium)
            }
            XCTAssertEqual(syncs, 1)
        }
    }

    func testRestoreReportsSyncFailuresSeparately() async {
        for (error, key) in [(StoreKitError.unknown, CueLanguage.Key.proRestoreFailed),
                             (.networkError(URLError(.notConnectedToInternet)), .accountOffline),
                             (.networkError(URLError(.timedOut)), .accountTimeout)] {
            let auth = AuthState()
            let manager = SubscriptionManager(entitlementLoader: { [] }, listenForUpdates: false,
               useDebugOverrides: false, restoreOperation: { throw error })
            manager.bind(to: auth)
            auth.phase = .authenticated(TestOwner(id: "owner"))
            let result = await manager.restoreResult()
            XCTAssertEqual(result, .failed(key))
            XCTAssertFalse(manager.isPremium)
            XCTAssertFalse(manager.isTransacting)
        }
        for language in [CueLanguage.simplified, .traditional, .english] {
            XCTAssertNotEqual(language.text(.proRestoreFailed), language.text(.proRestoreUnresolved))
        }
    }

    func testFirstPurchaseAutoDeliveryThenRefund() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        defer { session.clearTransactions() }
        let suite = "LifetimeAgeTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let auth = AuthState()
        auth.phase = .authenticated(TestOwner(id: "new-owner"))
        let manager = SubscriptionManager(recoveryDefaults: defaults, useDebugOverrides: false,
                                          restoreOperation: { XCTFail("Unexpected manual restore") })
        manager.bind(to: auth)
        await manager.loadProducts()
        await manager.checkEntitlements(coalescing: true)
        let product = try XCTUnwrap(manager.lifetimeProduct)
        XCTAssertTrue(manager.canPurchase(productID: product.id))
        let bought = await manager.purchaseResult(product)
        XCTAssertEqual(bought, .unlocked)
        XCTAssertTrue(manager.isPremium)
        XCTAssertFalse(manager.canPurchase(productID: product.id))
        XCTAssertEqual(session.allTransactions().count, 1)
        let tx = try XCTUnwrap(session.allTransactions().first)
        try session.refundTransaction(identifier: tx.identifier)
        for _ in 0..<60 {
            if !manager.isPremium && !manager.isRefreshingEntitlements { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertFalse(manager.isPremium)
        XCTAssertFalse(manager.needsLifetimeRecovery)
        XCTAssertNil(defaults.string(forKey: "storekit.lifetime.lastVerifiedOwner"))
    }

    func testStaleHintThenNormalPurchaseAndReopen() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        defer { session.clearTransactions() }
        let owner = TestOwner(id: "normal-owner")
        let token = StoreKitService.accountToken(for: owner.id)
        let id = StoreKitService.lifetimeID
        let suite = "LifetimeAgeTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let key = "storekit.lifetime.lastVerifiedOwner"
        defaults.set(token.uuidString, forKey: key)
        let auth = AuthState()
        auth.phase = .authenticated(owner)
        let manager = SubscriptionManager(recoveryDefaults: defaults, retryDelays: [],
                                          listenForUpdates: false, useDebugOverrides: false)
        manager.bind(to: auth)
        await manager.checkEntitlements(coalescing: true)
        await manager.loadProducts()
        let product = try XCTUnwrap(manager.lifetimeProduct)
        XCTAssertTrue(manager.needsLifetimeRecovery)
        let blocked = await manager.purchaseResult(product)
        XCTAssertEqual(blocked, .confirming)
        let restore = await manager.restoreResult()
        XCTAssertEqual(restore, .failed(.proMissing))
        XCTAssertNil(defaults.string(forKey: key))
        XCTAssertTrue(manager.canPurchase(productID: id))
        XCTAssertFalse(manager.isPremium)
        XCTAssertTrue(session.allTransactions().isEmpty)
        let result = await manager.purchaseResult(product)
        XCTAssertEqual(result, .unlocked)
        XCTAssertEqual(manager.entitlementSnapshots.first?.appAccountToken, token)
        XCTAssertEqual(manager.entitlementSnapshots.first?.environment, .xcode)
        XCTAssertEqual(defaults.string(forKey: key), token.uuidString)
        XCTAssertFalse(defaults.bool(forKey: "storekit.lifetime.awaitingDelivery." + token.uuidString))
        let reopened = SubscriptionManager(recoveryDefaults: defaults, listenForUpdates: false,
            useDebugOverrides: false, restoreOperation: { XCTFail("Unexpected sync") })
        reopened.bind(to: auth)
        await reopened.checkEntitlements(coalescing: true)
        XCTAssertTrue(reopened.isPremium)
        auth.phase = .guest
        XCTAssertFalse(reopened.isPremium)
        auth.phase = .authenticated(TestOwner(id: "other"))
        await reopened.checkEntitlements(coalescing: true)
        XCTAssertFalse(reopened.isPremium)
        XCTAssertFalse(reopened.canPurchase(productID: id))
        auth.phase = .authenticated(owner)
        await reopened.checkEntitlements(coalescing: true)
        XCTAssertTrue(reopened.isPremium)
        let repeatRequest = await reopened.purchaseResult(product)
        XCTAssertEqual(repeatRequest, .unlocked)
        XCTAssertEqual(session.allTransactions().filter { $0.state == .purchased }.count, 1)
        for await tx in Transaction.unfinished { XCTFail("Undelivered \(tx.unsafePayloadValue.productID)") }
    }

    func testRestoreProtectsTransactionEvidenceAndPendingDelivery() async throws {
        let owner = TestOwner(id: "protected-owner")
        let token = StoreKitService.accountToken(for: owner.id)
        let key = "storekit.lifetime.lastVerifiedOwner"
        let suite = "LifetimeAgeTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        for scenario in ["unverified", "history", "other", "unknown", "pending", "offline", "network", "cancel"] {
            defaults.set(token.uuidString, forKey: key)
            defaults.set(scenario == "pending", forKey: "storekit.lifetime.awaitingDelivery." + token.uuidString)
            let auth = AuthState()
            auth.phase = scenario == "offline" ? .offlineAccount(owner) : .authenticated(owner)
            var first = false
            let manager = SubscriptionManager(entitlementLoader: { [] }, lifetimeLookup: {
                defer { first = false }
                return .init(lifetimeUnverified: first && scenario == "unverified")
            }, historyLookup: {
                switch scenario {
                case "history": return .init(lifetimeHistory: [token])
                case "other": return .init(lifetimeHistory: [UUID()])
                case "unknown": return .init(lifetimeHistory: [nil])
                default: return .init()
                }
            }, recoveryDefaults: defaults, retryDelays: [], listenForUpdates: false, useDebugOverrides: false,
               restoreOperation: {
                if scenario == "network" { throw URLError(.notConnectedToInternet) }
                if scenario == "cancel" { throw CancellationError() }
                first = true
            })
            manager.bind(to: auth)
            await manager.checkEntitlements(coalescing: true)
            let outcome = await manager.restoreResult()
            XCTAssertNotEqual(outcome, .failed(.proMissing), scenario)
            XCTAssertEqual(defaults.string(forKey: key), token.uuidString, scenario)
            XCTAssertFalse(manager.isPremium, scenario)
            XCTAssertFalse(manager.canPurchase(productID: StoreKitService.lifetimeID), scenario)
        }
    }

    func testAccountChangeDuringRestorePreservesHint() async throws {
        let owner = TestOwner(id: "old-owner")
        let token = StoreKitService.accountToken(for: owner.id)
        let key = "storekit.lifetime.lastVerifiedOwner"
        let suite = "LifetimeAgeTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(token.uuidString, forKey: key)
        let auth = AuthState()
        auth.phase = .authenticated(owner)
        let manager = SubscriptionManager(entitlementLoader: { [] }, lifetimeLookup: { .init() },
            historyLookup: { auth.phase = .guest; return .init() },
            recoveryDefaults: defaults, retryDelays: [], listenForUpdates: false, useDebugOverrides: false,
            restoreOperation: {})
        manager.bind(to: auth)
        await manager.checkEntitlements(coalescing: true)
        let result = await manager.restoreResult()
        XCTAssertEqual(result, .sessionChanged)
        XCTAssertEqual(defaults.string(forKey: key), token.uuidString)
        XCTAssertFalse(manager.isPremium)
    }

    private func verify(days: Int) async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        defer { session.clearTransactions() }
        let user = TestOwner(id: "returning-owner")
        let id = StoreKitService.lifetimeID
        let date = Date().addingTimeInterval(-Double(days) * 86_400)
        let token = StoreKitService.accountToken(for: user.id)
        let tx = try await session.buyProduct(identifier: id, options: [.appAccountToken(token), .purchaseDate(date)])
        XCTAssertEqual(tx.purchaseDate.timeIntervalSince(date), 0, accuracy: 2)
        XCTAssertEqual(tx.productType, .nonConsumable)
        XCTAssertNil(tx.expirationDate)
        XCTAssertEqual(tx.appAccountToken, token)
        print("PRO_AGE days=\(days) requested=\(date) returned=\(tx.purchaseDate)")

        let suite = "LifetimeAgeTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        for phase in [AuthPhase.authenticated(user), .offlineAccount(user), .authenticated(user)] {
            let auth = AuthState()
            let manager = SubscriptionManager(recoveryDefaults: defaults, listenForUpdates: false,
                useDebugOverrides: false, restoreOperation: { XCTFail("Unexpected manual restore") },
                purchaseOperation: { _, _ in XCTFail("Unexpected purchase") })
            manager.bind(to: auth)
            XCTAssertFalse(manager.isPremium)
            auth.phase = phase
            await manager.checkEntitlements(coalescing: true)
            XCTAssertTrue(manager.isPremium)
            XCTAssertFalse(manager.needsLifetimeRecovery)
            XCTAssertFalse(manager.canPurchase(productID: id))
            XCTAssertEqual(manager.accessDecision(requiresPremium: true), .allowed)
            XCTAssertEqual(manager.entitlementSnapshots.first?.transactionID, tx.id)
        }
        XCTAssertEqual(session.allTransactions().filter { $0.state == .purchased }.count, 1)
    }
}
