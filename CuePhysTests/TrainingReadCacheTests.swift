import XCTest
@testable import CuePhys

private actor TrainingReadTestGate {
    private var continuations: [CheckedContinuation<Void, Never>] = []
    private var opened = false
    private(set) var calls = 0
    func wait() async {
        calls += 1
        guard !opened else { return }
        await withCheckedContinuation { continuations.append($0) }
    }
    func open() {
        opened = true
        let waiting = continuations
        continuations.removeAll()
        waiting.forEach { $0.resume() }
    }
}

final class TrainingReadCacheTests: XCTestCase {
    private typealias Cache = TrainingReadCache<String, Int>

    private func waitUntil(_ condition: () async -> Bool, file: StaticString = #filePath,
                           line: UInt = #line) async {
        for _ in 0..<20_000 {
            if await condition() { return }
            await Task.yield()
        }
        XCTFail("Async condition did not become true", file: file, line: line)
    }

    func testCoalescesSubscribersAndOneCancellationDoesNotCancelOthers() async throws {
        let cache = Cache()
        let gate = TrainingReadTestGate()
        let load: @Sendable () async throws -> Cache.Loaded = {
            await gate.wait()
            return .init(value: 42, cost: 8)
        }
        let first = Task { try await cache.value(for: "home", revision: 0, load: load) }
        let second = Task { try await cache.value(for: "home", revision: 0, load: load) }
        await waitUntil { await cache.statistics().subscribers == 2 }
        first.cancel()
        await waitUntil { await cache.statistics().subscribers == 1 }
        await gate.open()
        do { _ = try await first.value; XCTFail("Cancelled subscriber returned a value") }
        catch is CancellationError {} catch { XCTFail("Unexpected \(error)") }
        let value = try await second.value
        let calls = await gate.calls
        XCTAssertEqual(value, 42)
        XCTAssertEqual(calls, 1)
    }

    func testCommitInvalidatesSameCountEditAndDiscardsLateOldResult() async throws {
        let cache = Cache()
        let gate = TrainingReadTestGate()
        let old = Task { try await cache.value(for: "stats", revision: 0) {
            await gate.wait() // Deliberately ignores cancellation like a synchronous decoder.
            return .init(value: 20, cost: 8)
        } }
        await waitUntil { await gate.calls == 1 }
        let revision = await cache.invalidate()
        XCTAssertEqual(revision, 1)
        do { _ = try await old.value; XCTFail("Pre-edit result escaped invalidation") }
        catch Cache.Failure.staleRevision {} catch { XCTFail("Unexpected \(error)") }
        let fresh = Task { try await cache.value(for: "stats", revision: revision) {
            .init(value: 35, cost: 8)
        } }
        await waitUntil { await cache.statistics().requests == 1 }
        let held = await cache.statistics()
        XCTAssertEqual(held.workers, 1, "Cancelled decoder still occupies its slot")
        await gate.open()
        let value = try await fresh.value
        XCTAssertEqual(value, 35)
        let cached = try await cache.value(for: "stats", revision: revision) {
            XCTFail("Fresh result was not cached")
            return .init(value: -1, cost: 8)
        }
        XCTAssertEqual(cached, 35)
        do {
            _ = try await cache.value(for: "stats", revision: 0) { .init(value: 20, cost: 8) }
            XCTFail("Old revision accepted")
        } catch Cache.Failure.staleRevision {}
    }

    func testEntryAndByteBoundsOversizedValuesAndLeastRecentEviction() async throws {
        let cache = Cache(limits: .init(entries: 2, bytes: 16, workers: 1, requests: 2, subscribers: 4))
        for key in ["a", "b"] {
            _ = try await cache.value(for: key, revision: 0) { .init(value: 1, cost: 8) }
        }
        _ = try await cache.value(for: "a", revision: 0) { .init(value: -1, cost: 8) }
        _ = try await cache.value(for: "c", revision: 0) { .init(value: 3, cost: 8) }
        let a = try await cache.value(for: "a", revision: 0) { .init(value: -1, cost: 8) }
        let b = try await cache.value(for: "b", revision: 0) { .init(value: 2, cost: 8) }
        XCTAssertEqual(a, 1)
        XCTAssertEqual(b, 2)
        _ = try await cache.value(for: "large", revision: 0) { .init(value: 99, cost: 17) }
        let large = try await cache.value(for: "large", revision: 0) { .init(value: 100, cost: 17) }
        XCTAssertEqual(large, 100)
        let stats = await cache.statistics()
        XCTAssertLessThanOrEqual(stats.entries, 2)
        XCTAssertLessThanOrEqual(stats.bytes, 16)
    }

    func testLastSubscriberCancellationPreventsCachingAndQueueIsBounded() async throws {
        let cache = Cache(limits: .init(entries: 2, bytes: 16, workers: 1, requests: 1, subscribers: 2))
        let gate = TrainingReadTestGate()
        let work = Task { try await cache.value(for: "a", revision: 0) {
            await gate.wait()
            return .init(value: 1, cost: 8)
        } }
        await waitUntil { await gate.calls == 1 }
        do {
            _ = try await cache.value(for: "b", revision: 0) { .init(value: 2, cost: 8) }
            XCTFail("Queue overflow accepted")
        } catch Cache.Failure.capacityExceeded {}
        work.cancel()
        do { _ = try await work.value; XCTFail("Cancellation failed") } catch is CancellationError {}
        await gate.open()
        await waitUntil { await cache.statistics().workers == 0 }
        let stats = await cache.statistics()
        XCTAssertEqual(stats.entries, 0)
        XCTAssertEqual(stats.requests, 0)
        XCTAssertEqual(stats.subscribers, 0)
    }

    func testCoalescedCommitGenerationArrivesBeforeNotification() async throws {
        let cache = Cache()
        _ = try await cache.value(for: "month", revision: 0) { .init(value: 10, cost: 8) }
        let edited = try await cache.value(for: "month", revision: 7) { .init(value: 17, cost: 8) }
        XCTAssertEqual(edited, 17)
        let revision = await cache.invalidate(to: 6)
        XCTAssertEqual(revision, 7)
        let retained = try await cache.value(for: "month", revision: 7) {
            XCTFail("Late notification discarded a newer committed generation")
            return .init(value: -1, cost: 8)
        }
        XCTAssertEqual(retained, 17)
    }
    func testMemoryPressureCancelsFlightsWithoutAdvancingStoreGeneration() async throws {
        let cache = Cache()
        _ = try await cache.value(for: "month", revision: 3) { .init(value: 10, cost: 8) }
        let gate = TrainingReadTestGate()
        let old = Task { try await cache.value(for: "pending", revision: 3) {
            await gate.wait(); return .init(value: 1, cost: 8)
        } }
        await waitUntil { await gate.calls == 1 }
        await cache.removeAll()
        do { _ = try await old.value; XCTFail("Old subscriber survived memory pressure") }
        catch is CancellationError { }
        let held = await cache.statistics()
        XCTAssertEqual(held.revision, 3); XCTAssertEqual(held.entries, 0); XCTAssertEqual(held.workers, 1)
        await gate.open()
        await waitUntil { await cache.statistics().workers == 0 }
        let fresh = try await cache.value(for: "month", revision: 3) { .init(value: 20, cost: 8) }
        XCTAssertEqual(fresh, 20)
    }

}
