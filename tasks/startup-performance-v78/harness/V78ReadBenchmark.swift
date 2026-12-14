// Isolated benchmark. A new app process performs one uncached API read per consumer.
// This measures read APIs, not launch-to-interactive or physical storage coldness.
import Foundation
import SwiftData

enum V78ReadBenchmark {
    @MainActor static func run(_ container: ModelContainer) async throws {
        let root = TabPerformanceFixture.root
        let calendar = TabPerformanceFixture.calendar, now = TabPerformanceFixture.baseDate
        let owner = TabPerformanceFixture.owner
        let expected = try JSONDecoder().decode(TabPerformanceFixture.Expected.self,
            from: Data(contentsOf: root.appendingPathComponent("expected.json")))
        let worker = await TrainingReadStore.make(container: container)
        let lease = TrainingReadLease(ownerKey: owner)
        let step = try await worker.step(lease: lease)
        try V78MixedReadAudit.require(step.complete && step.decoded == 0 && step.published == 0,
                                     "benchmarkRequiresReadyFrozenStore")
        let generation = TrainingReadCommit.generation(in: container)
        let scope = TrainingReadScope(ownerKey: owner, now: now, calendar: calendar, contentVersion: "v78-frozen-fixture")
        let drills = await DrillContentService.shared.loadFallbackDrills()
        let mapping = Dictionary(uniqueKeysWithValues: drills.map { ($0.id, $0.category) })
        var times: [String: Double] = [:], counters: [String: Any] = [:]
        let memoryBefore = V78QueryProbe.memory
        let month = calendar.dateInterval(of: .month, for: now)!
        V78QueryProbe.reset()
        var start = ProcessInfo.processInfo.systemUptime
        let monthly = try await TrainingAnalyticsRead.monthly(store: worker, lease: lease, generation: generation,
            scope: scope, interval: month)
        times["monthly"] = (ProcessInfo.processInfo.systemUptime - start) * 1000
        counters["monthly"] = V78QueryProbe.snapshot
        try V78MixedReadAudit.require(monthly.isComplete && monthly.value.activityDays == expected.monthlyOffsets.count
            && monthly.value.durationMinutes == expected.monthlyMinutes, "benchmarkMonthlyOracle")
        V78QueryProbe.reset(); start = ProcessInfo.processInfo.systemUptime
        let history = try await TrainingHistoryRead.month(store: worker, lease: lease, generation: generation,
            scope: scope, range: month, mapping: mapping)
        times["historyMonth"] = (ProcessInfo.processInfo.systemUptime - start) * 1000
        counters["historyMonth"] = V78QueryProbe.snapshot
        try V78MixedReadAudit.require(Set(history.days.keys) == Set(expected.historyDays.filter {
            $0 >= month.start && $0 < month.end
        }), "benchmarkHistoryOracle")
        let today = calendar.startOfDay(for: now)
        for range in [TrainingStatisticsRange.week, .month, .year] {
            let component: Calendar.Component = range == .week ? .day : range == .month ? .month : .year
            let current = calendar.date(byAdding: component, value: range == .week ? -6 : -1, to: today)!
            let prior = calendar.date(byAdding: component, value: range == .week ? -13 : -2, to: today)!
            V78QueryProbe.reset(); start = ProcessInfo.processInfo.systemUptime
            _ = try await TrainingAnalyticsRead.statistics(store: worker, lease: lease, generation: generation,
                scope: scope, start: current, previousStart: prior, range: range, mapping: mapping)
            times["statistics-" + range.rawValue] = (ProcessInfo.processInfo.systemUptime - start) * 1000
            counters["statistics-" + range.rawValue] = V78QueryProbe.snapshot
        }
        if ProcessInfo.processInfo.environment["V78_PROFILE_YEAR"] == "1" {
            // Dedicated sampling window. Not part of the ten-process timing gate.
            print("V78 YEAR PROFILE START")
            let begin = ProcessInfo.processInfo.systemUptime
            var iterations = 0
            repeat {
                let reader = await TrainingReadStore.make(container: container)
                _ = try await TrainingAnalyticsRead.statistics(store: reader, lease: lease, generation: generation,
                    scope: scope, start: calendar.date(byAdding: .year, value: -1, to: today)!,
                    previousStart: calendar.date(byAdding: .year, value: -2, to: today)!, range: .year, mapping: mapping)
                iterations += 1
            } while ProcessInfo.processInfo.systemUptime - begin < 30
            print("V78 YEAR PROFILE END", iterations)
        }
        let report: [String: Any] = ["milliseconds": times, "queryAPI": counters, "count": TabPerformanceFixture.count,
            "memoryBefore": memoryBefore, "memoryAfter": V78QueryProbe.memory, "passed": true,
            "scope": "one process, uncached consumer APIs in fixed order; OS cache uncontrolled; not production startup or touch latency"]
        try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
            .write(to: root.appendingPathComponent("v78-benchmark-" + UUID().uuidString + ".json"), options: .atomic)
    }
}
