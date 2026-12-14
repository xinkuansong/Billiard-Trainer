import XCTest
import SwiftData
@testable import CuePhys

final class CueLanguageTests: XCTestCase {
    func testPreferenceOrderAndDisabledLanguages() {
        let enabled = Set(CueLanguage.allCases)
        let cases: [([String], CueLanguage)] = [
            (["zh-Hant-CN"], .traditional), (["zh-Hans-HK"], .simplified),
            (["zh_HK"], .traditional), (["zh-TW"], .traditional), (["zh-MO"], .traditional),
            (["zh-CN"], .simplified), (["zh-SG"], .simplified), (["zh"], .simplified),
            (["ja", "zh-TW", "en"], .traditional), (["ar","en-US","zh"], .english),
            (["fr"], .english), ([], .english)
        ]
        for (preferences, expected) in cases {
            XCTAssertEqual(CueLanguage.resolve("system", preferred: preferences, enabled: enabled), expected)
        }
        for language in enabled {
            XCTAssertEqual(CueLanguage.resolve(language.rawValue, preferred: ["de"], enabled: enabled), language)
        }
        XCTAssertEqual(CueLanguage.resolve("en", preferred: ["en","zh-HK"], enabled: [.traditional,.simplified]), .traditional)
        XCTAssertEqual(CueLanguage.resolve("unknown", preferred: ["en"], enabled: [.simplified]), .simplified)
    }

    func testSystemOrderAndPreferenceRecovery() {
        let enabled = Set(CueLanguage.allCases)
        let preferences = ["fr-CA", "zh_HK", "en-US"]
        var diagnostics: [String] = []
        let saved = CueLanguage.english.rawValue
        XCTAssertEqual(CueLanguage.resolve(saved, preferred: preferences, enabled: [.traditional, .simplified],
                                           report: { diagnostics.append($0) }), .traditional)
        XCTAssertEqual(CueLanguage.resolve(saved, preferred: preferences, enabled: enabled,
                                           report: { diagnostics.append($0) }), .english)
        XCTAssertEqual(CueLanguage.resolve("private-legacy-value", preferred: preferences, enabled: enabled,
                                           report: { diagnostics.append($0) }), .traditional)
        XCTAssertEqual(CueLanguage.resolve(CueLanguage.system, preferred: ["en-US", "zh-TW"], enabled: enabled,
                                           report: { diagnostics.append($0) }), .english)
        #if DEBUG
        XCTAssertEqual(diagnostics, ["app.language.v1: disabled en, using zh-Hant",
                                     "app.language.v1: unknown, using zh-Hant"])
        #else
        XCTAssertTrue(diagnostics.isEmpty)
        XCTAssertEqual(CueLanguage.resolve(saved, preferred: preferences), .simplified)
        #endif

        XCTAssertEqual(CueLanguage.resolve("system", preferred: ["zh-CN-u-rg-hkzzzz"], enabled: enabled), .simplified)
        XCTAssertEqual(CueLanguage.resolve("system", preferred: ["zh-Hant-HK", "en"], enabled: [.english, .simplified]), .english)
        XCTAssertEqual(CueLanguage.resolve("system", preferred: ["fr"], enabled: [.simplified, .traditional]), .simplified)
        XCTAssertEqual(CueLanguage.resolve("system", preferred: [], enabled: [.traditional]), .traditional)
        XCTAssertEqual(CueLanguage.resolve("system", preferred: [], enabled: []), .simplified)
    }

    #if DEBUG
    func testPilotSwappedTableDoesNotDisableTheOtherLanguage() throws {
        let valid = CueLanguage.translations
        for (incorrect, other) in [("en", "zh-Hant"), ("zh-Hant", "en")] {
            var sample = valid
            sample[incorrect] = valid[other]
            let data = try JSONEncoder().encode(sample)
            var log = [String]()
            let result = CueLanguage.loadTranslations(read: { data }, report: { log.append($0) })
            XCTAssertEqual(log, ["CueLanguagePilot.json/\(incorrect): wrong locale"])
            XCTAssertNil(result[incorrect])
            XCTAssertEqual(result[other], valid[other])
        }
    }

