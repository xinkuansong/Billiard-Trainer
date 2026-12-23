import Combine
import OSLog
import StoreKit
import SwiftUI

@MainActor
final class SubscriptionManager: ObservableObject {

    static let shared = SubscriptionManager(recoveryDefaults: .standard)
    private static let log = Logger(subsystem: "com.youbilliards.cuephys", category: "Entitlements")
    // A recovery hint only. Never use it to grant access or identify a transaction.
    nonisolated private static let recoveryKey = "storekit.lifetime.lastVerifiedOwner"
    nonisolated private static func deliveryKey(_ token: UUID) -> String {
        "storekit.lifetime.awaitingDelivery." + token.uuidString
    }

    nonisolated static func forgetRecoveryHint(for userID: String, defaults: UserDefaults) {
        defaults.removeObject(forKey: deliveryKey(StoreKitService.accountToken(for: userID)))
        if defaults.string(forKey: recoveryKey) == StoreKitService.accountToken(for: userID).uuidString {
            defaults.removeObject(forKey: recoveryKey)
        }
    }

    // MARK: - Published State

    @Published private(set) var isPremium: Bool = false
    @Published private(set) var products: [Product] = []
    @Published private(set) var purchasedProductIDs: Set<String> = []
    @Published private(set) var entitlementSnapshots: [StoreEntitlementSnapshot] = []
    @Published private(set) var isRefreshingEntitlements = false
    @Published private(set) var hasResolvedEntitlements = false
    @Published private(set) var needsLifetimeRecovery = false
    @Published private(set) var isLoadingProducts = false
    @Published private(set) var isTransacting = false
    var isLoading: Bool { isLoadingProducts || isTransacting }
    enum PurchaseOutcome: Equatable { case unlocked, cancelled, pending, confirming, sessionChanged, failed, busy }
    @Published private(set) var purchaseOutcome: PurchaseOutcome?
    @Published private(set) var awaitingProductID: String?
    @Published private(set) var ownershipKey: CueLanguage.Key?
    @Published private(set) var transactionErrorKey: CueLanguage.Key?
    @Published private(set) var productErrorKey: CueLanguage.Key?

    var purchaseOwnershipMessage: String? { ownershipKey.map { CueLanguage.simplified.text($0) } }
    var errorMessage: String? { transactionErrorKey.map { CueLanguage.simplified.text($0) } }

    // MARK: - Sorted products for UI

    var lifetimeProduct: Product? { products.first { $0.id == StoreKitService.lifetimeID } }

    var entitlementStatusLabel: String { entitlementStatusLabel(in: .simplified) }

    func entitlementStatusLabel(in language: CueLanguage) -> String {
        Self.entitlementStatusLabel(
            productIDs: purchasedProductIDs,
            snapshots: entitlementSnapshots,
            isPremium: isPremium, language: language
        )
    }

    static func entitlementStatusLabel(productIDs: Set<String>,
                                       snapshots: [StoreEntitlementSnapshot],
                                       isPremium: Bool,
                                       language: CueLanguage = .simplified,
                                       region: Locale = .current) -> String {
        if productIDs.contains(StoreKitService.lifetimeID) { return language.text(.profileActiveForever) }
        let subscriptionIDs: Set<String> = [StoreKitService.monthlyID, StoreKitService.yearlyID]
        if let expiration = snapshots
            .filter({ subscriptionIDs.contains($0.productID) && $0.revocationDate == nil })
            .compactMap(\.expirationDate)
            .max() {
            if expiration < Date(), isPremium { return language.text(.profileRenewalPending) }
            let formatter = DateFormatter()
            if language == .english {
                var locale = Locale.Components(locale: region)
                locale.languageComponents.languageCode = "en"
                locale.languageComponents.script = nil
                formatter.locale = Locale(components: locale)
                formatter.setLocalizedDateFormatFromTemplate("yMMMd")
            } else {
                formatter.locale = Locale(identifier: language == .traditional ? "zh_Hant_TW" : "zh_CN")
                formatter.dateFormat = "yyyy年M月d日"
            }
            return language.text(.profileValidUntil)
                .replacingOccurrences(of: "{date}", with: formatter.string(from: expiration))
        }
        if !productIDs.isDisjoint(with: subscriptionIDs) { return language.text(.profileRefreshSubscription) }
        return isPremium ? language.text(.profileRefreshPro) : language.text(.profileNoSubscription)
    }

    // MARK: - Private

    private let productLoader: @Sendable () async throws -> [Product]
    private var transactionListener: Task<Void, Error>?

    private var authObservation: AnyCancellable?
    private var authenticatedUserID: String?
    private var online = false
    private var applicationActive = true
    private var retry: Task<Void, Never>?
    private var retryIndex = 0
    private let retryDelays: [Duration]
    private var sessionRevision = 0
    var accessSessionRevision: Int { sessionRevision }
    private var entitlementRequestRevision = 0
    private var entitlementRefresh: (revision: Int, task: Task<StoreEntitlementRead, Never>)?
    private var hasAuthenticatedSession = false
    private let entitlementLoader: () async -> StoreEntitlementRead
    private let lifetimeLookup: (() async -> StoreEntitlementRead)?
    private let historyLookup: (() async -> StoreEntitlementRead)?
    private var lifetimeEvidenceRevision = 0
    private var syncingPurchases = false
    private let recoveryDefaults: UserDefaults?
    private let useDebugOverrides: Bool
    private let restoreOperation: () async throws -> Void
    private let purchaseOperation: (Product, UUID) async throws -> StoreKit.Transaction?
    private let finishOperation: (StoreKit.Transaction) async -> Void
    private var deliveries: [UInt64: Task<Void, Never>] = [:]
    private var revokedIDs: Set<UInt64> = []

