import Foundation

/// Pauses accumulate within a visit; only a real background/exit finishes a row.
struct ActiveVisitClock {
    struct Segment: Equatable { var start: Date; var seconds: TimeInterval }
    private(set) var start: Date?
    private var runningSince: Date?
    private var accumulated: TimeInterval = 0

    mutating func resume(at date: Date) {
        guard runningSince == nil else { return }
        if start == nil { start = date }
        runningSince = date
    }
    mutating func pause(at date: Date) {
        guard let runningSince else { return }
        accumulated += max(0, date.timeIntervalSince(runningSince))
        self.runningSince = nil
    }
    mutating func finish(at date: Date) -> Segment? {
        pause(at: date)
        guard let start else { return nil }
        let segment = Segment(start: start, seconds: accumulated)
        self = ActiveVisitClock()
        return segment
    }
}

/// Process-local elapsed time only. Persist the returned seconds, never this
/// clock's origin. Each checkpoint consumes its segment, including on retries.
struct PracticeActivityClock {
    private var runningSince: TimeInterval?

    mutating func checkpoint(at uptime: TimeInterval, running: Bool) -> TimeInterval {
        let elapsed = runningSince.map { max(0, uptime - $0) } ?? 0
        runningSince = running ? uptime : nil
        return elapsed
    }
}
