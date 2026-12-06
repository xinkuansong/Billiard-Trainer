import XCTest
import SwiftData
@testable import CuePhys

@MainActor final class TrainingAnalyticsReadTests: XCTestCase {
    private let owner = "account:analytics-tests"
    private var calendar: Calendar {
        var value = Calendar(identifier:.gregorian); value.timeZone = TimeZone(identifier:"Asia/Shanghai")!; return value
    }
    private var now: Date { calendar.date(from:.init(year:2026,month:11,day:27,hour:12))! }
    private func container() throws -> ModelContainer {
        try ModelContainer(for:Schema(versionedSchema:QiuJiSchemaV7.self),
            configurations:ModelConfiguration(isStoredInMemoryOnly:true))
    }
    @discardableResult private func add(_ context: ModelContext, kind: String = "drill", days: Int = 0, minutes: Int = 1) -> TrainingSession {
        let row = TrainingSession(kind:kind,ownerKey:owner)
        row.date = now.addingTimeInterval(Double(days)*86400); row.totalDurationMinutes = minutes
        context.insert(row); return row
    }

    func testYearProjectionIncludesPartialMonthsAndExcludesTomorrow() async throws {
        let container = try container(), context = ModelContext(container)
        context.autosaveEnabled = false
        let start = calendar.date(from: .init(year: 2025, month: 11, day: 27))!
        let end = calendar.date(from: .init(year: 2026, month: 11, day: 28))!
        let first = add(context, minutes: 6); first.date = start
        let last = add(context, kind: "cognitive", minutes: 7)
        last.date = end.addingTimeInterval(-1)
        let excluded = add(context, minutes: 200); excluded.date = end
        let before = add(context, minutes: 100); before.date = start.addingTimeInterval(-1)
        try context.saveTrainingChanges()
        let store = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let value = try await TrainingAnalyticsRead.statistics(store: store, lease: lease,
            generation: TrainingReadCommit.generation(in: container),
            scope: .init(ownerKey: owner, now: now, calendar: calendar, contentVersion: "boundary"),
            start: start, previousStart: calendar.date(from: .init(year: 2024, month: 11, day: 27))!,
            range: .year, mapping: [:])
        XCTAssertEqual(value.durationBars.count, 13)
        XCTAssertEqual(value.durationBars.first?.start, start)
        XCTAssertEqual(value.durationBars.last?.end, end)
        XCTAssertEqual(value.durationBars.map(\.minutes), [6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 7])
        XCTAssertEqual(value.totalDurationMinutes, 13)
        XCTAssertEqual(value.previousDurationMinutes, 100)
        for index in 1..<value.durationBars.count {
            XCTAssertEqual(value.durationBars[index - 1].end, value.durationBars[index].start)
        }
    }