    init(
        entitlementLoader: (() async -> [StoreEntitlementSnapshot])? = nil,
        lifetimeLookup: (() async -> StoreEntitlementRead)? = nil,
        historyLookup: (() async -> StoreEntitlementRead)? = nil,
        recoveryDefaults: UserDefaults? = nil,
        retryDelays: [Duration] = [.seconds(2), .seconds(4), .seconds(8)],
        listenForUpdates: Bool = true,
        useDebugOverrides: Bool = true,
        productLoader: @escaping @Sendable () async throws -> [Product] = {
            try await StoreKitService.shared.loadProducts()
        },
        restoreOperation: @escaping () async throws -> Void = { try await StoreKitService.shared.restorePurchases() },
        finishOperation: @escaping (StoreKit.Transaction) async -> Void = { await $0.finish() },
        purchaseOperation: ((Product, UUID) async throws -> Void)? = nil
    ) {
        self.retryDelays = retryDelays
        self.recoveryDefaults = recoveryDefaults
        if let entitlementLoader {
            self.entitlementLoader = { StoreEntitlementRead(records: await entitlementLoader()) }
            self.lifetimeLookup = lifetimeLookup
            self.historyLookup = historyLookup
        } else {
            self.entitlementLoader = { await StoreKitService.shared.readForDelivery() }
            self.lifetimeLookup = lifetimeLookup ?? { await StoreKitService.shared.lookupLifetime() }
            self.historyLookup = historyLookup ?? { await StoreKitService.shared.lifetimeHistory() }
        }
        self.productLoader = productLoader
        self.useDebugOverrides = useDebugOverrides
        self.restoreOperation = restoreOperation
        self.finishOperation = finishOperation
        if let purchaseOperation {
            self.purchaseOperation = { product, token in
                try await purchaseOperation(product, token)
                return nil
            }
        } else {
            self.purchaseOperation = { product, token in
                try await StoreKitService.shared.purchase(product, accountToken: token)
            }
        }
        #if DEBUG
        if useDebugOverrides { Self.applyDebugPremiumLaunchOverrides() }
        isDebugPremiumPersisted = UserDefaults.standard.bool(forKey: Self.debugPremiumUnlockedKey)
        if allowsPremiumSession && useDebugOverrides && Self.isEntitlementForcedPremium {
            isPremium = true
            hasResolvedEntitlements = true
        }
        #endif
        if listenForUpdates { transactionListener = listenForTransactions() }
    }

    deinit {
        retry?.cancel()
        transactionListener?.cancel()
        entitlementRefresh?.task.cancel()
    }

    /// Bind before bootstrap so every account transition clears presentation synchronously.
    func bind(to authState: AuthState) {
        authObservation = authState.$phase.sink { [weak self] phase in
            self?.updateSession(phase)
        }
        #if DEBUG && os(iOS)
        AccountDiagnostics.recordAppEnvironment()
        #endif
    }

    private var allowsPremiumSession: Bool {
        if authenticatedUserID != nil { return true }
        #if DEBUG
        // Explicit UI launch fixtures may render Pro without a server login. Once an
        // account has logged in, even this fixture must respect its subsequent logout.
        if useDebugOverrides && !hasAuthenticatedSession &&
            ProcessInfo.processInfo.arguments.contains(Self.forcePremiumArgument) {
            return true
        }
        #endif
        return false
    }

    private func updateSession(_ phase: AuthPhase) {
        let userID: String?
        let wasOnline = online
        switch phase {
        case .authenticated(let user): userID = user.id; online = true
        case .offlineAccount(let user): userID = user.id; online = false
        default: userID = nil; online = false
        }
        if !online { resetRetry() }
        if userID != authenticatedUserID || online != wasOnline {
            if userID == nil { AccountDiagnostics.record("signed-out") }
            else if online { AccountDiagnostics.record("authenticated") }
            else { AccountDiagnostics.record("local-identity") }
        }
        guard userID != authenticatedUserID else {
            // Authentication may finish while the offline read is still pending.
            // Never let that earlier result be the last word on a missing purchase.
            guard online, !wasOnline else { return }
            let revision = sessionRevision
            Task { [weak self] in
                guard let self, self.sessionRevision == revision, self.online else { return }
                if self.entitlementRefresh != nil {
                    await self.checkEntitlements(coalescing: true)
                }
                guard self.sessionRevision == revision, self.online,
                      !self.purchasedProductIDs.contains(StoreKitService.lifetimeID) else { return }
                Self.log.info("Rechecking lifetime after account recovery")
                await self.checkEntitlements(coalescing: true, verifyLifetime: true)
            }
            return
        }
        // Clear access synchronously. A matching account can still recognize a
        // previous purchase after sign-out without inheriting any permissions.
        authenticatedUserID = userID
        if userID != nil { hasAuthenticatedSession = true }
        sessionRevision += 1
        awaitingProductID = nil
        purchaseOutcome = nil
        clearEntitlements()
        if userID != nil {
            let revision = sessionRevision
            Task { [weak self] in
                guard let self, self.sessionRevision == revision else { return }
                await self.checkEntitlements(coalescing: true, verifyLifetime: true)
            }
        }
    }

