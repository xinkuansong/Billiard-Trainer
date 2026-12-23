import StoreKit
import CryptoKit

struct StoreEntitlementSnapshot: Equatable, Sendable {
    let productID: String
    let expirationDate: Date?
    let revocationDate: Date?
    var appAccountToken: UUID? = nil
    var transactionID: UInt64? = nil
    var environment: AppStore.Environment? = nil
}

/// Only StoreKit's verified current entitlements can grant access. A missing
/// transaction and an explicit refund require different recovery actions.
struct StoreEntitlementRead: Sendable {
    var records: [StoreEntitlementSnapshot] = []
    var lifetimeUnverified = false
    var revokedOwners: Set<UUID> = []
    // History and interrupted deliveries may prevent a second purchase. Neither grants access.
    var lifetimeHistory: Set<UUID?> = []
    var unfinished: [Transaction] = []

    var includesLifetime: Bool {
        records.contains { $0.productID == StoreKitService.lifetimeID && $0.revocationDate == nil }
    }

    mutating func consume(_ result: VerificationResult<Transaction>) {
        let transaction = result.unsafePayloadValue
        let id = StoreKitService.canonicalProductID(transaction.productID)
        guard StoreKitService.allProductIDs.contains(id) else { return }
        guard case .verified(let tx) = result else {
            if id == StoreKitService.lifetimeID { lifetimeUnverified = true }
            return
        }
        if id == StoreKitService.lifetimeID {
            guard tx.productType == .nonConsumable else { lifetimeUnverified = true; return }
            if tx.revocationDate != nil, let owner = tx.appAccountToken { revokedOwners.insert(owner) }
        }
        guard tx.revocationDate == nil else { return }
        records.append(.init(productID: id, expirationDate: tx.expirationDate,
                             revocationDate: nil, appAccountToken: tx.appAccountToken, transactionID: tx.id,
                             environment: tx.environment))
    }

    mutating func inspectHistory(_ result: VerificationResult<Transaction>) {
        guard StoreKitService.canonicalProductID(result.unsafePayloadValue.productID) == StoreKitService.lifetimeID else { return }
        guard case .verified(let tx) = result, tx.productType == .nonConsumable else {
            lifetimeUnverified = true
            return
        }
        if tx.revocationDate == nil {
            lifetimeHistory.insert(tx.appAccountToken)
        } else if let owner = tx.appAccountToken {
            revokedOwners.insert(owner)
        }
    }

    mutating func merge(_ other: Self) {
        records += other.records
        revokedOwners.formUnion(other.revokedOwners)
        lifetimeHistory.formUnion(other.lifetimeHistory)
        lifetimeUnverified = lifetimeUnverified || other.lifetimeUnverified
        unfinished += other.unfinished
    }
}

/// Shared authorization rules. Snapshots must come from verified current entitlements,
/// never from transaction history or a persisted premium Boolean.
enum ProAccessPolicy {
    enum Decision: Equatable {
        case allowed
        case requiresLogin
        case checkingEntitlements
        case requiresPro
    }

    static func decision(requiresPremium: Bool, hasSession: Bool,
                         isPremium: Bool, hasResolvedEntitlements: Bool) -> Decision {
        if !requiresPremium { return .allowed }
        guard hasSession else { return .requiresLogin }
        if isPremium { return .allowed }
        return hasResolvedEntitlements ? .requiresPro : .checkingEntitlements
    }

    static func currentProEntitlements(in snapshots: [StoreEntitlementSnapshot]) -> [StoreEntitlementSnapshot] {
        // StoreKit's currentEntitlements includes eligible billing grace periods.
        // An expiration-date-only filter would incorrectly remove those rights.
        snapshots.filter {
            StoreKitService.allProductIDs.contains($0.productID) && $0.revocationDate == nil
        }
    }
}

enum StoreError: LocalizedError {
    case failedVerification
    case purchasePending
    case unknown

    var errorDescription: String? {
        switch self {
        case .failedVerification: return "购买验证失败，请稍后重试"
        case .purchasePending:    return "购买正在处理中，请稍候"
        case .unknown:            return "未知错误"
        }
    }
}

