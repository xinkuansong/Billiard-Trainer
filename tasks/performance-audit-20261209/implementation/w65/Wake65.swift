import Foundation

// Only pending, unclaimed display-link notifications can share a delivery.
// A nil group is a barrier (first active draw, idle change, explicit wake).
final class Wake65<Key: Equatable, Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var waiting: [(Key?, Value)] = []
    private var scheduled = false
    private var folded = 0
    private var peak = 0

    func offer(_ value: Value, group: Key?) -> Bool {
        lock.withLock {
            if let group, waiting.last?.0 == group {
                waiting[waiting.count - 1].1 = value
                folded += 1
            } else {
                waiting.append((group, value))
                peak = max(peak, waiting.count)
            }
            if scheduled { return false }
            scheduled = true
            return true
        }
    }

    func claim() -> Value {
        lock.withLock {
            precondition(scheduled && !waiting.isEmpty)
            return waiting.removeFirst().1
        }
    }

    // Called exactly once after draw or cancellation, never while parked.
    func finish() -> Bool {
        lock.withLock {
            precondition(scheduled)
            scheduled = !waiting.isEmpty
            return scheduled
        }
    }

    func counters() -> [String:Int] {
        lock.withLock {
            ["pending":waiting.count, "scheduled":scheduled ? 1:0, "folded":folded, "peak":peak]
        }
    }
}