    func testStreamingStatisticsMonthlyAndScoresKeepIndependentMeaningsAndEdits() async throws {
        let container = try container(), context = ModelContext(container); context.autosaveEnabled = false
        var formal: [TrainingSession] = []
        for _ in 0..<150 {
            let row = add(context), entry = DrillEntry(drillId:"a",drillNameZh:"保存名称")
            let set = DrillSet(setNumber:1,targetBalls:10); set.madeBalls = 6
            context.insert(entry); context.insert(set); entry.session = row; row.drillEntries = [entry]
            set.entry = entry; entry.sets = [set]; formal.append(row)
        }
        add(context,kind:"cognitive",days:-2,minutes:15)
        add(context,kind:"tool",days:-3,minutes:50)
        add(context,kind:"futureKind",days:-4,minutes:100)
        add(context,days:-7,minutes:20)
        let manual = add(context,days:-100,minutes:9)
        manual.sourceKind = "manualTraining"; manual.sourcePayloadVersion = 1
        manual.sourcePayloadSnapshot = try JSONEncoder().encode(ManualTrainingSource(year:2026,month:11,day:22))
        let foreign = TrainingSession(ownerKey:"account:foreign"); foreign.date = now; foreign.totalDurationMinutes = 999; context.insert(foreign)
        try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container:container), lease = TrainingReadLease(ownerKey:owner)
        let scope = TrainingReadScope(ownerKey:owner,now:now,calendar:calendar,contentVersion:"a")
        let start = calendar.startOfDay(for:now.addingTimeInterval(-6*86400))
        let previous = start.addingTimeInterval(-7*86400)
        func stats(mapping: [String:String] = ["a":"accuracy"]) async throws -> TrainingStatisticsReadSummary {
            try await TrainingAnalyticsRead.statistics(store:worker,lease:lease,generation:TrainingReadCommit.generation(in:container),
                scope:scope,start:start,previousStart:previous,range:.week,mapping:mapping)
        }
        let first = try await stats()
        XCTAssertEqual(first.trainingDays,3); XCTAssertEqual(first.totalDurationMinutes,174)
        XCTAssertEqual(first.minutesByKind.tool,50); XCTAssertEqual(first.previousDurationMinutes,20)
        XCTAssertEqual(first.totalSets,150); XCTAssertEqual(first.categoryScores.first?.made,900)
        XCTAssertEqual(first.categoryScores.first?.target,1500); XCTAssertEqual(first.categoryScores.first?.units,["球"])
        let month = try await TrainingAnalyticsRead.monthly(store:worker,lease:lease,generation:TrainingReadCommit.generation(in:container),
            scope:scope,interval:calendar.dateInterval(of:.month,for:now)!)
        XCTAssertEqual(month.value.activityDays,6); XCTAssertEqual(month.value.durationMinutes,344)
        formal[0].totalDurationMinutes = 17; formal[0].drillEntries[0].sets[0].madeBalls = 10
        try context.saveTrainingChanges()
        let edited = try await stats(); XCTAssertEqual(edited.totalDurationMinutes,190); XCTAssertEqual(edited.categoryScores.first?.made,904)
        let remapped = try await stats(mapping:["a":"positioning"])
        XCTAssertEqual(remapped.categoryScores.first?.category,"positioning")
        XCTAssertEqual(formal[0].drillEntries[0].drillNameZh,"保存名称")
        context.deleteTrainingModel(formal[0]); try context.saveTrainingChanges()
        let deleted = try await stats(); XCTAssertEqual(deleted.totalDurationMinutes,173); XCTAssertEqual(deleted.categoryScores.first?.made,894)
    }

    func testMonthAndTimeZoneChangesPreserveCivilManualDay() async throws {
        let container = try container(), context = ModelContext(container); context.autosaveEnabled = false
        let instant = ISO8601DateFormatter().date(from:"2026-11-30T23:30:00Z")!
        let row = add(context,minutes:11); row.date = instant
        let manual = add(context,days:-100,minutes:7)
        manual.sourceKind = "manualTraining"; manual.sourcePayloadVersion = 1
        manual.sourcePayloadSnapshot = try JSONEncoder().encode(ManualTrainingSource(year:2026,month:11,day:30))
        try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container:container), lease = TrainingReadLease(ownerKey:owner)
        func month(_ number: Int, zone: String) async throws -> TrainingMonthlySummary {
            var cal = Calendar(identifier:.gregorian); cal.timeZone = TimeZone(identifier:zone)!
            let date = cal.date(from:.init(year:2026,month:number,day:15))!
            let scope = TrainingReadScope(ownerKey:owner,now:date,calendar:cal,contentVersion:"month")
            return try await TrainingAnalyticsRead.monthly(store:worker,lease:lease,generation:TrainingReadCommit.generation(in:container),
                scope:scope,interval:cal.dateInterval(of:.month,for:date)!).value
        }
        let shNovember = try await month(11,zone:"Asia/Shanghai"), utcNovember = try await month(11,zone:"UTC")
        let shDecember = try await month(12,zone:"Asia/Shanghai"), utcDecember = try await month(12,zone:"UTC")
        XCTAssertEqual(shNovember.durationMinutes,7); XCTAssertEqual(utcNovember.durationMinutes,18)
        XCTAssertEqual(shDecember.durationMinutes,11); XCTAssertEqual(utcDecember.durationMinutes,0)
        XCTAssertEqual(shNovember.activityDays,1); XCTAssertEqual(utcNovember.activityDays,1)
    }

    func testMonthlyCandidatePagesKeepOldManualMetadataOnEveryKindWithoutDuplicates() async throws {
        let container = try container(), context = ModelContext(container); context.autosaveEnabled = false
        let kinds = ["drill", "cognitive", "tool", "futureKind", "jumpPractice"]
        for index in 0..<260 {
            let row = add(context, kind: kinds[index % kinds.count], days: -1000, minutes: 2)
            row.sourceKind = "manualTraining"; row.sourcePayloadVersion = 1
            row.sourcePayloadSnapshot = try JSONEncoder().encode(ManualTrainingSource(year: 2026, month: 11, day: 13))
        }
        add(context, kind: "tool", minutes: 4)
        let inside = add(context, minutes: 3)
        inside.sourceKind = "manualTraining"; inside.sourcePayloadVersion = 1
        inside.sourcePayloadSnapshot = try JSONEncoder().encode(ManualTrainingSource(year: 2026, month: 11, day: 13))
        let invalidVersion = add(context, days: -1000, minutes: 999)
        invalidVersion.sourceKind = "manualTraining"; invalidVersion.sourcePayloadVersion = 999
        invalidVersion.sourcePayloadSnapshot = inside.sourcePayloadSnapshot
        let foreign = TrainingSession(ownerKey: "account:other")
        foreign.sourceKind = "manualTraining"; foreign.sourcePayloadVersion = 1
        foreign.sourcePayloadSnapshot = inside.sourcePayloadSnapshot; foreign.totalDurationMinutes = 999
        context.insert(foreign)
        try context.saveTrainingChanges()
        func payloads(_ rows: [TrainingSession]) -> [UUID: Data] {
            Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0.sourcePayloadSnapshot ?? Data()) })
        }
        let originalPayloads = payloads(try ModelContext(container).fetch(FetchDescriptor<TrainingSession>()))
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        for _ in 0..<100 {
            if try await worker.step(lease: lease).complete { break }
        }
        for zone in ["UTC", "Pacific/Kiritimati", "Etc/GMT+12", "America/Los_Angeles"] {
            var cal = calendar; cal.timeZone = try XCTUnwrap(TimeZone(identifier: zone))
            let interval = try XCTUnwrap(cal.dateInterval(of: .month, for: now))
            let scope = TrainingReadScope(ownerKey: owner, now: now, calendar: cal, contentVersion: "manual-candidates")
            let result = try await TrainingAnalyticsRead.monthly(store: worker, lease: lease,
                generation: TrainingReadCommit.generation(in: container), scope: scope, interval: interval)
            XCTAssertEqual(result.value.durationMinutes, 423) // 208 readable old manual rows + 4 + 3.
            XCTAssertEqual(result.value.activityDays, 2)
            XCTAssertEqual(result.unreadableRecordCount, 52)
        }
        let all = try ModelContext(container).fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(all.count, 264)
        XCTAssertEqual(payloads(all), originalPayloads)
    }

    func testReportingCollectionsKeepInterleavedWindowsAndRevisionBoundaries() async throws {
        let container = try container(), context = ModelContext(container); context.autosaveEnabled = false
        var sources: [TrainingSession] = []
        for index in 0..<260 { sources.append(add(context, days: -(index % 50), minutes: index + 1)) }
        try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let revision = TrainingReadCommit.generation(in: container)
        let windows = [10, 40].map {
            TrainingReadStoreSession.ReportingWindow(start: now.addingTimeInterval(Double(-$0) * 86400),
                                                     end: now.addingTimeInterval(1))
        }
        var cursors: [TrainingReadStoreSession.ReportingCursor?] = [.init(), .init()]
        var seen: [Set<UUID>] = [[], []]
        var calls = 0
        while cursors.contains(where: { $0 != nil }) {
            for index in windows.indices {
                guard let cursor = cursors[index] else { continue }
                let page = try await worker.reportingPage(lease: lease, generation: revision,
                    window: windows[index], cursor: cursor, limit: index == 0 ? 7 : 13,
                    as: TrainingRecordSummary.self)
                for row in page.sessions { XCTAssertTrue(seen[index].insert(row.key.id).inserted) }
                cursors[index] = page.next; calls += 1
                XCTAssertLessThan(calls, 100)
            }
        }
        for index in windows.indices {
            XCTAssertEqual(seen[index], Set(sources.filter {
                $0.date >= windows[index].start && $0.date < windows[index].end!
            }.map(\.id)))
        }
        let first = try await worker.reportingPage(lease: lease, generation: revision,
            window: windows[1], limit: 7, as: TrainingRecordSummary.self)
        let cursor = try XCTUnwrap(first.next)
        sources[0].totalDurationMinutes += 1
        try context.saveTrainingChanges()
        do {
            _ = try await worker.reportingPage(lease: lease, generation: revision,
                window: windows[1], cursor: cursor, limit: 7, as: TrainingRecordSummary.self)
            XCTFail("A later source edit must invalidate the retained query")
        } catch TrainingReadCache<String, Int>.Failure.staleRevision { }
    }

    func testAvailabilityRefreshesAfterTheSameReaderBuildsMissingSummaries() async throws {
        let container = try container(), context = ModelContext(container); context.autosaveEnabled = false
        add(context)
        // Legacy source with no derived row. This internal availability query
        // deliberately runs before the service-level readiness guard.
        try context.save()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let before = TrainingReadCommit.generation(in: container)
        let initiallyAvailable = try await worker.statisticsAvailability(lease: lease, generation: before)
        XCTAssertFalse(initiallyAvailable)
        var complete = false
        for _ in 0..<100 {
            if try await worker.step(lease: lease).complete { complete = true; break }
        }
        XCTAssertTrue(complete)
        let after = TrainingReadCommit.generation(in: container)
        XCTAssertGreaterThan(after, before)
        let nowAvailable = try await worker.statisticsAvailability(lease: lease, generation: after)
        XCTAssertTrue(nowAvailable)
    }

    func testManualCandidatesStayDisjointAcrossInterleavedWindowsKindsAndOwners() async throws {
        let container = try container(), context = ModelContext(container); context.autosaveEnabled = false
        var sources: [TrainingSession] = []
        for index in 0..<300 {
            let row = add(context, kind: index % 3 == 0 ? "futureKind" : "drill", days: index % 150 - 130)
            if index % 2 == 0 {
                row.sourceKind = "manualTraining"; row.sourcePayloadVersion = 1
                row.sourcePayloadSnapshot = try JSONEncoder().encode(ManualTrainingSource(year: 2026, month: 11, day: 20))
            }
            sources.append(row)
        }
        let foreign = TrainingSession(ownerKey: "account:manual-other")
        foreign.sourceKind = "manualTraining"; foreign.date = now.addingTimeInterval(-1_000_000)
        context.insert(foreign); try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let revision = TrainingReadCommit.generation(in: container)
        let windows = [10, 80].map {
            TrainingReadStoreSession.ReportingWindow(start: now.addingTimeInterval(Double(-$0) * 86400), end: now)
        }
        var cursors: [TrainingReadStoreSession.ReportingCursor?] = [.init(), .init()]
        var seen: [Set<UUID>] = [[], []]
        var calls = 0
        while cursors.contains(where: { $0 != nil }) {
            for index in windows.indices {
                guard let cursor = cursors[index] else { continue }
                let limit = index == 0 ? 7 : 13
                let page = try await worker.reportingPage(lease: lease, generation: revision,
                    window: windows[index], statisticsOnly: index == 1, cursor: cursor,
                    limit: limit, as: TrainingRecordSummary.self)
                XCTAssertLessThanOrEqual(page.sessions.count, limit)
                for row in page.sessions { XCTAssertTrue(seen[index].insert(row.key.id).inserted) }
                cursors[index] = page.next; calls += 1; XCTAssertLessThan(calls, 200)
            }
        }
        for index in windows.indices {
            let expected = sources.filter { row in
                (index == 0 || ["drill", "cognitive", "tool"].contains(row.kind)) &&
                    (row.sourceKind == "manualTraining" || (row.date >= windows[index].start && row.date < now))
            }
            XCTAssertEqual(seen[index], Set(expected.map(\.id)))
        }
        let foreignPage = try await worker.reportingPage(lease: TrainingReadLease(ownerKey: foreign.ownerKey),
            generation: revision, window: windows[0], cursor: .init(key: nil), as: TrainingRecordSummary.self)
        XCTAssertEqual(foreignPage.sessions.map(\.key.id), [foreign.id])
        let again = try await worker.reportingPage(lease: lease, generation: revision,
            window: windows[0], cursor: .init(key: nil), limit: 7, as: TrainingRecordSummary.self)
        XCTAssertTrue(again.sessions.allSatisfy { $0.key.ownerKey == owner })
    }

    func testStatisticsWindowPreservesOldEmptyStateManualDatesAndExcludesFuture() async throws {
        let container = try container(), context = ModelContext(container); context.autosaveEnabled = false
        let old = add(context, days: -1000, minutes: 9999)
        try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let scope = TrainingReadScope(ownerKey: owner, now: now, calendar: calendar, contentVersion: "window")
        let start = calendar.startOfDay(for: now.addingTimeInterval(-6 * 86400))
        let previous = start.addingTimeInterval(-7 * 86400)
        func result() async throws -> TrainingStatisticsReadSummary {
            try await TrainingAnalyticsRead.statistics(store: worker, lease: lease,
                generation: TrainingReadCommit.generation(in: container), scope: scope,
                start: start, previousStart: previous, range: .week, mapping: [:])
        }
        let emptyWindow = try await result()
        XCTAssertTrue(emptyWindow.hasTrainingSessions)
        XCTAssertEqual(emptyWindow.totalDurationMinutes, 0)
        XCTAssertEqual(emptyWindow.previousDurationMinutes, 0)
        let manual = add(context, kind: "cognitive", days: -900, minutes: 7)
        manual.sourceKind = "manualTraining"; manual.sourcePayloadVersion = 1
        manual.sourcePayloadSnapshot = try JSONEncoder().encode(ManualTrainingSource(year: 2026, month: 11, day: 24))
        let future = add(context, minutes: 11)
        future.date = Date.distantFuture.addingTimeInterval(86400)
        add(context, kind: "tool", minutes: 13)
        add(context, kind: "futureKind", minutes: 2000)
        let prior = add(context, days: -8, minutes: 17)
        try context.saveTrainingChanges()
        let value = try await result()
        XCTAssertEqual(value.totalDurationMinutes, 7)
        XCTAssertEqual(value.minutesByKind.tool, 13)
        XCTAssertEqual(value.previousDurationMinutes, 17)
        XCTAssertEqual(value.trainingDays, 1)
        XCTAssertEqual(value.durationBars.reduce(0) { $0 + $1.minutes }, 7)
        XCTAssertEqual(old.totalDurationMinutes, 9999)
        XCTAssertEqual(prior.totalDurationMinutes, 17)
        let pending = add(context, kind: "jumpPractice", days: -1000)
        pending.sourcePayloadSnapshot = Data([0xff])
        try context.saveTrainingChanges()
        do { _ = try await result(); XCTFail("Pending out-of-window domain must still prevent partial statistics") }
        catch TrainingReadCache<String, Int>.Failure.staleRevision { }
    }

    func testPagedCognitiveValuesKeepMissingScoresFirstAnswersAndCohorts() async throws {
        let container = try container(), context = ModelContext(container); context.autosaveEnabled = false
        for index in 0..<262 {
            let value = TrainingCognitiveAnswer(key:.init(ownerKey:owner,id:UUID()),sessionID:nil,
                date:now.addingTimeInterval(Double(index)),quizType:"aimPoint2D",firstAnswer:index != 261,
                measurementError:index == 260 ? nil : Double(index % 2 == 0 ? 1 : 7),measurementUnit:"mm",measurementThreshold:2,
                cohort:index == 260 ? "latest-missing" : "measured",pocketType:index % 2 == 0 ? "corner" : "side",
                angle:90,hasMetadata:true,projectTitle:nil,observedViews:[])
            let source = AngleTestResult(actualAngle:90,userAngle:89,pocketType:value.pocketType,quizType:value.quizType,ownerKey:owner)
            source.id = value.key.id; source.date = value.date; context.insert(source)
            let row = TrainingReadRecord(sourceEntity:"AngleTestResult",sourceID:value.key.id,ownerKey:owner)
            row.state = "recorded"; row.sourceDate = value.date; row.summary = try JSONEncoder().encode(value); context.insert(row)
        }
        // An unrelated domain must not be materialized by the cognitive reader.
        let unrelated = TrainingReadRecord(sourceEntity:"TrainingSession",sourceID:UUID(),ownerKey:owner)
        unrelated.state = "recorded"; unrelated.summary = Data("not an answer".utf8); context.insert(unrelated)
        try context.save()
        let worker = await TrainingReadStore.make(container:container), lease = TrainingReadLease(ownerKey:owner)
        let scope = TrainingReadScope(ownerKey:owner,now:now,calendar:calendar,contentVersion:"cognitive")
        func read(cohort: String?, start: Date? = nil) async throws -> TrainingCognitiveReadSummary {
            try await TrainingAnalyticsRead.cognitive(store:worker,lease:lease,generation:TrainingReadCommit.generation(in:container),
                scope:scope,start:start,quizType:"aimPoint2D",cohort:cohort)
        }
        let latest = try await read(cohort:nil)
        XCTAssertEqual(latest.selectedCohort,"latest-missing"); XCTAssertNil(latest.averageError)
        XCTAssertEqual(latest.totalQuestions,1); XCTAssertEqual(latest.validSampleCount,0)
        let measured = try await read(cohort:"measured")
        XCTAssertEqual(measured.totalQuestions,260); XCTAssertEqual(measured.averageError,4)
        XCTAssertEqual(measured.accurateRate,0.5); XCTAssertEqual(measured.overallTrend.count,52)
        XCTAssertEqual(measured.cornerTrend.count,26); XCTAssertTrue(measured.cornerTrend.allSatisfy { $0.averageError == 1 })
        XCTAssertEqual(measured.sideTrend.count,26); XCTAssertTrue(measured.sideTrend.allSatisfy { $0.averageError == 7 })
        XCTAssertEqual(measured.rangeStats.last?.sampleCount,260)
        let empty = try await read(cohort:nil,start:now.addingTimeInterval(1000))
        XCTAssertTrue(empty.hasResults); XCTAssertEqual(empty.totalQuestions,0); XCTAssertNil(empty.averageError)
    }

    func testCognitiveSourcePagesPreserveDateTiesOwnerAndInvalidateAfterEdit() async throws {
        let container = try container(), context = ModelContext(container); context.autosaveEnabled = false
        let other = "account:analytics-other"
        var sources: [AngleTestResult] = []
        for index in 0..<302 {
            let answer = AngleTestResult(actualAngle:30,userAngle:29,pocketType:"corner",quizType:"geometric",
                ownerKey:index < 300 ? owner : other)
            // Equal dates span multiple page boundaries. The repository's order,
            // rather than a newly invented UUID order, is the existing contract.
            answer.date = now.addingTimeInterval(Double(index / 200))
            context.insert(answer); sources.append(answer)
        }
        try context.saveTrainingChanges()
        let store = await TrainingReadStore.make(container:container), lease = TrainingReadLease(ownerKey:owner)
        let originalRevision = TrainingReadCommit.generation(in:container)
        func expected(_ requestedOwner: String) throws -> [UUID] {
            try context.fetch(FetchDescriptor<AngleTestResult>(predicate:#Predicate { $0.ownerKey == requestedOwner },
                sortBy:[SortDescriptor(\.date,order:.reverse)])).map(\.id)
        }
        let original = try expected(owner)
        let first = try await store.cognitivePage(lease:lease,generation:originalRevision,offset:0)
        XCTAssertEqual(first.answers.map(\.key.id),Array(original.prefix(128)))
        let otherPage = try await store.cognitivePage(lease:TrainingReadLease(ownerKey:other),
            generation:originalRevision,offset:0)
        XCTAssertEqual(otherPage.answers.map(\.key.id),try expected(other))
        let second = try await store.cognitivePage(lease:lease,generation:originalRevision,offset:128)
        XCTAssertEqual(second.answers.map(\.key.id),Array(original[128..<256]))
        sources[0].date = now.addingTimeInterval(100)
        try context.saveTrainingChanges()
        do {
            _ = try await store.cognitivePage(lease:lease,generation:originalRevision,offset:256)
            XCTFail("A continuation from the old source revision must be rejected")
        } catch TrainingReadCache<String,Int>.Failure.staleRevision { }
        func allPages() async throws -> [UUID] {
            let revision = TrainingReadCommit.generation(in:container)
            var result: [UUID] = [], offset = 0
            repeat {
                let page = try await store.cognitivePage(lease:lease,generation:revision,offset:offset)
                result += page.answers.map(\.key.id)
                guard let next = page.nextOffset else { break }; offset = next
            } while true
            return result
        }
        let edited = try await allPages()
        XCTAssertEqual(edited,try expected(owner)); XCTAssertEqual(edited.first,sources[0].id)
        XCTAssertEqual(Set(edited).count,300)
        let deletedID = sources[1].id
        context.deleteTrainingModel(sources[1]); try context.saveTrainingChanges()
        let deleted = try await allPages()
        XCTAssertEqual(deleted,try expected(owner)); XCTAssertEqual(deleted.count,299)
        XCTAssertFalse(deleted.contains(deletedID))
    }

    func testPagePublicationRefreshesAfterPauseSameCountEditAndOwnerSwitch() async throws {
        let container = try container(), context = ModelContext(container); context.autosaveEnabled = false
        let row = add(context,minutes:7); try context.saveTrainingChanges()
        let suite = "analytics-page-" + UUID().uuidString
        // This dedicated test domain is independent of the app's owner/backfill preferences.
        let owned = UserDefaults(suiteName:suite)!; defer { owned.removePersistentDomain(forName:suite) }
        owned.set(true,forKey:CognitiveSessionBackfill.completedFlagKey)
        let ownerContext = CurrentOwnerContext(defaults:owned); ownerContext.setOwnerKey(owner)
        let service = TrainingReadService(container:container,owner:ownerContext,defaults:owned)
        service.setActive(true); defer { service.setActive(false) }
        func prepared() async throws {
            for _ in 0..<2000 {
                if !service.isPreparing { break }; try await Task.sleep(nanoseconds:5_000_000)
            }
            XCTAssertFalse(service.isPreparing); XCTAssertFalse(service.preparationFailed)
        }
        try await prepared()
        let scope = TrainingReadScope(ownerKey:owner,now:now,calendar:calendar,contentVersion:"month")
        let interval = calendar.dateInterval(of:.month,for:now)!
        let request = TrainingReadRequest(scope:scope,purpose:.monthlyOverview(start:interval.start,end:interval.end))
        let page = TrainingAnalyticsPageState()
        func minutes() async -> Int? {
            if case .monthly(let result) = await page.load(service:service,request:request) { return result.value.durationMinutes }
            return nil
        }
        let first = await minutes(); XCTAssertEqual(first,7)
        service.setActive(false); row.totalDurationMinutes = 19; try context.saveTrainingChanges()
        let paused = await minutes(); XCTAssertNil(paused)
        XCTAssertNil(page.value, "A committed local edit invalidates the old score even while paused")
        let older = calendar.date(byAdding: .month, value: -1, to: now)!
        let olderRange = calendar.dateInterval(of: .month, for: older)!
        _ = await page.load(service: service, request: .init(scope: scope,
            purpose: .monthlyOverview(start: olderRange.start, end: olderRange.end)))
        XCTAssertNil(page.value, "Changing the range must not relabel an old value")
        service.setActive(true); try await prepared()
        let updated = await minutes(); XCTAssertEqual(updated,19)
        ownerContext.setOwnerKey("account:other"); try await prepared()
        let wrongOwner = await minutes(); XCTAssertNil(wrongOwner)
    }

    func testUnreadableSimulationAffectsMonthlyAvailabilityButNotFormalStatistics() async throws {
        let container = try container(), context = ModelContext(container); context.autosaveEnabled = false
        add(context, minutes: 12)
        try context.saveTrainingChanges()
        let store = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let scope = TrainingReadScope(ownerKey: owner, now: now, calendar: calendar, contentVersion: "v77")
        let range = calendar.dateInterval(of: .month, for: now)!
        func stats() async throws -> TrainingStatisticsReadSummary {
            try await TrainingAnalyticsRead.statistics(store: store, lease: lease,
                generation: TrainingReadCommit.generation(in: container), scope: scope,
                start: range.start, previousStart: range.start.addingTimeInterval(-31 * 86400), range: .month, mapping: [:])
        }
        let baseline = try await stats()
        let missing = add(context, kind: "bankPractice", minutes: 999)
        add(context, kind: "jumpPractice", days: -100, minutes: 999)
        try context.saveTrainingChanges()
        for _ in 0..<100 { if try await store.step(lease: lease).complete { break } }
        let after = try await stats()
        XCTAssertEqual(baseline, after, "Simulation details do not participate in formal training statistics")
        let monthly = try await TrainingAnalyticsRead.monthly(store: store, lease: lease,
            generation: TrainingReadCommit.generation(in: container), scope: scope, interval: range)
        XCTAssertEqual(monthly.value.durationMinutes, 12)
        XCTAssertEqual(monthly.unreadableRecordCount, 1)
        XCTAssertNil(missing.sourcePayloadSnapshot)
        XCTAssertEqual(missing.totalDurationMinutes, 999)
    }
}