actor StoreKitService {

    static let shared = StoreKitService()
    private init() {}

    // Product identifiers follow the public CuePhys bundle namespace. The
    // legacy set remains readable so a rename cannot strand prior purchases.
    static let monthlyID  = "com.youbilliards.cuephys.premium.monthly"
    static let yearlyID   = "com.youbilliards.cuephys.premium.yearly"
    static let lifetimeID = "com.youbilliards.cuephys.premium.lifetime"

    static let legacyMonthlyID  = "com.xinkuan.qiuji.premium.monthly"
    static let legacyYearlyID   = "com.xinkuan.qiuji.premium.yearly"
    static let legacyLifetimeID = "com.xinkuan.qiuji.premium.lifetime"

    static let allProductIDs: Set<String> = [
        monthlyID, yearlyID, lifetimeID,
        legacyMonthlyID, legacyYearlyID, legacyLifetimeID
    ]

    static func canonicalProductID(_ productID: String) -> String {
        switch productID {
        case legacyMonthlyID: return monthlyID
        case legacyYearlyID: return yearlyID
        case legacyLifetimeID: return lifetimeID
        default: return productID
        }
    }

    // Stable for the lifetime of a CuePhys user, across providers and devices.
    // This namespace and byte layout are part of the persisted transaction format.
    static func accountToken(for userID: String) -> UUID {
        let digest = SHA256.hash(data: Data(("CuePhys/StoreKit/account/v1/" + userID).utf8))
        var bytes = Array(digest.prefix(16))
        bytes[6] = (bytes[6] & 0x0f) | 0x80
        bytes[8] = (bytes[8] & 0x3f) | 0x80
        return bytes.withUnsafeBytes { UUID(uuid: $0.loadUnaligned(as: uuid_t.self)) }
    }

    // MARK: - Product Loading

    func loadProducts() async throws -> [Product] {
        try await Product.products(for: [Self.lifetimeID])
    }

    // MARK: - Purchase

    func purchase(_ product: Product, accountToken: UUID) async throws -> Transaction {
        guard product.id == Self.lifetimeID, product.type == .nonConsumable else { throw StoreError.unknown }
        let result = try await product.purchase(options: [.appAccountToken(accountToken)])
        switch result {
        case .success(let verification):
            // Only the account-aware manager can attest that delivery completed.
            return try checkVerified(verification)
        case .userCancelled:
            throw CancellationError()
        case .pending:
            throw StoreError.purchasePending
        @unknown default:
            throw StoreError.unknown
        }
    }

    // MARK: - Restore

    func restorePurchases() async throws {
        try await AppStore.sync()
    }

    // MARK: - Entitlements

    func currentEntitlementProductIDs() async -> Set<String> {
        Set(await currentEntitlements().map(\.productID))
    }

    func currentEntitlements() async -> [StoreEntitlementSnapshot] {
        await readEntitlements().records
    }

    func readEntitlements() async -> StoreEntitlementRead {
        var read = StoreEntitlementRead()
        for await result in Transaction.currentEntitlements {
            read.consume(result)
        }
        return read
    }

    func readForDelivery() async -> StoreEntitlementRead {
        var read = await readEntitlements()
        // Updates may have arrived before authentication. Re-scan on login and
        // recovery, including after the previous process exited before finish().
        for await result in Transaction.unfinished {
            guard !Task.isCancelled else { break }
            read.inspectHistory(result)
            if case .verified(let tx) = result, Self.allProductIDs.contains(tx.productID),
               tx.revocationDate == nil {
                read.unfinished.append(tx)
            }
        }
        return read
    }

    /// Recheck both public product names without displaying an Apple sign-in prompt.
    func lookupLifetime() async -> StoreEntitlementRead {
        var read = StoreEntitlementRead()
        for id in [Self.lifetimeID, Self.legacyLifetimeID] {
            if #available(iOS 18.4, *) {
                for await result in Transaction.currentEntitlements(for: id) { read.consume(result) }
            } else if let result = await Transaction.currentEntitlement(for: id) {
                read.consume(result)
            }
            if !read.includesLifetime, let latest = await Transaction.latest(for: id) {
                read.inspectHistory(latest)
            }
        }
        return read
    }

    // Only used to rule out a stale local hint after an explicit sync. History
    // is never a substitute for verified current entitlements.
    func lifetimeHistory() async -> StoreEntitlementRead {
        var read = StoreEntitlementRead()
        for await result in Transaction.all {
            if Task.isCancelled { return .init(lifetimeUnverified: true) }
            // An old refund must not overrule a subsequent purchase. Current
            // revocations are handled by the latest transaction and updates.
            if case .verified(let tx) = result, tx.revocationDate != nil { continue }
            read.inspectHistory(result)
        }
        return read
    }

    // MARK: - Verification

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw StoreError.failedVerification
        case .verified(let safe):
            return safe
        }
    }
}
