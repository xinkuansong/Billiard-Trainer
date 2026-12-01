import Foundation
import OSLog

/// A rejected active record is distinct from no prior practice. Selection is
/// read-only; the caller owns any explicit restart transaction.
struct PracticeRecoveryResult<Record> {
    private(set) var candidate: Record?
    private(set) var rejectedCandidate: Record?
    private(set) var unreadableCount = 0
    private(set) var incompatibleCount = 0
    private var candidateDate = Date.distantPast
    private var rejectedDate = Date.distantPast

    mutating func consider(_ record: Record, updatedAt: Date, compatible: Bool) {
        if compatible {
            if candidate == nil || updatedAt > candidateDate {
                candidate = record; candidateDate = updatedAt
            }
        } else {
            incompatibleCount += 1
            if rejectedCandidate == nil || updatedAt > rejectedDate {
                rejectedCandidate = record; rejectedDate = updatedAt
            }
        }
    }

    mutating func rejectUnreadable(id: UUID, error: Error) {
        unreadableCount += 1
        // Bound diagnostic output per scan. No owner or payload is logged.
        if unreadableCount <= 5 {
            let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.youbilliards.cuephys", category: "DataSync")
            logger.error("Practice recovery skipped record=\(id.uuidString, privacy: .private) error=\(String(describing: type(of: error)), privacy: .public)")
        }
    }
}

/// Keep technical failures in local diagnostics; never put NSError descriptions
/// or decoding payloads into a user-facing alert.
enum PracticeRecoveryDiagnostics {
    static func record(_ error: Error, stage: String) {
        var chain: [String] = []
        var current: NSError? = error as NSError
        for _ in 0..<4 {
            guard let item = current else { break }
            chain.append("\(item.domain):\(item.code)")
            current = item.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "com.youbilliards.cuephys", category: "DataSync")
        logger.error("Practice operation failed stage=\(stage, privacy: .public) errors=\(chain.joined(separator: "/"), privacy: .private)")
    }
}