    func setApplicationActive(_ active: Bool) {
        guard applicationActive != active else { return }
        applicationActive = active
        if !active { resetRetry() }
        // Foregrounding also triggers the normal scene entitlement read.
    }

    private func resetRetry() {
        retry?.cancel()
        retry = nil
        retryIndex = 0
    }

    private func scheduleRecoveryIfNeeded() {
        guard needsLifetimeRecovery else { resetRetry(); return }
        guard !syncingPurchases, online, applicationActive, retry == nil, retryIndex < retryDelays.count else { return }
        let delay = retryDelays[retryIndex]
        let revision = sessionRevision
        retryIndex += 1
        retry = Task { [weak self] in
            do { try await Task.sleep(for: delay) } catch { return }
            guard !Task.isCancelled, let self, self.sessionRevision == revision else { return }
            self.retry = nil
            guard self.online, self.applicationActive, self.needsLifetimeRecovery else { return }
            Self.log.info("Rechecking unresolved lifetime entitlement")
            await self.checkEntitlements(coalescing: true, verifyLifetime: true)
        }
    }

    private func clearEntitlements() {
        resetRetry()
        invalidateEntitlementRefresh()
        isPremium = false
        purchasedProductIDs = []
        ownershipKey = nil
        entitlementSnapshots = []
        hasResolvedEntitlements = false
        needsLifetimeRecovery = false
        transactionErrorKey = nil
    }

    private func invalidateEntitlementRefresh() {
        entitlementRequestRevision += 1
        entitlementRefresh?.task.cancel()
        entitlementRefresh = nil
        isRefreshingEntitlements = false
    }

    func accessDecision(requiresPremium: Bool) -> ProAccessPolicy.Decision {
        ProAccessPolicy.decision(requiresPremium: requiresPremium,
                                 hasSession: allowsPremiumSession,
                                 isPremium: isPremium,
                                 hasResolvedEntitlements: hasResolvedEntitlements)
    }

    // MARK: - Load Products

    func loadProducts() async {
        guard products.isEmpty, !isLoadingProducts, !Task.isCancelled else { return }
        isLoadingProducts = true
        defer { isLoadingProducts = false }

        print("[StoreKit] ⏳ Requesting products for ID: \(StoreKitService.lifetimeID)")

        do {
            // 加超时：StoreKit 在模拟器未配置 .storekit / 无网络时 `Product.products`
            // 可能长期挂起，导致 isLoading 永不归位、Paywall 价格/按钮一直转圈
            // （UR-20260529 U-04）。超时后归入错误态，复用既有「重试」UI。
            let loaded = try await loadProductsWithTimeout(seconds: 8)
            products = loaded.sorted { $0.price < $1.price }
            if lifetimeProduct?.type == .nonConsumable { AccountDiagnostics.record("lifetime-product-loaded") }
            else { AccountDiagnostics.record("lifetime-product-unavailable") }
            if loaded.isEmpty {
                print("[StoreKit] ⚠️ Product.products returned EMPTY")
                print("[StoreKit] 💡 Check: Xcode → Edit Scheme → Run → Options → StoreKit Configuration → select Products.storekit")
                #if targetEnvironment(simulator)
                print("[StoreKit] Running on Simulator")
                #else
                print("[StoreKit] Running on Device — ensure launched from Xcode")
                #endif
                #if DEBUG && targetEnvironment(simulator)
                productErrorKey = .proSimulatorSetup
                #else
                productErrorKey = .proNetwork
                #endif
            } else {
                print("[StoreKit] ✅ Loaded \(loaded.count) products: \(loaded.map { "\($0.id) (\($0.displayPrice))" })")
                productErrorKey = nil
            }
        } catch is CancellationError where Task.isCancelled {
            // Leaving the page cancels this wait, not a purchase or an entitlement refresh.
            return
        } catch is TimeoutError {
            print("[StoreKit] ⏱️ loadProducts timed out")
            productErrorKey = .proTimeout
        } catch {
            print("[StoreKit] ❌ loadProducts error: \(error)")
            productErrorKey = .proLoadFailed
        }
    }

    private struct TimeoutError: Error {}

    /// A task group waits for all children on exit, even if StoreKit ignores cancellation.
    /// Give each request a one-shot mailbox. Only its caller can publish a result.
    private func loadProductsWithTimeout(seconds: Double) async throws -> [Product] {
        let (results, sender) = AsyncStream<Result<[Product], Error>>.makeStream(
            bufferingPolicy: .bufferingOldest(1)
        )
        let request = Task { [productLoader] in
            do {
                let products = try await productLoader()
                sender.yield(.success(products))
            } catch {
                sender.yield(.failure(error))
            }
        }
        let deadline = Task {
            do {
                try await Task.sleep(for: .seconds(seconds))
            } catch {
                return // The request finished or the caller cancelled the wait.
            }
            sender.yield(.failure(TimeoutError()))
        }
        defer {
            sender.finish()
            request.cancel()
            deadline.cancel()
        }
        var iterator = results.makeAsyncIterator()
        guard let result = await iterator.next() else { throw CancellationError() }
        try Task.checkCancellation()
        return try result.get()
    }

