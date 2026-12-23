@main struct ArchiveProbe {
    static func require(_ ok:Bool, _ line:Int = #line) {
        if !ok { print("FAIL generated main.swift line",line); exit(1) }
    }

    @MainActor static func main() throws {
        let stage = CommandLine.arguments[1], west = stage=="west"
        let iso = ISO8601DateFormatter()
        let start = iso.date(from:"2026-12-31T23:59:00+08:00")!
        let finish = start.addingTimeInterval(120)
        let sunday = iso.date(from:"2027-01-03T23:59:00+08:00")!
        let monday = sunday.addingTimeInterval(120)
        var cal = Calendar(identifier:.gregorian)
        cal.timeZone = TimeZone.current
        cal.firstWeekday = 2
        require(cal.timeZone.identifier == (west ? "America/Los_Angeles" : "Asia/Shanghai"))
        let schema = Schema([TrainingSession.self,DrillEntry.self,DrillSet.self,SyncPendingItem.self])
        func file(_ name:String) -> URL { URL(fileURLWithPath:name) }
        let config = ModelConfiguration(schema:schema,url:file("fixture.store"),cloudKitDatabase:.none)
        let db = try ModelContainer(for:schema,configurations:[config])
        let c = ModelContext(db)
        c.autosaveEnabled = false
        let defaults = UserDefaults(suiteName:UUID().uuidString)!
        func quota(_ now:Date) -> TrainingQuotaLedger {
            .init(namespace:"accuracy",defaults:defaults,now:{now},calendar:{cal},fileURL:file("quota"))
        }
        if stage == "write" {
            let clock = SimClock()
            clock.record = try JSONDecoder().decode(AccuracyPracticeRecord.self,from:Data(contentsOf:file("accuracy")))
            clock.sample(0); clock.sample(60); clock.phase = .summary; clock.sample(120)
            var r = clock.record!
            require(r.startedAt == start && r.updatedAt == finish && r.activeSeconds == 120)
            for attempt in r.attempts {
                require(try quota(start).reserve(attempt.questionID,limit:TrainingProject.accuracy.freeDailyLimit,premium:false))
                r.presentation!.accept(questionID:attempt.questionID,at:attempt.submittedAt,premium:false)
            }
            let repo = LocalAccuracyPracticeRepository(context:c)
            try repo.save(r)
            for receipt in r.presentation!.receipts.values { try quota(finish).accept(receipt) }
            require(try quota(start).used() == 3)
            let zero = ContinuousClock.now
            var instant = zero
            for (end,seconds) in [(finish,120),(sunday,180),(monday,240)] {
                let course = Course()
                course.trainingNow = {instant}
                course.startTimer()
                instant += .seconds(seconds)
                course.pauseTimer()
                typealias Draft = TrainingCompletionDraft
                let set = Draft.SetValue(number:1,target:15,made:4,formationToken:nil,formationName:nil,duration:seconds)
                let entry = Draft.Entry(drillID:"fixture",name:"sample",note:"",criteria:"",unit:"球",sets:[set])
                let draft = Draft(owner:"fixture",scheduledItemIDs:[],planID:nil,note:"",records:[
                    .init(provenance:nil,minutes:course.minutes(),entries:[entry],completesCourse:true)])
                draft.stage(c,end:end)
                try c.save()
            }
            let written = try c.fetch(FetchDescriptor<TrainingSession>(sortBy:[SortDescriptor(\.date)]))
            try JSONEncoder().encode(written.map(\.id)).write(to:file("ids"))
            return
        }
        let sessions = try c.fetch(FetchDescriptor<TrainingSession>(sortBy:[SortDescriptor(\.date)]))
        require(try JSONDecoder().decode([UUID].self,from:Data(contentsOf:file("ids"))) == sessions.map(\.id))
        let pending = try c.fetch(FetchDescriptor<SyncPendingItem>())
        require(sessions.count==4 && pending.count==4 && Set(sessions.map(\.id)) == Set(pending.map(\.entityId)))
        require(sessions.map(\.date) == [start,finish,sunday,monday])
        require(sessions.map(\.totalDurationMinutes) == [2,2,3,4])
        let rows = sessions.map { TrainingSummaryBuilder.build(TrainingSummarySource(session:$0,revision:UUID())) }
        require(rows.allSatisfy{$0.state == .recorded && $0.key.ownerKey=="fixture"})
        require(rows[0].simulation?.detail == "3题 · 进球 0")
        func rejected(_ id:UUID,_ owner:String,_ payload:Data) -> Bool {
            let source = TrainingSummarySource(key:.init(ownerKey:owner,id:id),revision:UUID(),
                kind:"simulatedAccuracy",date:start,durationMinutes:2,note:"",payloadVersion:1,payload:payload,
                cognitiveAnswers:[],origin:.init(),drills:[])
            return TrainingSummaryBuilder.build(source).state == .unreadable
        }
        let stored = sessions[0].sourcePayloadSnapshot!
        require(rejected(sessions[0].id,"fixture",Data(stored.prefix(30))))
        require(rejected(sessions[0].id,"other",stored))
        require(rejected(sessions[1].id,"fixture",stored))
        let recovered = try JSONDecoder().decode(AccuracyPracticeRecord.self,from:sessions[0].sourcePayloadSnapshot!)
        require(recovered.id == sessions[0].id && recovered.activeSeconds == 120 && recovered.questions.count==15)
        let receipts = recovered.presentation!.receipts
        require(Set(receipts.keys)==Set(recovered.attempts.map(\.questionID)) && receipts.count==3)
        for receipt in receipts.values { try quota(finish).accept(receipt) }
        require(try quota(start).used()==3)
        require(try quota(finish).used()==(west ? 3 : 0))
        print(stage,"PASS exact session IDs, pending IDs, truncated/foreign/ID mismatch rejected","quota start/end",try quota(start).used(),try quota(finish).used())
        let dates = west ? ["2026年12月31日","2026年12月31日","2027年1月3日","2027年1月3日"] :
                           ["2026年12月31日","2027年1月1日","2027年1月3日","2027年1月4日"]
        for (i,row) in rows.enumerated() {
            let date = row.historyDayDate.resolved(timeZone:cal.timeZone)
            require(date == sessions[i].reportingDate)
            let titles = CueLanguage.allCases.map{ Header(vm:.init(calendar:cal,selectedDate:date),language:$0).titles }
            require(titles[0][1].hasPrefix(dates[i]))
            require(titles.flatMap{$0}.allSatisfy{$0.contains(String(dates[i].prefix(4)))})
            print(i,row.kind,row.durationMinutes,titles)
        }
        for comp in [Calendar.Component.month,.year,.weekOfYear] {
            let week = comp == .weekOfYear
            let before = activity(rows,cal,comp,week ? sunday : start)
            let after = activity(rows,cal,comp,week ? monday : iso.date(from:"2027-01-05T00:00:00Z")!)
            print(comp,before,after)
            require(before == (week ? (west ? [11,2,0] : [7,3,0]) : (west ? [4,1,0] : [2,1,0])))
            require(after == (week ? (west ? [11,2,0] : [4,1,0]) : (west ? [7,1,0] : [9,3,0])))
        }
        let goal = TrainingGoalMetrics.progress(sessions,at:monday,calendar:cal,weeklyGoalDays:5)
        require(goal.daysTrainedThisWeek == (west ? 2 : 1))
        for range in StatisticsTimeRange.allCases {
            let x = stats(rows,cal,monday,range)
            let values = x.durationBars.map(\.minutes).filter{$0>0}
            require(x.totalDurationMinutes==9 && x.trainingDays==(west ? 2 : 3) && x.totalSets==3)
            let expectedBars = range == .week ? (west ? [2,7] : [2,3,4]) : (west && range == .year ? [2,7] : [9])
            require(values == expectedBars)
            print(range,"training",x.totalDurationMinutes,"days",x.trainingDays,"bars",values)
        }
    }
}
