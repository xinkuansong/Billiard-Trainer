import XCTest
import SwiftData
@testable import CuePhys

@MainActor
final class SyncQueueManagerTests: XCTestCase {

    var container: ModelContainer!
    var context: ModelContext!

    override func setUp() {
        super.setUp()
        container = ModelContainerFactory.makeInMemoryContainer()
        context = container.mainContext
        SyncQueueManager.shared.configure(context: context)
    }

    override func tearDown() {
        container = nil
        context = nil
        super.tearDown()
    }

    func testQueueFailureDiagnosticsOmitResponseAndUserInfo() {
        let privateText = "原始错误 / private note"
        for status in [400, 401, 408, 429, 500] {
            let error = AppError.serverError(statusCode: status, message: privateText)
            XCTAssertEqual(SyncQueueManager.failureDiagnostic(error), "status=\(status)")
        }
        let transport = URLError(.timedOut, userInfo: [NSLocalizedDescriptionKey: privateText])
        XCTAssertEqual(SyncQueueManager.failureDiagnostic(transport), "urlError=\(URLError.timedOut.rawValue)")
        let other = NSError(domain: privateText, code: 42, userInfo: [NSLocalizedDescriptionKey: privateText])
        XCTAssertFalse(SyncQueueManager.failureDiagnostic(other).contains(privateText))
    }

    func test_pendingCount_initiallyZero() {
        let count = SyncQueueManager.shared.pendingCount()
        XCTAssertEqual(count, 0)
    }

    func test_enqueue_incrementsCount() async throws {
        SyncQueueManager.shared.enqueue(
            entityType: "TrainingSession", entityId: UUID(), operation: "create"
        )
        try await waitForPersistedItems(1)
        let count = SyncQueueManager.shared.pendingCount()
        XCTAssertEqual(count, 1)
    }

    func test_enqueue_multiple() async throws {
        SyncQueueManager.shared.enqueue(
            entityType: "TrainingSession", entityId: UUID(), operation: "create"
        )
        SyncQueueManager.shared.enqueue(
            entityType: "AngleTestResult", entityId: UUID(), operation: "create"
        )
        SyncQueueManager.shared.enqueue(
            entityType: "TrainingSession", entityId: UUID(), operation: "update"
        )
        try await waitForPersistedItems(3)
        let count = SyncQueueManager.shared.pendingCount()
        XCTAssertEqual(count, 3)
    }

    func test_enqueue_storesCorrectData() async throws {
        let entityId = UUID()
        SyncQueueManager.shared.enqueue(
            entityType: "TrainingSession", entityId: entityId, operation: "create"
        )

        try await waitForPersistedItems(1)
        let descriptor = FetchDescriptor<SyncPendingItem>()
        let items = try context.fetch(descriptor)
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.entityType, "TrainingSession")
        XCTAssertEqual(items.first?.entityId, entityId)
        XCTAssertEqual(items.first?.operation, "create")
    }

    // enqueue obtains a write permit asynchronously; assertions concern committed
    // work, not whether MainActor happened to schedule that task immediately.
    private func waitForPersistedItems(_ expected: Int) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(2))
        while ContinuousClock.now < deadline {
            let reader = ModelContext(container)
            if try reader.fetchCount(FetchDescriptor<SyncPendingItem>()) == expected { return }
            await Task.yield()
        }
        XCTFail("Upload intents did not become durable before the deadline")
    }

}