    func retryLoadProducts() async {
        guard !Task.isCancelled, !isLoadingProducts else { return }
        products = []
        productErrorKey = nil
        await loadProducts()
    }

    // MARK: - Test-only Entitlement Override（X-v31-3 / 模拟器持久解锁）

    #if DEBUG
    /// 强制订阅态：`simctl launch` / 点图标不会注入 `Products.storekit`，
    /// 模拟器买不成 Pro。`-forcePremium` 与 UserDefaults 持久开关把 `isPremium`
    /// 注入，使**所有**依赖它的门禁看到同一状态。
    nonisolated static let forcePremiumArgument = "-forcePremium"
    /// 既有开关：强制未订阅态。同时传入时它优先，保持既有 premium-gate 用例确定性。
    nonisolated static let forceNonPremiumArgument = "-forceNonPremium"
    /// UI 测试启动时清掉本机持久解锁，避免手动解锁污染用例。
    nonisolated static let resetDebugPremiumArgument = "-resetDebugPremium"
    nonisolated static let debugPremiumUnlockedKey = "debug.premiumUnlocked"

    @Published private(set) var isDebugPremiumPersisted: Bool = false

    static var isEntitlementForcedPremium: Bool {
        isEntitlementForcedPremium(
            arguments: ProcessInfo.processInfo.arguments,
            defaults: .standard
        )
    }

    nonisolated static func isEntitlementForcedPremium(
        arguments: [String],
        defaults: UserDefaults
    ) -> Bool {
        guard !arguments.contains(forceNonPremiumArgument) else { return false }
        if arguments.contains(forcePremiumArgument) { return true }
        return defaults.bool(forKey: debugPremiumUnlockedKey)
    }

    /// `-resetDebugPremium` 先清持久位；随后若带 `-forcePremium`（且无 `-forceNonPremium`）再写入。
    nonisolated static func applyDebugPremiumLaunchOverrides(
        arguments: [String] = ProcessInfo.processInfo.arguments,
        defaults: UserDefaults = .standard
    ) {
        if arguments.contains(resetDebugPremiumArgument) {
            defaults.set(false, forKey: debugPremiumUnlockedKey)
        }
        if arguments.contains(forcePremiumArgument),
           !arguments.contains(forceNonPremiumArgument) {
            defaults.set(true, forKey: debugPremiumUnlockedKey)
        }
    }

    func setDebugPremiumUnlocked(_ unlocked: Bool) {
        invalidateEntitlementRefresh()
        UserDefaults.standard.set(unlocked, forKey: Self.debugPremiumUnlockedKey)
        isDebugPremiumPersisted = unlocked
        if !allowsPremiumSession || ProcessInfo.processInfo.arguments.contains(Self.forceNonPremiumArgument) {
            isPremium = false
            return
        }
        if unlocked {
            isPremium = true
            hasResolvedEntitlements = true
            return
        }
        Task { await checkEntitlements() }
    }
    #endif

    // MARK: - Check Entitlements