    func testGroupedLanguageRequiresEveryUsedKey() {
        let en = CueLanguage.english
        let required: [CueLanguage.Key] = [.restEnded, .restBetweenSets, .restRemainingProgress]
        XCTAssertEqual(en.presentationLanguage(requiring: required), en)
        for key in required {
            var tables = CueLanguage.translations
            tables["en"]?.removeValue(forKey: key.rawValue)
            XCTAssertEqual(en.presentationLanguage(requiring: required, in: tables), .simplified)
            XCTAssertEqual(CueLanguage.traditional.presentationLanguage(requiring: required, in: tables), .traditional)
        }
        XCTAssertEqual(en.weeklyLanguage(goal: 3, streak: 1), en)
        XCTAssertEqual(en.weeklyLanguage(goal: 1, streak: nil), en)
    }

    func testPilotDuplicatesAreScopedToTheirEntryOrLocale() throws {
        let fixture = #"{"en":{"language":"old","langu\u0061ge":"new","general":"a \"key\": {x}","automatic":"Auto"},"zh-Hant":{"language":"語言"}}"#
        var log = [String]()
        let result = CueLanguage.loadTranslations(read: { Data(fixture.utf8) }, report: { log.append($0) })
        XCTAssertTrue(log.contains("CueLanguagePilot.json/en/language: duplicate key"))
        XCTAssertNil(result["en"]?["language"])
        XCTAssertEqual(result["en"]?["automatic"], "Auto")
        XCTAssertEqual(result["zh-Hant"]?["language"], "語言")
        let repeated = #"{"en":{},"\u0065n":{"language":"English"},"zh-Hant":{"language":"語言"}}"#
        let duplicate = CueLanguage.loadTranslations(read: { Data(repeated.utf8) }, report: { log.append($0) })
        XCTAssertTrue(log.contains("CueLanguagePilot.json/en: duplicate table"))
        XCTAssertNil(duplicate["en"])
        XCTAssertEqual(duplicate["zh-Hant"]?["language"], "語言")
    }

    func testPilotControlCharactersAndBrokenPercent_preserveReadableSiblings() throws {
        let fixture = #"{"en":{"general":"\uFE0F","homeWeek":"\u034f","automatic":"Au\u0000to","language":"A \"key\": text","tutorialZoom":"Zoom {count}%+d","training":"｛count｝","homeDaysOne":"{count} day ％d","homeOK":"\u0301"}}"#
        let result = CueLanguage.loadTranslations(read: { Data(fixture.utf8) }, report: { _ in })
        XCTAssertEqual(result["en"], ["language": "A \"key\": text"])
    }

    func testPilotRejectsOnlyDamagedEntriesAndReportsPaths() throws {
        var english: [String: Any] = try XCTUnwrap(CueLanguage.translations["en"])
        english.removeValue(forKey: "language")
        english["automatic"] = " \t\n　"
        english["general"] = 3
        english["setsOther"] = "sets"
        english["setsOne"] = "{count} {count} set"
        english["trainingTime"] = "Time {timestamp}"
        english["trainingDay"] = "{date} }"
        english["drillCountOne"] = "{count} drill %@"
        english["preview"] = "{count}"
        english["drillProgress"] = "Of {count} drills, this is drill {index}"
        let traditional = try XCTUnwrap(CueLanguage.translations["zh-Hant"])
        let data = try JSONSerialization.data(withJSONObject: ["en": english, "zh-Hant": traditional])
        var diagnostics: [String] = []
        let tables = CueLanguage.loadTranslations(read: { data }, report: { diagnostics.append($0) })

        let rejected: [CueLanguage.Key] = [.language, .automatic, .general, .setsOne, .setsOther, .trainingTime,
                                           .trainingDay, .drillCountOne, .preview]
        XCTAssertEqual(diagnostics.count, rejected.count)
        for key in rejected {
            XCTAssertTrue(diagnostics.contains { $0.hasPrefix("CueLanguagePilot.json/en/\(key.rawValue):") })
            XCTAssertNil(tables["en"]?[key.rawValue])
            XCTAssertEqual(CueLanguage.english.text(key, in: tables), CueLanguage.simplified.text(key))
        }
        XCTAssertEqual(tables["zh-Hant"], traditional)
        XCTAssertEqual(CueLanguage.english.text(.drillProgress, in: tables), "Of {count} drills, this is drill {index}")
        XCTAssertEqual(CueLanguage.english.text(.tutorialZoom, in: tables), "Zoom {count}%")
    }

