import XCTest
import SwiftData
@testable import CuePhys

final class TrainingQuotaLedgerTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suite: String!
    override func setUp() {
        suite = "TrainingQuotaTests." + UUID().uuidString
        defaults = UserDefaults(suiteName: suite)!
    }
    override func tearDown() { defaults.removePersistentDomain(forName: suite) }
    private func ledger(_ namespace: String = "accuracy2D", date: @escaping () -> Date = { Date(timeIntervalSince1970: 1_800_000_000) }) -> TrainingQuotaLedger {
        TrainingQuotaLedger(namespace: namespace, defaults: defaults, now: date,
            calendar: { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(secondsFromGMT: 0)!; return c })
    }
    func testCurrentDefaultPathPersistsAcrossInstancesWithoutTouchingOtherNamespaces() throws {
        let namespace = "rename-test-" + UUID().uuidString
        let date = Date()
        let productionURL = try XCTUnwrap(FileManager.default.urls(for: .applicationSupportDirectory,
            in: .userDomainMask).first).appendingPathComponent("CuePhys/TrainingQuota/\(namespace).json")
        var url = productionURL
        defer { try? FileManager.default.removeItem(at: url) }
        func store() -> TrainingQuotaLedger {
            .init(namespace: namespace, defaults: .standard, now: { date }, calendar: { .current })
        }
        XCTAssertEqual(try store().used(), 0)
        let receipt = TrainingConsumptionReceipt(questionID: UUID(), acceptedAt: date, charged: true)
        try store().accept(receipt)
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-v50.inMemoryStore") || args.contains("-w7.forceDailyLimit") || args.contains("-w7.forceDailyLimitNear") || args.contains(where: { $0.hasPrefix("-trainingQuota.testNamespace=") }) {
            let isolated = FileManager.default.temporaryDirectory.appendingPathComponent("TrainingQuotaTests")
            let enumerator = try XCTUnwrap(FileManager.default.enumerator(at: isolated, includingPropertiesForKeys: nil))
            let matches = enumerator.compactMap { $0 as? URL }.filter { $0.lastPathComponent == namespace + ".json" }
            XCTAssertEqual(matches.count, 1, "One actual namespace file across reconstructed instances")
            url = try XCTUnwrap(matches.first)
            XCTAssertFalse(FileManager.default.fileExists(atPath: productionURL.path), "The test mode must not touch the ordinary quota archive")
        }
        #endif
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        try store().accept(receipt)
        XCTAssertEqual(try store().used(), 1)
        try Data("invalid archive".utf8).write(to: url, options: .atomic)
        XCTAssertThrowsError(try store().used())
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "invalid archive")
    }
    @MainActor
    func testCurrentSwiftDataStoreReopensWithoutRecreatingRecords() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cuephys-current-store-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("current.store")
        let id = UUID()
        do {
            let container = try ModelContainerFactory.makeContainer(at: url)
            let record = TrainingSession()
            record.id = id
            record.note = "current-store-reopen"
            container.mainContext.insert(record)
            try container.mainContext.save()
        }
        let reopened = try ModelContainerFactory.makeContainer(at: url)
        let records = try reopened.mainContext.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(records.map(\.id), [id])
        XCTAssertEqual(records.first?.note, "current-store-reopen")
    }
    func testNewDailyLimitsPersistRepeatAndRollOverIndependently() throws {
        var date = Date(timeIntervalSince1970: 1_800_000_000)
        let calendar: () -> Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(secondsFromGMT: 0)!; return c }
        for project in TrainingProject.allCases {
            let limit = project.freeDailyLimit
            func make() -> AngleUsageLimiter {
                AngleUsageLimiter(defaults: defaults, now: { date }, calendar: calendar,
                                  namespace: "quota-v3-" + project.rawValue, limit: limit)
            }
            let usage = make()
            XCTAssertEqual(usage.remainingToday, project == .multiBall ? 1 : 5)
            for number in 1...limit {
                let id = UUID()
                XCTAssertTrue(usage.reserve(questionID: id))
                let receipt = TrainingConsumptionReceipt(questionID: id, acceptedAt: date, charged: true)
                XCTAssertTrue(usage.reconcile(receipt)); XCTAssertTrue(usage.reconcile(receipt))
                XCTAssertEqual(usage.questionsUsedToday, number)
                XCTAssertTrue(usage.reserve(questionID: id), "Already accepted question remains reviewable")
            }
            XCTAssertFalse(usage.reserve(questionID: UUID()))
            XCTAssertEqual(make().remainingToday, 0)
            usage.isPremium = true
            XCTAssertTrue(usage.reserve(questionID: UUID()))
            XCTAssertTrue(usage.reconcile(.init(questionID: UUID(), acceptedAt: date, charged: false)))
            usage.isPremium = false
            XCTAssertTrue(usage.isLimitReached); XCTAssertEqual(usage.questionsUsedToday, limit)
            // Old days may have more answers than the newly configured allowance.
            XCTAssertTrue(usage.reconcile(.init(questionID: UUID(), acceptedAt: date, charged: true)))
            XCTAssertEqual(make().questionsUsedToday, limit + 1); XCTAssertEqual(make().remainingToday, 0)
            date += 86400; usage.refreshDay()
            XCTAssertEqual(usage.remainingToday, limit)
        }
    }

    func testLastSlotIsSharedAcrossInstancesAndCancellationReleasesIt() throws {
        let a = ledger(), b = ledger(), q = UUID(), other = UUID()
        XCTAssertTrue(try a.reserve(q, limit: 1, premium: false))
        XCTAssertFalse(try b.reserve(other, limit: 1, premium: false))
        XCTAssertEqual(try b.used(), 0, "Reservations are not completed questions")
        try a.release(q)
        XCTAssertTrue(try b.reserve(other, limit: 1, premium: false))
    }
    func testReplacingUnansweredQuestionTransfersLastReservation() throws {
        let value = ledger(), old = UUID(), next = UUID(), other = UUID()
        XCTAssertTrue(try value.reserve(old, limit: 1, premium: false))
        XCTAssertTrue(try value.reserve(next, limit: 1, premium: false, replacing: old))
        XCTAssertFalse(try value.reserve(other, limit: 1, premium: false))
        try value.release(next)
        XCTAssertTrue(try value.reserve(old, limit: 1, premium: false))
        XCTAssertEqual(try value.used(), 0)
    }
    func testReceiptSurvivesRecreationAndCannotCountTwice() throws {
        let q = UUID(), date = Date(timeIntervalSince1970: 1_800_000_000)
        let receipt = TrainingConsumptionReceipt(questionID: q, acceptedAt: date, charged: true)
        try ledger().accept(receipt); try ledger().accept(receipt)
        XCTAssertEqual(try ledger().used(), 1)
        XCTAssertEqual(try ledger("scene2D").used(), 0)
    }
    func testPremiumReceiptDoesNotConsumeOrEraseFreeUse() throws {
        let date = Date(timeIntervalSince1970: 1_800_000_000), value = ledger()
        try value.accept(.init(questionID: UUID(), acceptedAt: date, charged: true))
        let pro = TrainingConsumptionReceipt(questionID: UUID(), acceptedAt: date, charged: false)
        try value.accept(pro); try ledger().accept(pro)
        XCTAssertEqual(try ledger().used(), 1)
    }
    func testMidnightRecoveryKeepsOriginalConsumptionDay() throws {
        var date = Date(timeIntervalSince1970: 1_800_000_000)
        let value = ledger(date: { date })
        let receipt = TrainingConsumptionReceipt(questionID: UUID(), acceptedAt: date, charged: true)
        try value.accept(receipt); date += 86400; try value.accept(receipt)
        XCTAssertEqual(try value.used(), 0)
        try value.accept(.init(questionID: UUID(), acceptedAt: date, charged: true))
        XCTAssertEqual(try value.used(), 1)
    }
    func testLegacyCountAndIDsAreUnionAndOverLimitIsPreserved() throws {
        let date = Date(timeIntervalSince1970: 1_800_000_000)
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(secondsFromGMT: 0); f.dateFormat = "yyyy-MM-dd"
        let day = f.string(from: date), id = UUID()
        defaults.set(day, forKey: "sceneTraining.usage.accuracy2D.day")
        defaults.set(18, forKey: "sceneTraining.usage.accuracy2D.count")
        defaults.set(["day": day, "ids": [id.uuidString]], forKey: "sceneTraining.usage.accuracy2D.ledger")
        let value = ledger()
        XCTAssertEqual(try value.used(), 18)
        XCTAssertFalse(try value.reserve(UUID(), limit: 15, premium: false))
        try value.accept(.init(questionID: id, acceptedAt: date, charged: true))
        XCTAssertEqual(try value.used(), 18)
        XCTAssertEqual(defaults.integer(forKey: "sceneTraining.usage.accuracy2D.count"), 18)
    }
    func testAtomicFileRecoveryAndCorruptionFailClosed() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("quota.json"), date = Date()
        func store() -> TrainingQuotaLedger {
            .init(namespace: "accuracy2D", defaults: defaults, now: { date }, calendar: { .current }, fileURL: url)
        }
        let receipt = TrainingConsumptionReceipt(questionID: UUID(), acceptedAt: date, charged: true)
        try store().accept(receipt); try store().accept(receipt)
        XCTAssertEqual(try store().used(), 1)
        try Data("broken".utf8).write(to: url, options: .atomic)
        XCTAssertThrowsError(try store().reserve(UUID(), limit: 15, premium: false))
        XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "broken")
    }
    func testMixedObservationAndSubmissionRemainFrozen() throws {
        let q = UUID(); var value = TrainingPresentation(is3D: false)
        value.observe(.twoD, questionID: q); value.current = .threeD
        value.observe(.threeD, questionID: q); value.accept(questionID: q, at: Date(), premium: false)
        value.current = .twoD; value.accept(questionID: q, at: Date(), premium: true)
        let restored = try JSONDecoder().decode(TrainingPresentation.self, from: JSONEncoder().encode(value))
        XCTAssertEqual(restored.label(for: q), "2D+3D")
        XCTAssertEqual(restored.submitted[q], .threeD)
        XCTAssertEqual(restored.receipts[q]?.charged, true)
    }
}