    /// Lifecycle reads can share a pending query. Purchases, restores and transaction
    /// updates must start a new query, because they carry newer entitlement information.
    func checkEntitlements(coalescing: Bool = false, verifyLifetime: Bool = false,
                           includeHistory: Bool = false) async {
        guard allowsPremiumSession else {
            clearEntitlements()
            return
        }
        let revision = sessionRevision
        #if DEBUG
        if useDebugOverrides && ProcessInfo.processInfo.arguments.contains(Self.forceNonPremiumArgument) {
            clearEntitlements()
            hasResolvedEntitlements = true
            return
        }
        if useDebugOverrides && Self.isEntitlementForcedPremium {
            invalidateEntitlementRefresh()
            isPremium = true
            hasResolvedEntitlements = true
            return
        }
        #endif
        guard let userID = authenticatedUserID else { return }
        let token = StoreKitService.accountToken(for: userID)
        let previouslyOwned = recoveryDefaults?.string(forKey: Self.recoveryKey) == token.uuidString
            || recoveryDefaults?.bool(forKey: Self.deliveryKey(token)) == true
            || (lifetimeLookup != nil && purchasedProductIDs.contains(StoreKitService.lifetimeID))
            || needsLifetimeRecovery || purchaseOutcome == .confirming
        var refresh: (revision: Int, task: Task<StoreEntitlementRead, Never>)
        if coalescing, let pending = entitlementRefresh {
            refresh = pending
        } else {
            entitlementRequestRevision += 1
            entitlementRefresh?.task.cancel()
            let loader = entitlementLoader, lookup = lifetimeLookup
            let history = includeHistory ? historyLookup : nil
            let checkLifetime = verifyLifetime || !hasResolvedEntitlements || ownershipKey != nil
            refresh = (entitlementRequestRevision, Task {
                var read = await loader()
                guard !Task.isCancelled, !read.includesLifetime, let lookup,
                      previouslyOwned || checkLifetime || read.lifetimeUnverified || !read.lifetimeHistory.isEmpty,
                      !read.revokedOwners.contains(token) else { return read }
                let additional = await lookup()
                read.merge(additional)
                if !read.includesLifetime, let history, !Task.isCancelled {
                    read.merge(await history())
                }
                if !read.includesLifetime && !read.revokedOwners.contains(token)
                    && (previouslyOwned || read.lifetimeUnverified || read.lifetimeHistory.contains(token)) {
                    // Keep the last verified UI while StoreKit settles, never across accounts.
                    do { try await Task.sleep(for: .milliseconds(350)) }
                    catch { return read }
                    let retry = await loader()
                    read.records.removeAll()
                    read.unfinished.removeAll()
                    read.merge(retry)
                }
                return read
            })
            entitlementRefresh = refresh
            isRefreshingEntitlements = true
        }
        // A transaction update can replace a restore or refund query while it is
        // suspended. Join that newer read before the caller inspects access. Never
        // follow a query into another session or publish the same result twice.
        var loaded = await refresh.task.value
        while revision == sessionRevision, let latest = entitlementRefresh,
              latest.revision != refresh.revision {
            refresh = latest
            loaded = await latest.task.value
        }
        guard revision == sessionRevision, allowsPremiumSession else { return }
        guard entitlementRefresh?.revision == refresh.revision else {
            // Another waiter already published this read. Share its delivery
            // barrier as well so callers never race a still-unfinished payment.
            if entitlementRequestRevision == refresh.revision {
                for tx in loaded.unfinished { await deliveries[tx.id]?.value }
            }
            return
        }
        let current = ProAccessPolicy.currentProEntitlements(in: loaded.records).filter { record in
            guard let id = record.transactionID, revokedIDs.contains(id) else { return true }
            if record.productID == StoreKitService.lifetimeID, let owner = record.appAccountToken {
                loaded.revokedOwners.insert(owner)
            }
            return false
        }
        let snapshots = current.filter { $0.appAccountToken == token }
        if loaded.includesLifetime || loaded.lifetimeUnverified || !loaded.lifetimeHistory.isEmpty
            || !loaded.revokedOwners.isEmpty {
            lifetimeEvidenceRevision += 1
        }
        let ownsLifetime = snapshots.contains { $0.productID == StoreKitService.lifetimeID }
        ownershipKey = nil
        if let lifetime = current.first(where: { $0.productID == StoreKitService.lifetimeID }),
           !ownsLifetime {
            ownershipKey = lifetime.appAccountToken == nil
                ? .proNoOwner
                : .proOtherOwner
        }
        let historicalOwner = loaded.lifetimeHistory.contains(token)
        if !ownsLifetime, ownershipKey == nil, !historicalOwner, !loaded.lifetimeHistory.isEmpty {
            ownershipKey = loaded.lifetimeHistory.contains(nil) ? .proNoOwner : .proOtherOwner
        }
        let revoked = !ownsLifetime && loaded.revokedOwners.contains(token)
        if ownsLifetime {
            recoveryDefaults?.set(token.uuidString, forKey: Self.recoveryKey)
            recoveryDefaults?.removeObject(forKey: Self.deliveryKey(token))
        } else if revoked {
            if let recoveryDefaults { Self.forgetRecoveryHint(for: userID, defaults: recoveryDefaults) }
            awaitingProductID = nil
            purchaseOutcome = nil
        }
        needsLifetimeRecovery = !ownsLifetime && ownershipKey == nil && !revoked
            && (previouslyOwned || loaded.lifetimeUnverified || historicalOwner)
        if needsLifetimeRecovery {
            Self.log.notice("Lifetime verification unresolved. Unverified: \(loaded.lifetimeUnverified, privacy: .public)")
        } else if isPremium != !snapshots.isEmpty {
            Self.log.info("Pro access changed. Active: \(!snapshots.isEmpty, privacy: .public), revoked: \(loaded.revokedOwners.contains(token), privacy: .public)")
        }
        entitlementSnapshots = snapshots
        purchasedProductIDs = Set(snapshots.map(\.productID))
        isPremium = !snapshots.isEmpty
        hasResolvedEntitlements = !needsLifetimeRecovery
        if let id = awaitingProductID, purchasedProductIDs.contains(id) {
            awaitingProductID = nil
            purchaseOutcome = .unlocked
        } else if awaitingProductID == StoreKitService.lifetimeID, let message = ownershipKey {
            awaitingProductID = nil
            transactionErrorKey = message
            purchaseOutcome = .failed
        }
        entitlementRefresh = nil
        isRefreshingEntitlements = false
        scheduleRecoveryIfNeeded()
        if ownsLifetime {
            if transactionErrorKey == .proRestoreUnresolved || transactionErrorKey == .proRestoreFailed
                || transactionErrorKey == .proMissing {
                transactionErrorKey = nil
            }
            AccountDiagnostics.record("lifetime-verified")
            switch snapshots.first(where: { $0.productID == StoreKitService.lifetimeID })?.environment {
            case .sandbox: AccountDiagnostics.record("lifetime-sandbox")
            case .xcode: AccountDiagnostics.record("lifetime-xcode")
            case .production: AccountDiagnostics.record("lifetime-production")
            default: break
            }
        }
        else if revoked { AccountDiagnostics.record("lifetime-revoked") }
        else if ownershipKey != nil { AccountDiagnostics.record("owner-mismatch") }
        else if loaded.lifetimeUnverified { AccountDiagnostics.record("unverified") }
        else if historicalOwner { AccountDiagnostics.record("history-only") }
        else { AccountDiagnostics.record("no-current-lifetime") }
        if ownsLifetime {
            Self.log.info("Lifetime verified for current account. Pending delivery: \(!loaded.unfinished.isEmpty, privacy: .public)")
        }
        for transaction in loaded.unfinished where deliveries[transaction.id] == nil {
            deliveries[transaction.id] = Task { [weak self] in
                guard let self else { return }
                defer { self.deliveries[transaction.id] = nil }
                await self.finishIfDelivered(transaction, session: revision)
            }
        }
        for tx in loaded.unfinished { await deliveries[tx.id]?.value }
    }

