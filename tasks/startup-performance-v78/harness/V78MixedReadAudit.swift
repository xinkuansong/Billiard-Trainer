// Diagnostic-only audit. Never copied into the production target.
import Foundation
import SwiftData
import CryptoKit

enum V78MixedReadAudit {
    static func require(_ condition: @autoclosure () throws -> Bool, _ name: String) throws {
        guard try condition() else { throw NSError(domain: "V78.mixed." + name, code: 1) }
    }
    static func digest(_ object: Any) throws -> String {
        TabPerformanceFixture.hash(try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]))
    }
    @MainActor static func businessSnapshot(_ container: ModelContainer) throws -> [String: String] {
        // A fresh read context checks durable values, including every business field.
        let c = ModelContext(container); c.autosaveEnabled = false
        func opt<T>(_ x: T?) -> Any { x.map { $0 as Any } ?? NSNull() }
        func date(_ d: Date) -> String { String(d.timeIntervalSinceReferenceDate.bitPattern) }
        var result: [String:String] = [:]
        for s in try c.fetch(FetchDescriptor<TrainingSession>()) {
            result["session/" + s.id.uuidString] = try digest([
                "id":s.id.uuidString,"owner":s.ownerKey,"date":date(s.date),"ball":s.ballType,"minutes":s.totalDurationMinutes,"note":s.note,
                "kind":s.kind,"plan":opt(s.planId),"schedule":opt(s.scheduleItemId?.uuidString),"sourceKind":opt(s.sourceKind),
                "sourceID":opt(s.sourceId),"parent":opt(s.sourceParentId),"title":opt(s.sourceTitleSnapshot),"subtitle":opt(s.sourceSubtitleSnapshot),
                "payloadVersion":opt(s.sourcePayloadVersion),"payloadSHA256":opt(s.sourcePayloadSnapshot.map(TabPerformanceFixture.hash)),
                "progressRole":opt(s.progressRole),"lesson":opt(s.lessonId),"entries":s.drillEntries.map { $0.id.uuidString }.sorted()
            ])
        }
        for s in try c.fetch(FetchDescriptor<DrillEntry>()) {
            result["entry/" + s.id.uuidString] = try digest(["id":s.id.uuidString,"drill":s.drillId,"name":s.drillNameZh,
                "order":s.orderIndex,"note":s.note,"criteria":s.criteriaText,"parent":opt(s.session?.id.uuidString),"sets":s.sets.map { $0.id.uuidString }.sorted()])
        }
        for s in try c.fetch(FetchDescriptor<DrillSet>()) {
            result["set/" + s.id.uuidString] = try digest(["id":s.id.uuidString,"number":s.setNumber,"target":s.targetBalls,"made":s.madeBalls,
                "formation":opt(s.formationToken),"formationName":opt(s.formationName),"unit":s.unitLabel,"passMade":s.passMade,"passTotal":s.passTotal,
                "seconds":opt(s.durationSeconds),"parent":opt(s.entry?.id.uuidString)])
        }
        for s in try c.fetch(FetchDescriptor<AngleTestResult>()) {
            result["answer/" + s.id.uuidString] = try digest(["id":s.id.uuidString,"owner":s.ownerKey,"date":date(s.date),
                "actual":String(s.actualAngle.bitPattern),"user":String(s.userAngle.bitPattern),"pocket":s.pocketType,"type":s.quizType,
                "errorMM":String(s.errorMM.bitPattern),"session":opt(s.sessionId?.uuidString),"metadata":opt(s.trainingMetadataJSON)])
        }
        return result
    }

    @MainActor static func freezeBusiness(_ container: ModelContainer) throws {
        let root = TabPerformanceFixture.root
        let url = root.appendingPathComponent("v78-business-frozen.json")
        let actual = try businessSnapshot(container)
        if FileManager.default.fileExists(atPath: url.path) {
            try require(try JSONDecoder().decode([String:String].self, from: Data(contentsOf: url)) == actual, "preflightSourceIdentity")
        } else { try JSONEncoder().encode(actual).write(to: url, options: .atomic) }
    }

    @MainActor static func run(_ container: ModelContainer, outputRoot: URL? = nil) async throws {
        let fixtureRoot = TabPerformanceFixture.root
        let root = outputRoot ?? fixtureRoot, calendar = TabPerformanceFixture.calendar, now = TabPerformanceFixture.baseDate
        let owner = TabPerformanceFixture.owner
        let expected = try JSONDecoder().decode(TabPerformanceFixture.Expected.self, from: Data(contentsOf: fixtureRoot.appendingPathComponent("expected.json")))
        let frozenURL = root.appendingPathComponent("v78-business-frozen.json")
        // The fixture-only process froze fields through SwiftData. In the measured
        // reader process, compare SQLite's complete business tables without loading
        // every source model/payload into a main context before memory sampling.
        let before: [String:String]
        if FileManager.default.fileExists(atPath: frozenURL.path) {
            before = try JSONDecoder().decode([String:String].self, from: Data(contentsOf: frozenURL))
        } else {
            before = try businessSnapshot(container) // Restore audit is not a memory benchmark.
            try JSONEncoder().encode(before).write(to: frozenURL, options: .atomic)
        }
        let storeURL = root.appendingPathComponent(outputRoot == nil ? "default.store" : "target.store")
        let allTablesBefore = try V78SQLiteAudit.snapshot(storeURL)
        let sqlFrozenURL = root.appendingPathComponent("v78-all-business-tables.json")
        if FileManager.default.fileExists(atPath:sqlFrozenURL.path) {
            try require(try JSONDecoder().decode([String:String].self,from:Data(contentsOf:sqlFrozenURL)) == allTablesBefore,"allRelationalDomainsReopen")
        } else { try JSONEncoder().encode(allTablesBefore).write(to:sqlFrozenURL,options:.atomic) }

        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let started = ProcessInfo.processInfo.systemUptime
        var steps = 0, decoded = 0, bytes = 0
        var stepMS: [Double] = []
        var memorySamples: [[String:UInt64]] = []
        V78QueryProbe.reset()
        while true {
            let begin = ProcessInfo.processInfo.systemUptime
            let progress = try await worker.step(lease:lease)
            stepMS.append((ProcessInfo.processInfo.systemUptime - begin) * 1000)
            try require(progress.offMainThread, "workerExecutor")
            steps += 1; decoded += progress.decoded; bytes += progress.payloadBytes
            if steps % 50 == 0 || progress.complete {
                memorySamples.append(V78QueryProbe.memory)
                try JSONSerialization.data(withJSONObject:["phase":"summaries","steps":steps,"decoded":decoded,"pending":progress.pending,"complete":progress.complete]).write(to:root.appendingPathComponent("v78-progress.json"),options:.atomic)
            }
            if progress.complete { break }
            try require(steps < 100_000, "finitePreparation")
            await Task.yield()
        }
        let generation = TrainingReadCommit.generation(in:container)
        let ready = try await worker.readiness(lease:lease,generation:generation)
        try require(ready.training && ready.cognitive, "completeDiscovery")
        let scope = TrainingReadScope(ownerKey:owner,now:now,calendar:calendar,contentVersion:"v78-frozen-fixture")
        let drills = await DrillContentService.shared.loadFallbackDrills()
        let mapping = Dictionary(uniqueKeysWithValues:drills.map { ($0.id,$0.category) })
        var consumerMS: [String:Double] = [:]
        var consumerStart = ProcessInfo.processInfo.systemUptime
        let overview = try await TrainingOverviewRead.load(store:worker,lease:lease,generation:generation,scope:scope)
        consumerMS["overview"] = (ProcessInfo.processInfo.systemUptime-consumerStart)*1000
        try require(overview.library.practiceCounts == expected.drillCounts, "libraryAllDrillCounts")
        try require(Dictionary(uniqueKeysWithValues:overview.home.templateCounts.map { ($0.key.uuidString,$0.value) }) == expected.templateCounts, "templateCounts")
        let goalDays = Set(expected.goalOffsets.map { calendar.startOfDay(for: calendar.date(byAdding:.day,value:-$0,to:now)!) })
        try require(overview.home.goalDays == goalDays, "allGoalDates")
        let monday = calendar.date(byAdding:.day,value:-((calendar.component(.weekday,from:now)+5)%7),to:calendar.startOfDay(for:now))!
        try require(overview.home.daysSinceWeekStart == goalDays.filter { $0 >= monday }.count, "weeklyGoal")
        let month = calendar.dateInterval(of:.month,for:now)!
        consumerStart = ProcessInfo.processInfo.systemUptime
        let monthly = try await TrainingAnalyticsRead.monthly(store:worker,lease:lease,generation:generation,scope:scope,interval:month)
        consumerMS["monthly"] = (ProcessInfo.processInfo.systemUptime-consumerStart)*1000
        var longest = 0, streak = 0, previous: Int?
        for day in expected.monthlyOffsets.sorted() { streak = previous.map { day == $0 + 1 ? streak + 1 : 1 } ?? 1; longest = max(longest,streak); previous = day }
        try require(monthly.isComplete && monthly.value.activityDays == expected.monthlyOffsets.count && monthly.value.durationMinutes == expected.monthlyMinutes && monthly.value.longestStreak == longest, "monthlyIndependent")
        consumerStart = ProcessInfo.processInfo.systemUptime
        let history = try await TrainingHistoryRead.month(store:worker,lease:lease,generation:generation,scope:scope,range:month,mapping:mapping)
        consumerMS["historyMonth"] = (ProcessInfo.processInfo.systemUptime-consumerStart)*1000
        try require(Set(history.days.keys) == Set(expected.historyDays.filter { $0 >= month.start && $0 < month.end }), "historyMonthIndependent")
        var after = "", seen = Set<UUID>(), measuredSessions = 0
        repeat {
            let page = try await worker.page(lease:lease,after:after,generation:generation,limit:128,entity:"TrainingSession")
            try require(page.pendingKeys.isEmpty && page.unreadableKeys.isEmpty,"noPendingOrUnexpectedUnreadable")
            for row in page.sessions {
                try require(seen.insert(row.key.id).inserted,"noDuplicateSummary")
                try require(row.appearsInHistory == expected.active[row.key.id.uuidString],"activity/"+row.key.id.uuidString)
                if row.kind == "cognitive" {
                    try require(row.measurement?.firstAnswerCount == expected.cognitiveFirst[row.key.id.uuidString,default:0],"firstAnswers")
                    try require(row.measurement?.accurateAnswerCount == expected.cognitiveCorrect[row.key.id.uuidString,default:0],"correctAnswers")
                    measuredSessions += 1
                }
            }
            guard let next = page.nextKey else { break }; after = next
        } while true
        try require(seen.count == TabPerformanceFixture.count && measuredSessions == expected.kinds["cognitive",default:0],"allSourceMembership")
        let start = calendar.date(byAdding:.year,value:-1,to:calendar.startOfDay(for:now))!
        let prior = calendar.date(byAdding:.year,value:-2,to:calendar.startOfDay(for:now))!
        consumerStart = ProcessInfo.processInfo.systemUptime
        let stats = try await TrainingAnalyticsRead.statistics(store:worker,lease:lease,generation:generation,scope:scope,start:start,previousStart:prior,range:.year,mapping:mapping)
        consumerMS["statisticsYear"] = (ProcessInfo.processInfo.systemUptime-consumerStart)*1000
        // Independently aggregate original formal set fields; no summary/projection helper.
        let c = ModelContext(container); c.autosaveEnabled = false
        var made: [String:Int] = [:], targets: [String:Int] = [:], sets: [String:Int] = [:]
        let rawSessions = try c.fetch(FetchDescriptor<TrainingSession>())
        for session in rawSessions where session.kind == "drill" && session.reportingDate >= start {
            for entry in session.drillEntries {
                let category = mapping[entry.drillId] ?? "combined"
                for set in entry.sets { made[category,default:0] += set.madeBalls; targets[category,default:0] += set.targetBalls; sets[category,default:0] += 1 }
            }
        }
        try require(Set(stats.categoryScores.map(\.category)) == Set(targets.filter { $0.value > 0 }.keys),"categoryMembership")
        for score in stats.categoryScores {
            try require(score.made == made[score.category] && score.target == targets[score.category] && score.sets == sets[score.category],"categoryTotals/"+score.category)
        }
        let legacyStatistics = try V78StatisticsOracle.verify(stats, sessions: rawSessions, mapping: mapping)
        try require(try businessSnapshot(container) == before,"allBusinessFieldsAndPayloadBytesUnchanged")
        try require(try V78SQLiteAudit.snapshot(storeURL) == allTablesBefore,"allRelationalDomainsUnchanged")
        let repeated = try await worker.step(lease:lease)
        try require(repeated.complete && repeated.discovered == 0 && repeated.published == 0 && repeated.decoded == 0,"repeatZeroDerivedWrites")
        try require(TrainingReadCommit.generation(in:container) == generation,"repeatZeroRevision")
        let report: [String:Any] = ["count":seen.count,"businessRows":before.count,"businessTables":allTablesBefore.count,"businessSHA256":try digest(before),"steps":steps,"decoded":decoded,"payloadBytes":bytes,"stepMS":stepMS,"swiftDataAPI":V78QueryProbe.snapshot,"consumerMS":consumerMS,"memorySamples":memorySamples,"seconds":ProcessInfo.processInfo.systemUptime-started,"cognitiveSessions":measuredSessions,"categories":stats.categoryScores.count,"legacyStatistics":legacyStatistics,"passed":true]
        try JSONSerialization.data(withJSONObject:report,options:[.prettyPrinted,.sortedKeys]).write(to:root.appendingPathComponent("v78-read-audit.json"),options:.atomic)
        try JSONSerialization.data(withJSONObject:report,options:[.prettyPrinted,.sortedKeys]).write(to:root.appendingPathComponent("v78-read-audit-" + UUID().uuidString + ".json"),options:.atomic)
        print("V78 MIXED READ AUDIT PASSED", seen.count, "steps",steps)
    }
}
