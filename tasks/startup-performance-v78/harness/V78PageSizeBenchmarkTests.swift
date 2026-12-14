// Diagnostic only. Compare bounded page sizes without changing production defaults.
import XCTest
import SwiftData
@testable import CuePhys

@MainActor final class V78PageSizeBenchmarkTests: XCTestCase {
    private struct Row: Equatable {
        let key: TrainingRecordKey
        let kind: String
        let date: TrainingReportingDate
        let minutes: Int
        let sourceKind: String?
        let drills: [TrainingDrillReadSummary]
        init(_ row: TrainingStatisticsRecord) {
            key = row.key; kind = row.kind; date = row.reportingDate
            minutes = row.durationMinutes; sourceKind = row.origin.sourceKind; drills = row.drills
        }
    }

    func testYearPageSizesPreserveEveryInputField() async throws {
        continueAfterFailure = false
        let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("v78-r2-L3/working")
        let schema = ModelContainerFactory.currentSchema
        let container = try ModelContainer(for: schema,
            configurations: ModelConfiguration(schema: schema, url: root.appendingPathComponent("default.store")))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 27, hour: 12))!
        let today = calendar.startOfDay(for: now)
        let start = calendar.date(byAdding: .year, value: -1, to: today)!
        let previous = calendar.date(byAdding: .year, value: -2, to: today)!
        let owner = "account:v53-server-user", lease = TrainingReadLease(ownerKey: "account:v53-server-user")
        let drills = await DrillContentService.shared.loadFallbackDrills()
        let mapping = Dictionary(uniqueKeysWithValues: drills.map { ($0.id, $0.category) })
        let generation = TrainingReadCommit.generation(in: container)
        var baseline: [TrainingRecordKey: Row]?
        var samples: [[String: Any]] = []
        for iteration in 0..<10 {
            for limit in iteration % 2 == 0 ? [128, 256] : [256, 128] {
                let worker = await TrainingReadStore.make(container: container)
                var accumulator = TrainingStatisticsAccumulator(ownerKey: owner, start: start,
                    previousStart: previous, now: now, range: .year, calendar: calendar, categoryMapping: mapping)
                var cursor = TrainingReadStoreSession.ReportingCursor(), rows: [TrainingRecordKey: Row] = [:]
                var pages = 0, queryMS: Double = 0
                let begin = ProcessInfo.processInfo.systemUptime
                accumulator.hasTraining = try await worker.statisticsAvailability(lease: lease, generation: generation)
                repeat {
                    let tick = ProcessInfo.processInfo.systemUptime
                    let page = try await worker.reportingPage(lease: lease, generation: generation,
                        window: .init(start: previous, end: nil), statisticsOnly: true, cursor: cursor,
                        limit: limit, as: TrainingStatisticsRecord.self)
                    queryMS += (ProcessInfo.processInfo.systemUptime - tick) * 1000
                    pages += 1
                    for row in page.sessions {
                        accumulator.add(row)
                        XCTAssertNil(rows.updateValue(Row(row), forKey: row.key), "No duplicate across page boundaries")
                    }
                    guard let next = page.next else { break }; cursor = next
                } while true
                _ = accumulator.result()
                let elapsed = (ProcessInfo.processInfo.systemUptime - begin) * 1000
                if let baseline { XCTAssertEqual(rows, baseline) } else { baseline = rows }
                samples.append(["iteration": iteration, "limit": limit, "pages": pages, "rows": rows.count,
                                "queryMS": queryMS, "totalMS": elapsed])
            }
        }
        XCTAssertGreaterThan(try XCTUnwrap(baseline).count, 10_000)
        let report = try JSONSerialization.data(withJSONObject: ["samples": samples,
            "inputFieldsEqual": true,
            "scope": "read-only diagnostic page-size comparison; includes input-field audit overhead, no UI or cold-launch claim; separate legacy statistics assertion remains unresolved"],
            options: [.prettyPrinted, .sortedKeys])
        let attachment = XCTAttachment(data: report, uniformTypeIdentifier: "public.json")
        attachment.name = "page-size-benchmark"; attachment.lifetime = .keepAlways; add(attachment)
        let file = root.appendingPathComponent("page-size-" + UUID().uuidString + ".json")
        try report.write(to: file, options: .atomic)
        print("V78_PAGE_SIZE_REPORT", file.path)
    }
}