    /// Every path (purchase, updates and interrupted delivery) uses this same
    /// gate. A different active product or a previous account is not delivery.
    private func finishIfDelivered(_ transaction: StoreKit.Transaction, session: Int) async {
        guard session == sessionRevision, let userID = authenticatedUserID, isPremium,
              transaction.revocationDate == nil, !revokedIDs.contains(transaction.id),
              transaction.appAccountToken == StoreKitService.accountToken(for: userID),
              entitlementSnapshots.contains(where: {
                  $0.transactionID == transaction.id && $0.appAccountToken == transaction.appAccountToken &&
                  $0.productID == StoreKitService.canonicalProductID(transaction.productID)
              }) else { return }
        await finishOperation(transaction)
        AccountDiagnostics.record("transaction-finished")
    }

    // MARK: - Purchase

    func canPurchase(productID: String) -> Bool {
        !isTransacting && eligibleToPurchase(productID)
    }

    private func eligibleToPurchase(_ productID: String) -> Bool {
        guard !needsLifetimeRecovery, productID == StoreKitService.lifetimeID,
              ownershipKey == nil, awaitingProductID == nil else { return false }
        return !isPremium || (productID == StoreKitService.lifetimeID &&
            !purchasedProductIDs.contains(StoreKitService.lifetimeID))
    }

    /// Only an Ask to Buy request may be acknowledged as declined/cancelled.
    /// A completed purchase awaiting entitlement refresh must never invite another payment.
    func resetWaitingPurchaseAfterCancellation() {
        guard !isTransacting, purchaseOutcome == .pending else { return }
        awaitingProductID = nil
        purchaseOutcome = nil
    }

    @discardableResult
    func purchase(_ product: Product) async -> Bool {
        await purchaseResult(product) == .unlocked
    }

    func purchaseResult(_ product: Product) async -> PurchaseOutcome {
        guard !isTransacting else { return .busy }
        guard let userID = authenticatedUserID else {
            transactionErrorKey = .proLoginPurchase
            return .failed
        }
        let revision = sessionRevision
        // A previous empty read must never be the sole reason to open a payment sheet.
        isTransacting = true
        defer { isTransacting = false }
        await checkEntitlements(verifyLifetime: true)
        guard revision == sessionRevision else { return .sessionChanged }
        if product.id == StoreKitService.lifetimeID, purchasedProductIDs.contains(product.id) {
            purchaseOutcome = .unlocked
            transactionErrorKey = nil
            return .unlocked
        }
        if needsLifetimeRecovery { return .confirming }
        guard eligibleToPurchase(product.id) else {
            transactionErrorKey = ownershipKey ?? .proCannotBuy
            return .failed
        }
        transactionErrorKey = nil
        let result: PurchaseOutcome
        do {
            let token = StoreKitService.accountToken(for: userID)
            AccountDiagnostics.record("purchase-requested")
            let purchase = try await purchaseOperation(product, token)
            AccountDiagnostics.record("purchase-returned")
            if let purchase, purchase.productID == product.id, purchase.revocationDate == nil,
               purchase.appAccountToken == token, !revokedIDs.contains(purchase.id),
               !entitlementSnapshots.contains(where: { $0.transactionID == purchase.id }) {
                // Guard against another payment while currentEntitlements catches up.
                recoveryDefaults?.set(true, forKey: Self.deliveryKey(token))
            }
            guard revision == sessionRevision else { return .sessionChanged }
            await checkEntitlements(verifyLifetime: true)
            guard revision == sessionRevision else { return .sessionChanged }
            if let message = ownershipKey {
                transactionErrorKey = message
                result = .failed
            } else {
                result = purchasedProductIDs.contains(product.id) ? .unlocked : .confirming
            }
        } catch is CancellationError, StoreKitError.userCancelled {
            AccountDiagnostics.record("purchase-cancelled")
            result = .cancelled
        } catch StoreError.purchasePending {
            AccountDiagnostics.record("purchase-pending")
            result = .pending
        } catch {
            AccountDiagnostics.purchaseFailure(error)
            guard revision == sessionRevision else { return .sessionChanged }
            // A transaction update can arrive independently of the sheet's result.
            // Reconcile once, without starting a second payment or requesting sync.
            await checkEntitlements(verifyLifetime: true)
            guard revision == sessionRevision else { return .sessionChanged }
            if purchasedProductIDs.contains(product.id) {
                transactionErrorKey = nil
                result = .unlocked
            } else if (error as? StoreError) == .failedVerification {
                needsLifetimeRecovery = true
                hasResolvedEntitlements = false
                transactionErrorKey = .proVerification
                result = .failed
            } else {
                transactionErrorKey = ownershipKey ?? PurchaseFailure.notice(for: error)
                result = .failed
            }
        }
        guard revision == sessionRevision else { return .sessionChanged }
        purchaseOutcome = result
        if result == .pending || result == .confirming { awaitingProductID = product.id }
        return result
    }

