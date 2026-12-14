// Isolated read-only experiment. Not a production startup or UI latency test.
import XCTest
import SwiftData
import Darwin
@testable import CuePhys

@MainActor final class V78ReportingCacheBenchmarkTests: XCTestCase {
    func testRepeatedWindowReadCosts() async throws {
        let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("v78-r2-L3/working")
        let schema = ModelContainerFactory.currentSchema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: root.appendingPathComponent("default.store")))
        let context = ModelContext(container)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TrainingSession>()), 32_850)
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 27, hour: 12))!
        let owner = "account:v53-server-user", lease = TrainingReadLease(ownerKey: "account:v53-server-user")
        let generation = TrainingReadCommit.generation(in: container)
        let scope = TrainingReadScope(ownerKey: owner, now: now, calendar: calendar, contentVersion: "v78-frozen-fixture")
        let drills = await DrillContentService.shared.loadFallbackDrills()
        let mapping = Dictionary(uniqueKeysWithValues: drills.map { ($0.id, $0.category) })
        let today = calendar.startOfDay(for: now), month = calendar.dateInterval(of: .month, for: now)!
        let memoryBefore = V78ReportingMemory.memory
        var samples: [[String: Any]] = []
        for iteration in 0..<10 {
            // Fresh reader per iteration. Use monthly->week->month->year as in
            // the native benchmark. A separate cold-year read is measured too.
            let worker = await TrainingReadStore.make(container: container)
            var tick = ProcessInfo.processInfo.systemUptime
            let monthly = try await TrainingAnalyticsRead.monthly(store: worker, lease: lease, generation: generation,
                scope: scope, interval: month)
            samples.append(["iteration": iteration, "operation": "monthly", "ms": (ProcessInfo.processInfo.systemUptime - tick) * 1000])
            XCTAssertTrue(monthly.isComplete)
            for range in [TrainingStatisticsRange.week, .month, .year] {
                let component: Calendar.Component = range == .week ? .day : range == .month ? .month : .year
                let start = calendar.date(byAdding: component, value: range == .week ? -6 : -1, to: today)!
                let previous = calendar.date(byAdding: component, value: range == .week ? -13 : -2, to: today)!
                tick = ProcessInfo.processInfo.systemUptime
                let result = try await TrainingAnalyticsRead.statistics(store: worker, lease: lease, generation: generation,
                    scope: scope, start: start, previousStart: previous, range: range, mapping: mapping)
                samples.append(["iteration": iteration, "operation": range.rawValue,
                    "ms": (ProcessInfo.processInfo.systemUptime - tick) * 1000,
                    "days": result.trainingDays, "sets": result.totalSets])
            }
            let cold = await TrainingReadStore.make(container: container)
            tick = ProcessInfo.processInfo.systemUptime
            let result = try await TrainingAnalyticsRead.statistics(store: cold, lease: lease, generation: generation,
                scope: scope, start: calendar.date(byAdding: .year, value: -1, to: today)!,
                previousStart: calendar.date(byAdding: .year, value: -2, to: today)!, range: .year, mapping: mapping)
            samples.append(["iteration": iteration, "operation": "cold-year",
                "ms": (ProcessInfo.processInfo.systemUptime - tick) * 1000, "days": result.trainingDays, "sets": result.totalSets, "memory": V78ReportingMemory.memory])
        }
        XCTAssertEqual(TrainingReadCommit.generation(in: container), generation)
        XCTAssertFalse(context.hasChanges)
        let report = try JSONSerialization.data(withJSONObject: ["samples": samples, "memoryBefore": memoryBefore, "memoryAfter": V78ReportingMemory.memory,
            "scope": "one process, ten fresh readers plus cold-year readers; OS cache uncontrolled; no writes or performance threshold asserted"], options: [.prettyPrinted, .sortedKeys])
        let attachment = XCTAttachment(data: report, uniformTypeIdentifier: "public.json")
        attachment.name = "reporting-read-costs"; attachment.lifetime = .keepAlways; add(attachment)
        let target = FileManager.default.temporaryDirectory.appendingPathComponent("v78-reporting-" + UUID().uuidString + ".json")
        try report.write(to: target); print("V78_REPORTING_REPORT", target.path)
    }
}

private enum V78ReportingMemory {
    static var memory: [String:UInt64] {
        var info=task_vm_info_data_t()
        var count=mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let status=withUnsafeMutablePointer(to:&info) { pointer in
            pointer.withMemoryRebound(to:integer_t.self,capacity:Int(count)) {
                task_info(mach_task_self_,task_flavor_t(TASK_VM_INFO),$0,&count)
            }
        }
        return ["status":UInt64(status),"footprintBytes":info.phys_footprint,"residentBytes":info.resident_size]
    }
}