    func testMissingOrWrongLocaleLeavesOtherTableIntact() throws {
        let english = try XCTUnwrap(CueLanguage.translations["en"])
        for input: [String: Any] in [["en": english], ["en": english, "zh-Hant": []]] {
            let data = try JSONSerialization.data(withJSONObject: input)
            var diagnostics: [String] = []
            let tables = CueLanguage.loadTranslations(read: { data }, report: { diagnostics.append($0) })
            XCTAssertEqual(diagnostics, ["CueLanguagePilot.json/zh-Hant: missing or invalid table"])
            XCTAssertEqual(tables["en"], english)
            XCTAssertEqual(CueLanguage.traditional.text(.language, in: tables), "语言")
        }
    }

    func testUnreadableOrCorruptPilotFallsBackForBothLanguages() {
        let reads: [() throws -> Data] = [
            { throw CocoaError(.fileNoSuchFile) }, { Data("{".utf8) }, { Data("[]".utf8) }
        ]
        for read in reads {
            var diagnostics: [String] = []
            let tables = CueLanguage.loadTranslations(read: read, report: { diagnostics.append($0) })
            XCTAssertEqual(diagnostics.count, 1)
            XCTAssertTrue(diagnostics.first?.hasPrefix("CueLanguagePilot.json:") == true)
            XCTAssertTrue(tables.isEmpty)
            for language in [CueLanguage.traditional, .english] {
                for key in CueLanguage.Key.allCases {
                    let fallback = language.text(key, in: tables)
                    XCTAssertEqual(fallback, CueLanguage.simplified.text(key))
                    XCTAssertFalse(fallback.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
    #endif

    func testPackagedStrings() throws {
        #if DEBUG
        let url = try XCTUnwrap(Bundle.main.url(forResource: "CueLanguagePilot", withExtension: "json"))
        let raw = try JSONDecoder().decode(CueLanguage.Tables.self, from: Data(contentsOf: url))
        XCTAssertEqual(CueLanguage.translations, raw)
        for language in [CueLanguage.traditional, .english] {
            let table = try XCTUnwrap(CueLanguage.translations[language.rawValue])
            XCTAssertEqual(Set(table.keys), Set(CueLanguage.Key.allCases.map(\.rawValue)))
            for key in CueLanguage.Key.allCases {
                XCTAssertFalse(language.text(key).isEmpty)
                XCTAssertEqual(language.text(key), table[key.rawValue])
            }
        }
        XCTAssertEqual(CueLanguage.simplified.text(.language), "语言")
        XCTAssertEqual(CueLanguage.traditional.text(.language), "語言")
        XCTAssertEqual(CueLanguage.english.text(.language), "Language")
        XCTAssertEqual(CueLanguage.simplified.tutorialZoom(percent: 100), "缩放 100%")
        XCTAssertEqual(CueLanguage.traditional.tutorialZoom(percent: 125), "縮放 125%")
        XCTAssertEqual(CueLanguage.english.tutorialZoom(percent: 200), "Zoom 200%")
        XCTAssertEqual(CueLanguage.english.sets(1), "1 set")
        XCTAssertEqual(CueLanguage.english.sets(2), "2 sets")
        XCTAssertEqual(CueLanguage.traditional.sets(7), "7 組")
        XCTAssertEqual(CueLanguage.english.shots(1), "1 shot")
        XCTAssertEqual(CueLanguage.english.shots(105), "105 shots")
        XCTAssertEqual(CueLanguage.traditional.shots(15), "15 球")
        XCTAssertEqual(CueLanguage.simplified.sets(7), "7 组")
        #else
        XCTAssertNil(Bundle.main.url(forResource: "CueLanguagePilot", withExtension: "json"))
        XCTAssertEqual(CueLanguage.available, [.simplified])
        #endif
    }

    func testTemplateCountsAndEditLabels() {
        XCTAssertEqual(CueLanguage.simplified.practiceCountLabel(3), "已练 3 次")
        #if DEBUG
        XCTAssertEqual(CueLanguage.traditional.practiceCountLabel(3), "已練習 3 次")
        XCTAssertEqual(CueLanguage.english.practiceCountLabel(1), "Practiced 1 time")
        XCTAssertEqual(CueLanguage.english.practiceCountLabel(3), "Practiced 3 times")
        XCTAssertEqual(CueLanguage.english.text(.homeTemplateEmpty), "No drills yet")
        XCTAssertEqual(CueLanguage.traditional.text(.homeEditTemplate), "編輯範本，{title}")
        #endif
    }

    func testHomeWeekOrderLoadingAndProgressCounts() {
        let zh = CueLanguage.simplified
        XCTAssertEqual(zh.homeWeekdays, ["一", "二", "三", "四", "五", "六", "日"])
        XCTAssertEqual(zh.homeGoal(trained: nil, goal: 3), "— / 3 天")
        XCTAssertEqual(zh.homeGoal(trained: 0, goal: 3), "0 / 3 天")
        XCTAssertEqual(zh.homeCompleted(0, total: 2), "已完成 0 / 2 动作")
        #if DEBUG
        let tw = CueLanguage.traditional
        XCTAssertEqual(tw.homeWeekdays, zh.homeWeekdays)
        XCTAssertEqual(tw.homeCompleted(1, total: 2), "已完成 1 / 2 個練習")
        XCTAssertEqual(tw.text(.homeRunout), "每日清檯")
        XCTAssertEqual(tw.countText(.homeRunoutDrill, 4), "4 顆球練習")
        let en = CueLanguage.english
        XCTAssertEqual(en.homeWeekdays, ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"])
        XCTAssertEqual(en.homeGoal(trained: 0, goal: 1), "0 / 1 day")
        XCTAssertEqual(en.homeGoal(trained: 1, goal: 3), "1 / 3 days")
        XCTAssertEqual(en.homeDays(nil), "— days")
        XCTAssertEqual(en.homeDays(0), "0 days")
        XCTAssertEqual(en.homeDays(1), "1 day")
        XCTAssertEqual(en.homeDays(10), "10 days")
        XCTAssertEqual(en.homeCompleted(0, total: 1), "0 / 1 drill completed")
        XCTAssertEqual(en.homeCompleted(1, total: 2), "1 / 2 drills completed")
        XCTAssertEqual(en.countText(.homeEstimate, 70), "Est. 70 min")
        XCTAssertEqual(en.text(.homeRunout), "Daily Runout")
        XCTAssertEqual(en.countText(.homeRunoutDrill, 6), "6-ball drill")
        #else
        XCTAssertEqual(CueLanguage.english.homeWeekdays, zh.homeWeekdays)
        XCTAssertEqual(CueLanguage.traditional.text(.homeRunout), "每日清台")
        #endif
    }

    func testTrainingProgressAndTimerLabels() {
        let original = CueLanguage.simplified
        XCTAssertEqual(original.drillCount(2), "共 2 项")
        XCTAssertEqual(original.progress(.drillProgress, index: 1, count: 2), "第 1 项，共 2 项")
        XCTAssertEqual(original.restAction(expand: false, seconds: 1), "跳过休息 1秒")
        #if DEBUG
        let en = CueLanguage.english
        XCTAssertEqual(en.drillCount(1), "1 drill")
        XCTAssertEqual(en.drillCount(2), "2 drills")
        XCTAssertEqual(en.progress(.drillProgress, index: 2, count: 9), "Drill 2 of 9")
        XCTAssertEqual(en.progress(.layoutProgress, index: 2, count: 3), "Layout 2 of 3")
        XCTAssertEqual(en.run(10), "Run 10")
        XCTAssertEqual(en.progress(.shotProgress, index: 10, count: 12), "Shot 10 of 12")
        XCTAssertEqual(en.text(.pauseTimer), "Pause timer")
        XCTAssertEqual(en.text(.resumeTimer), "Resume timer")
        XCTAssertEqual(en.timeLabel(.trainingTime, time: "1:01:07"), "Training time 1:01:07")
        XCTAssertEqual(en.restAction(expand: true, seconds: 1), "Expand rest timer, 1 second")
        XCTAssertEqual(en.restAction(expand: false, seconds: 30), "Skip rest, 30 seconds")
        XCTAssertEqual(CueLanguage.traditional.restAction(expand: true, seconds: 5), "展開組間休息 5秒")
        #endif
    }

    @MainActor
    func testRealLessonRetainsUnsubmittedScoreAndSavesOneChineseSnapshot() async throws {
        let ownerContext = CurrentOwnerContext.shared
        let previous = ownerContext.ownerKey
        let owner = "guest:i18n-test"
        ownerContext.setOwnerKey(owner)
        defer { ownerContext.setOwnerKey(previous) }
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        let access = ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false })
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: "plan_beginner"))
        let lesson = try XCTUnwrap(plan.lessons.first { $0.id == "plan_beginner.stage03.lesson01" })
        let active = UserActivePlan(planId: plan.id, ownerKey: owner)
        active.currentLessonId = lesson.id
        context.insert(active)
        let added = try TodayTrainingScheduleService(context: context, access: access)
            .addOfficialLessons(plan: plan, lessonIDs: [lesson.id], activePlan: active)
        let item: TodayScheduleItem
        switch try XCTUnwrap(added.first) {
        case .added(let value): item = value
        case .alreadyPresent: return XCTFail("Expected a fresh queue")
        }
        let block = try ScheduledTrainingBlock(item: item)
        let vm = ActiveTrainingViewModel(mode: .scheduled(block), access: access)
        defer { vm.cleanup() }
        await vm.loadDrills()
        XCTAssertEqual(vm.drills.map(\.drillId), ["drill_c001", "drill_c010"])
        guard vm.drillSetsData.map(\.count) == [5, 7] else { return XCTFail("Unexpected dose") }
        vm.currentDrillIndex = 1
        vm.showingOverview = false
        vm.drillSetsData[1][0].madeBalls = 2
        vm.drillNotes[1] = "慢 slow"
        XCTAssertEqual(vm.currentSetProgressText, "第 1/7 杆")
        #if DEBUG
        XCTAssertEqual(vm.currentSetProgressText(language: .traditional), "第 1/7 桿")
        XCTAssertEqual(vm.currentSetProgressText(language: .english), "Shot 1 of 7")
        XCTAssertEqual(vm.currentSetProgressText, "第 1/7 杆")
        #endif
        vm.startTimer()
        let router = AppRouter()
        for running in [true, false] {
            if !running { vm.pauseTimer() }
            let elapsed = vm.elapsedSeconds
            router.minimizeTraining(vm)
            router.onTrainingDismissed()
            router.switchTab(.profile)
            router.resumeMinimizedTraining()
            XCTAssertTrue(router.activeTrainingVM === vm)
            await vm.loadDrills()
            XCTAssertEqual(vm.currentDrillIndex, 1)
            XCTAssertEqual(vm.isTimerRunning, running)
            XCTAssertGreaterThanOrEqual(vm.elapsedSeconds, elapsed)
            XCTAssertEqual(vm.drillSetsData[1][0].madeBalls, 2)
            XCTAssertEqual(vm.drillSetsData[1][0].targetBalls, 15)
            XCTAssertFalse(vm.drillSetsData[1][0].isCompleted)
            XCTAssertEqual(vm.drillNotes[1], "慢 slow")
        }
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TrainingSession>()), 0)
        XCTAssertEqual(vm.totalSets, 12)
        XCTAssertEqual(vm.totalBallsMade, 2)
        // Summary ranks by success rate. Persisted history retains training order.
        let ranked = vm.drillSummaries
        XCTAssertEqual(ranked.map(\.drillId), ["drill_c010", "drill_c001"])
        XCTAssertEqual(ranked.map(\.totalBallsPossible), [105, 50])
        XCTAssertEqual(ranked.map(\.totalBallsMade), [2, 0])
        XCTAssertEqual(vm.overallSuccessRate, 2.0 / 155.0, accuracy: 1e-10)
        vm.endTraining()
        vm.trainingNote = "整课 session"
        await vm.saveTraining(context: context)
        XCTAssertTrue(vm.didSaveSuccessfully, vm.saveError ?? "")
        await vm.saveTraining(context: context)
        let reader = ModelContext(container)
        let sessions = try reader.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions.count, 1)
        let saved = try XCTUnwrap(sessions.first)
        XCTAssertEqual(saved.lessonId, lesson.id)
        let entry = try XCTUnwrap(saved.drillEntries.first { $0.drillId == "drill_c010" })
        XCTAssertEqual(entry.drillNameZh, "定杆停点")
        XCTAssertEqual(entry.note, "慢 slow")
        XCTAssertEqual(entry.sets.first { $0.setNumber == 1 }?.madeBalls, 2)
        XCTAssertEqual(saved.sourceTitleSnapshot, block.sourceTitle)
        XCTAssertEqual(saved.sourcePayloadSnapshot, block.payloadSnapshot)
        var draft = TrainingDataDraft(session: saved)
        let i = try XCTUnwrap(draft.entries.firstIndex { $0.drillId == "drill_c010" })
        let j = try XCTUnwrap(draft.entries[i].sets.firstIndex { $0.setNumber == 1 })
        draft.entries[i].sets[j].madeText = "16"
        XCTAssertThrowsError(try draft.apply(to: saved))
        XCTAssertEqual(entry.sets.first { $0.setNumber == 1 }?.madeBalls, 2)
        draft.entries[i].sets[j].madeText = "4"
        try draft.apply(to: saved)
        try reader.save()
        let reopened = ModelContext(container)
        let records = try reopened.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(records.count, 1)
        let edited = try XCTUnwrap(records.first)
        let data = try JSONEncoder().encode(TrainingSessionDTO(from: edited))
        let dto = try JSONDecoder().decode(TrainingSessionDTO.self, from: data)
        XCTAssertEqual(dto.sourcePayloadSnapshot, block.payloadSnapshot)
        XCTAssertEqual(dto.sourceTitleSnapshot, block.sourceTitle)
        XCTAssertEqual(dto.lessonId, lesson.id)
        XCTAssertEqual(dto.note, "整课 session")
        let entries = dto.drillEntries.sorted { $0.orderIndex < $1.orderIndex }
        XCTAssertEqual(entries.map(\.drillId), ["drill_c001", "drill_c010"])
        let focus = try XCTUnwrap(entries.last)
        XCTAssertEqual(focus.drillNameZh, "定杆停点")
        XCTAssertEqual(focus.note, "慢 slow")
        XCTAssertEqual(focus.criteriaText, entry.criteriaText)
        XCTAssertEqual(focus.sets.first { $0.setNumber == 1 }?.madeBalls, 4)
        XCTAssertEqual(focus.sets.reduce(0) { $0 + $1.targetBalls }, 105)
        let sets = entries.flatMap(\.sets)
        XCTAssertEqual(sets.count, 12)
        XCTAssertTrue(sets.allSatisfy { $0.unitLabel == "球" })
        XCTAssertEqual(sets.reduce(0) { $0 + $1.madeBalls }, 4)
        XCTAssertEqual(sets.reduce(0) { $0 + $1.targetBalls }, 155)
    }

    @MainActor
    func testDetailAndEditorKeepTrainingOrderAndLegacyTies() {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = ModelContext(container)
        let session = TrainingSession()
        let focus = DrillEntry(drillId: "drill_c010", drillNameZh: "定杆停点", orderIndex: 1)
        let warmup = DrillEntry(drillId: "drill_c001", drillNameZh: "热身", orderIndex: 0)
        context.insert(session)
        context.insert(focus)
        context.insert(warmup)
        session.drillEntries = [focus, warmup]
        XCTAssertEqual(session.historyEntriesInTrainingOrder.map(\.id), [warmup.id, focus.id])
        XCTAssertEqual(TrainingDataDraft(session: session).entries.map(\.id), [warmup.id, focus.id])
        focus.orderIndex = 0
        let original = session.drillEntries.map(\.id)
        XCTAssertEqual(session.historyEntriesInTrainingOrder.map(\.id), original)
        XCTAssertEqual(TrainingDataDraft(session: session).entries.map(\.id), original)
    }

    func testRestActivityLegacyStateAndUnsupportedLanguageUseOriginalName() throws {
        let old = Data(#"{"endDate":123,"totalSeconds":40}"#.utf8)
        var state = try JSONDecoder().decode(RestTimerAttributes.ContentState.self, from: old)
        XCTAssertEqual(state.endDate, Date(timeIntervalSinceReferenceDate: 123))
        XCTAssertEqual(state.totalSeconds, 40)
        XCTAssertEqual(state.title(expired: false), "组间休息")
        XCTAssertEqual(state.title(expired: true), "休息结束")
        XCTAssertEqual(state.drillName(original: "原版训练"), "原版训练")
        state.languageCode = "xx"
        state.displayDrillName = "Old translation"
        XCTAssertEqual(state.language, .simplified)
        XCTAssertEqual(state.drillName(original: "原版训练"), "原版训练")
        state.languageCode = "en"
        for value in ["", " \n "] {
            state.displayDrillName = value
            XCTAssertEqual(state.drillName(original: "原版训练"), "原版训练")
        }
        state.displayDrillName = "Stop Shots"
        let current = try JSONDecoder().decode(RestTimerAttributes.ContentState.self, from: JSONEncoder().encode(state))
        XCTAssertEqual(state, current)
        #if DEBUG
        XCTAssertEqual(current.title(expired: false), "Rest break")
        XCTAssertEqual(current.title(expired: true), "Rest over")
        XCTAssertEqual(current.drillName(original: "定杆停点"), "Stop Shots")
        #else
        XCTAssertEqual(current.language, .simplified)
        XCTAssertEqual(current.drillName(original: "定杆停点"), "定杆停点")
        #endif
    }

    @MainActor
    private final class RestLanguageRecorder: RestTimerLiveActivityManaging {
        var starts: [(String, RestTimerAttributes.ContentState)] = []
        var updates: [RestTimerAttributes.ContentState] = []
        var ends = 0
        var music: [Bool] = []
        var reminders: [Date] = []
        var prompts = 0
        var refreshes: [CueLanguage] = []
        var cancellations = 0
        func startActivity(drillName: String, state: RestTimerAttributes.ContentState) {
            starts.append((drillName, state))
        }
        func updateActivity(state: RestTimerAttributes.ContentState) { updates.append(state) }
        func endActivity() { ends += 1 }
        func setMusicResting(_ resting: Bool) { music.append(resting) }
        func scheduleReminder(at end: Date, requestPermission: Bool) {
            reminders.append(end)
            if requestPermission { prompts += 1 }
        }
        func refreshReminderLanguage(_ language: CueLanguage) { refreshes.append(language) }
        func cancelReminder() { cancellations += 1 }
    }

    #if DEBUG
    @MainActor
    func testRestLanguageRefreshKeepsOriginalDrillDeadlineAndMinimizedSession() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        let access = ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false })
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: "plan_beginner"))
        let lesson = try XCTUnwrap(plan.lessons.first { $0.id == "plan_beginner.stage03.lesson01" })
        let active = UserActivePlan(planId: plan.id, ownerKey: CurrentOwnerContext.shared.ownerKey)
        active.currentLessonId = lesson.id
        context.insert(active)
        let added = try TodayTrainingScheduleService(context: context, access: access)
            .addOfficialLessons(plan: plan, lessonIDs: [lesson.id], activePlan: active)
        guard case .added(let item) = try XCTUnwrap(added.first) else { return XCTFail("Expected a new lesson") }
        let block = try ScheduledTrainingBlock(item: item)
        let recorder = RestLanguageRecorder()
        let vm = ActiveTrainingViewModel(mode: .scheduled(block), liveActivityManager: recorder, access: access)
        defer { vm.cleanup() }
        await vm.loadDrills()
        XCTAssertEqual(vm.drills.map(\.drillId), ["drill_c001", "drill_c010"])
        vm.currentDrillIndex = 1
        vm.restDuration = 120
        vm.startRestTimer(requestNotificationPermission: true)
        let (original, initial) = try XCTUnwrap(recorder.starts.first)
        XCTAssertEqual(original, "定杆停点")
        XCTAssertEqual(initial.language, CueLanguage.current)
        XCTAssertEqual(initial.drillName(original: original), CueLanguage.current.text(.stopShots))
        vm.minimizeRestOverlay()
        let router = AppRouter()
        router.minimizeTraining(vm)
        router.switchTab(.profile)
        vm.currentDrillIndex = 0
        let remaining = vm.restSecondsRemaining
        let first: CueLanguage = initial.language == .english ? .traditional : .english
        let second: CueLanguage = first == .traditional ? .english : .traditional
        for language in [first, first, second] {
            router.minimizedTrainingVM?.restLanguageChanged(language)
        }
        XCTAssertEqual(recorder.updates.map(\.language), [first, second])
        XCTAssertEqual(recorder.refreshes, [first, second])
        for state in recorder.updates {
            XCTAssertEqual(state.totalSeconds, 120)
            XCTAssertEqual(state.endDate, initial.endDate)
            XCTAssertEqual(state.drillName(original: original), state.language == .english ? "Stop Shots" : "定桿停點")
        }
        XCTAssertEqual(vm.restSecondsRemaining, remaining)
        XCTAssertTrue(vm.showsMinimizedRestChip)
        XCTAssertEqual(recorder.reminders, [initial.endDate])
        XCTAssertEqual(recorder.prompts, 1)
        XCTAssertEqual(recorder.cancellations, 0)
        XCTAssertEqual(recorder.music, [true])
        vm.addRestTime(30)
        let extended = try XCTUnwrap(recorder.updates.last)
        XCTAssertEqual(extended.language, second)
        XCTAssertEqual(extended.drillName(original: original), second.text(.stopShots))
        XCTAssertEqual(extended.totalSeconds, 150)
        XCTAssertEqual(extended.endDate, initial.endDate.addingTimeInterval(30))
        vm.restLanguageChanged(.simplified)
        let restored = try XCTUnwrap(recorder.updates.last)
        XCTAssertEqual(restored.drillName(original: original), original)
        XCTAssertEqual(restored.endDate, extended.endDate)
        XCTAssertEqual(recorder.starts.count, 1)
        XCTAssertEqual(recorder.ends, 0)
        vm.skipRestTimer()
        vm.restLanguageChanged(.english)
        XCTAssertEqual(recorder.updates.count, 4)
        XCTAssertEqual(recorder.ends, 1)
        XCTAssertEqual(recorder.cancellations, 1)
        XCTAssertEqual(recorder.prompts, 1)
        XCTAssertEqual(recorder.music, [true, false])
        XCTAssertEqual(recorder.reminders, [initial.endDate, extended.endDate])
    }
    #endif

    @MainActor
    func testFreeRestRetainsUserTextEvenWhenItMatchesAnOfficialTitle() throws {
        for original in ["定杆停点", "我的球形 · Slow ②"] {
            let recorder = RestLanguageRecorder()
            let vm = ActiveTrainingViewModel(mode: .free, liveActivityManager: recorder)
            defer { vm.cleanup() }
            vm.drills = [ActiveDrill(drillId: "drill_c010", nameZh: original, sets: 1, ballsPerSet: 10)]
            vm.startRestTimer()
            XCTAssertEqual(recorder.starts.first?.0, original)
            let target: CueLanguage = CueLanguage.current == .english ? .traditional : .english
            vm.restLanguageChanged(target)
            let updated = try XCTUnwrap(recorder.updates.last)
            XCTAssertEqual(updated.drillName(original: original), original)
        }
    }

    func testSaveErrorsFollowPresentationLanguage() {
        let failure = ActiveTrainingViewModel.SaveFailure.message(.trainingOwnerSave)
        XCTAssertEqual(failure.text(in: .simplified), "账号已切换，不能保存到其他账号")
        #if DEBUG
        XCTAssertTrue(failure.text(in: .english).contains("another account"))
        XCTAssertTrue(failure.text(in: .traditional).contains("帳號"))
        #endif
        XCTAssertEqual(ActiveTrainingViewModel.SaveFailure.underlying("original").text(in: .english), "original")
    }
}