    // MARK: - Restore

    enum RestoreOutcome: Equatable {
        case restored, cancelled, busy, sessionChanged, failed(CueLanguage.Key)

        var noticeKey: CueLanguage.Key? {
            switch self {
            case .restored: return .proRestored
            case .cancelled, .busy: return nil
            case .sessionChanged: return .proSwitched
            case .failed(let key): return key
            }
        }
    }

    func restorePurchases() async -> Bool {
        await restoreResult() == .restored
    }

    func restoreResult() async -> RestoreOutcome {
        guard !isTransacting else { return .busy }
        guard allowsPremiumSession else {
            transactionErrorKey = .proLoginRestore
            return .failed(.proLoginRestore)
        }
        let revision = sessionRevision
        isTransacting = true
        transactionErrorKey = nil
        resetRetry()
        syncingPurchases = true
        defer {
            syncingPurchases = false
            isTransacting = false
            scheduleRecoveryIfNeeded()
        }
        let failure: CueLanguage.Key
        do {
            let evidence = lifetimeEvidenceRevision
            let startedOnline = online
            AccountDiagnostics.record("restore-sync-start")
            try await restoreOperation()
            AccountDiagnostics.record("restore-sync-completed")
            let firstRead = entitlementRequestRevision + 1
            guard revision == sessionRevision else { return .sessionChanged }
            await checkEntitlements(verifyLifetime: true)
            guard revision == sessionRevision else { return .sessionChanged }
            // A completed sync and a visible entitlement need not arrive together.
            // Re-read StoreKit without prompting the user for credentials again.
            if needsLifetimeRecovery {
                try await Task.sleep(for: .seconds(1))
                guard revision == sessionRevision else { return .sessionChanged }
                if needsLifetimeRecovery {
                    let nextRead = entitlementRequestRevision + 1
                    await checkEntitlements(verifyLifetime: true, includeHistory: true)
                    guard revision == sessionRevision else { return .sessionChanged }
                    try Task.checkCancellation()
                    if startedOnline, online, nextRead == firstRead + 1, nextRead == entitlementRequestRevision,
                       evidence == lifetimeEvidenceRevision {
                        retireStaleLifetimeHint()
                    }
                }
            }
            if isPremium && !needsLifetimeRecovery { return .restored }
            failure = ownershipKey ?? (needsLifetimeRecovery ? .proRestoreUnresolved : .proMissing)
        } catch is CancellationError, StoreKitError.userCancelled {
            AccountDiagnostics.record("restore-sync-cancelled")
            return .cancelled
        } catch {
            guard revision == sessionRevision else { return .sessionChanged }
            let network: URLError?
            switch error {
            case StoreKitError.networkError(let cause): network = cause
            case StoreKitError.systemError(let cause): network = cause as? URLError
            default: network = error as? URLError
            }
            if let network {
                AccountDiagnostics.record("restore-sync-network-error")
                switch network.code {
                case .notConnectedToInternet: failure = .accountOffline
                case .timedOut: failure = .accountTimeout
                default: failure = .accountConnectionFailed
                }
            } else {
                AccountDiagnostics.record("restore-sync-error")
                failure = .proRestoreFailed
            }
            Self.log.error("StoreKit sync failed, code=\(String((error as NSError).code), privacy: .public)")
        }
        transactionErrorKey = failure
        return .failed(failure)
    }

    // Only an explicit successful sync and two clean reads can retire a
    // local hint. A verified payment awaiting delivery is independently protected.
    private func retireStaleLifetimeHint() {
        guard needsLifetimeRecovery, lifetimeLookup != nil, historyLookup != nil,
              awaitingProductID == nil, ownershipKey == nil, let userID = authenticatedUserID,
              let recoveryDefaults else { return }
        let token = StoreKitService.accountToken(for: userID)
        guard recoveryDefaults.string(forKey: Self.recoveryKey) == token.uuidString,
              !recoveryDefaults.bool(forKey: Self.deliveryKey(token)) else { return }
        recoveryDefaults.removeObject(forKey: Self.recoveryKey)
        needsLifetimeRecovery = false
        hasResolvedEntitlements = true
        AccountDiagnostics.record("restore-empty-local-hint-retired")
    }

    // MARK: - Transaction Listener

    private func receiveUpdate(_ update: VerificationResult<StoreKit.Transaction>) async {
        if StoreKitService.canonicalProductID(update.unsafePayloadValue.productID) == StoreKitService.lifetimeID {
            lifetimeEvidenceRevision += 1
        }
        if case .verified(let transaction) = update {
            if transaction.revocationDate != nil {
                revokedIDs.insert(transaction.id)
                if entitlementSnapshots.contains(where: { $0.transactionID == transaction.id }) {
                    entitlementSnapshots.removeAll { $0.transactionID == transaction.id }
                    purchasedProductIDs = Set(entitlementSnapshots.map(\.productID))
                    isPremium = !entitlementSnapshots.isEmpty
                }
                if StoreKitService.canonicalProductID(transaction.productID) == StoreKitService.lifetimeID,
                   let owner = transaction.appAccountToken, let userID = authenticatedUserID,
                   StoreKitService.accountToken(for: userID) == owner, let recoveryDefaults {
                    Self.forgetRecoveryHint(for: userID, defaults: recoveryDefaults)
                }
            } else {
                revokedIDs.remove(transaction.id)
            }
        }
        await checkEntitlements(verifyLifetime: true)
    }

    private func listenForTransactions() -> Task<Void, Error> {
        Task.detached { [weak self] in
            for await result in Transaction.updates {
                guard StoreKitService.allProductIDs.contains(result.unsafePayloadValue.productID) else { continue }
                await self?.receiveUpdate(result)
            }
        }
    }
}

enum PurchaseFailure {
    static func notice(for error: Error) -> CueLanguage.Key {
        switch error {
        case Product.PurchaseError.purchaseNotAllowed: return .proPurchaseRestricted
        case Product.PurchaseError.productUnavailable, StoreKitError.notAvailableInStorefront:
            return .proPurchaseUnavailable
        default: break
        }
        if causes(error).contains(where: { $0 is URLError }) { return .proPurchaseNetwork }
        return .proFailed
    }

    private static func causes(_ error: Error) -> [Error] {
        var chain = [error]
        while chain.count < 5, let last = chain.last {
            switch last {
            case StoreKitError.systemError(let cause): chain.append(cause)
            case StoreKitError.networkError(let cause): chain.append(cause)
            default:
                guard let cause = (last as NSError).userInfo[NSUnderlyingErrorKey] as? Error else { return chain }
                chain.append(cause)
            }
        }
        return chain
    }

    #if DEBUG
    // Never serialize localized descriptions, arbitrary domains, or userInfo.
    static func diagnostic(_ error: Error) -> String {
        causes(error).map { cause in
            switch cause {
            case StoreKitError.systemError: return "system"
            case StoreKitError.networkError: return "network"
            case StoreKitError.unknown: return "unknown"
            case StoreKitError.notAvailableInStorefront: return "storefront"
            case Product.PurchaseError.purchaseNotAllowed: return "restricted"
            case Product.PurchaseError.productUnavailable: return "unavailable"
            case StoreError.failedVerification: return "verification"
            default: break
            }
            let ns = cause as NSError
            if cause is Product.PurchaseError { return "product-\(ns.code)" }
            if cause is StoreKitError { return "store-\(ns.code)" }
            switch ns.domain {
            case "ASDErrorDomain", "AMSErrorDomain", "SKErrorDomain", "AppStoreDaemonErrorDomain",
                 NSURLErrorDomain, NSCocoaErrorDomain:
                var code = "\(ns.domain)-\(ns.code)"
                for key in ["AMSServerErrorCode", "AMSStatusCode"] {
                    if let value = ns.userInfo[key] as? Int, (-999999...999999).contains(value) {
                        code += "-\(key)-\(value)"
                    }
                }
                return code
            default: return "other"
            }
        }.joined(separator: "/")
    }
    #endif
}

// Opt-in device verification. Only fixed stage names and allowlisted error codes.
@MainActor
enum AccountDiagnostics {
    #if DEBUG && os(iOS)
    private static var stages: [String] = []

    // App provenance is diagnostic only. A verified product transaction is
    // still required for Pro, even when the app transaction is available.
    static func recordAppEnvironment() {
        guard ProcessInfo.processInfo.arguments.contains("--account-diagnostics") else { return }
        Task {
            guard let result = try? await AppTransaction.shared, case .verified(let app) = result else {
                record("app-environment-unavailable")
                return
            }
            switch app.environment {
            case .sandbox: record("app-sandbox")
            case .xcode: record("app-xcode")
            case .production: record("app-production")
            default: record("app-environment-unknown")
            }
        }
    }
    #endif
    static func record(_ stage: StaticString) {
        #if DEBUG && os(iOS)
        append(String(describing: stage))
        #endif
    }

    static func purchaseFailure(_ error: Error) {
        #if DEBUG && os(iOS)
        append("purchase-error-" + PurchaseFailure.diagnostic(error))
        #endif
    }

    #if DEBUG && os(iOS)
    private static func append(_ stage: String) {
        guard ProcessInfo.processInfo.arguments.contains("--account-diagnostics"),
              let directory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return }
        stages.append("\(Int(ProcessInfo.processInfo.systemUptime)) \(stage)")
        if stages.count > 96 { stages.removeFirst() }
        do {
            try stages.joined(separator: "\n").write(to: directory.appendingPathComponent("account-stages.txt"),
                                                    atomically: true, encoding: .utf8)
        } catch {
            Logger(subsystem: "com.youbilliards.cuephys", category: "Auth").debug("Account diagnostic unavailable")
        }
    }
    #endif
}
