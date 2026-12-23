import XCTest
import SwiftData
import SwiftUI
@testable import CuePhys

final class CueLanguageTests: XCTestCase {
    #if DEBUG
    func testOpeningPhaseUsesOnlyTheOfficialLabelAndPreservesLessonFallback() throws {
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: "plan_fullskill"))
        let lesson = try XCTUnwrap(plan.lessons.first)
        let opening = try XCTUnwrap(lesson.phases.first)
        let entry = BTPhaseEntry.from(opening)
        XCTAssertEqual(entry.typeKey, "ritual")
        XCTAssertEqual(entry.typeZh, "开场")
        XCTAssertFalse(opening.countsTowardSessionMinutes)
        XCTAssertEqual(opening.drills.map(\.drillId), ["drill_c023"])
        let labels: [(CueLanguage, String)] = [(.simplified, "开场"), (.traditional, "開場"), (.english, "Opening drill")]
        for (language, expected) in labels {
            XCTAssertEqual(language.openingPhaseLabel(entry.typeKey, title: entry.typeZh), expected)
            XCTAssertNil(language.openingPhaseLabel("warmup", title: "开场"))
            XCTAssertNil(language.openingPhaseLabel("legacy", title: "开场"))
            XCTAssertNil(language.openingPhaseLabel("ritual", title: "旧版开场"))
            XCTAssertNil(language.openingPhaseLabel("ritual", title: ""))
            let bundled = CuePlanText.resolve(planID: plan.id, language: language)
            XCTAssertFalse(bundled.isFallback)
            var translations: [String: String] = [:]
            if language != .simplified {
                let resource = "CuePlan-" + plan.id + "-" + language.rawValue
                let url = try XCTUnwrap(Bundle.main.url(forResource: resource, withExtension: "json"))
                let object = try JSONSerialization.jsonObject(with: Data(contentsOf: url))
                translations = try XCTUnwrap((object as? [String: Any])?["strings"] as? [String: String])
            }
            let missing = CuePlanText.loadRegistered(id: plan.id, language: language) { _ in
                throw CocoaError(.fileNoSuchFile)
            }
            XCTAssertEqual(missing.isFallback, language != .simplified)
            for (key, source) in [(lesson.id + "/title", lesson.title), ("description", plan.description)] {
                let expected = try language == .simplified ? source : XCTUnwrap(translations[key])
                if language != .simplified { XCTAssertNotEqual(expected, source) }
                XCTAssertEqual(bundled.text(key, fallback: source), expected)
                XCTAssertEqual(bundled.text(key, fallback: source + " edited"), source + " edited")
                XCTAssertEqual(missing.text(key, fallback: source), source)
            }
        }
    }

    func testPanelDismissalReadsAsASentenceWithoutChangingTheTitle() {
        let english = CueLanguage.english
        XCTAssertEqual(english.closePanelLabel(english.text(.spatialDetails)), "Close previous shot details")
        XCTAssertEqual(english.closePanelLabel(english.text(.tableRequirements)), "Close shot requirements")
        XCTAssertEqual(english.closePanelLabel(english.text(.tableScoreTitle)), "Close score details")
        XCTAssertEqual(english.text(.spatialDetails), "Previous shot details")
        XCTAssertEqual(CueLanguage.traditional.closePanelLabel(CueLanguage.traditional.text(.spatialDetails)), "關閉上一桿詳情")
        XCTAssertEqual(CueLanguage.simplified.closePanelLabel(CueLanguage.simplified.text(.spatialDetails)), "关闭上一杆详情")
    }

    func testPhotoPurposeInSystemLocalizationResources() throws {
        let key = "NSPhotoLibraryAddUsageDescription"
        let expected = [
            "zh-Hans": "将训练分享卡保存到相册",
            "zh-Hant": "將訓練分享卡儲存到相簿。",
            "en": "Save your training card to Photos."
        ]
        // Check each concrete .lproj. Bundle fallback could hide a missing translation.
        XCTAssertEqual(Bundle.main.infoDictionary?[key] as? String, expected["zh-Hans"])
        for (code, purpose) in expected {
            let folder = Bundle.main.bundleURL.appendingPathComponent(code + ".lproj")
            let localized = try XCTUnwrap(Bundle(url: folder))
            let message = localized.localizedString(forKey: key, value: "missing", table: "InfoPlist")
            XCTAssertEqual(message, purpose, code)
        }
    }

    func testSharedTrainingAllowance() {
        XCTAssertEqual(TrainingProject.multiBall.allowance(language: .english), "1 rack per day")
        XCTAssertEqual(TrainingProject.multiBall.allowance(remaining: 0, language: .english),
                       "0 racks left today across all 2D and 3D multi-ball modes.")
        XCTAssertEqual(TrainingProject.multiBall.allowance(remaining: 1, language: .simplified),
                       "今日剩余 1 局，2D与3D及所有多球玩法共用")
        XCTAssertEqual(TrainingProject.multiBall.allowance(remaining: 1, language: .traditional),
                       "今天剩餘 1 局，2D、3D 和所有多球玩法共用。")
        for project in TrainingProject.allCases where project != .multiBall {
            XCTAssertEqual(project.allowance(remaining: 0, language: .english), "0 questions left today")
            XCTAssertEqual(project.allowance(remaining: 1, language: .english), "1 question left today")
            XCTAssertEqual(project.allowance(remaining: 2, language: .traditional), "今天剩餘 2 題")
            XCTAssertEqual(project.allowance(remaining: 2, language: .simplified), "今日剩余 2 题")
        }
    }

    func test_legalLinks_allLanguagesIdentifyTheSamePublishedDocuments() {
        XCTAssertEqual(AppConfig.termsURL?.absoluteString, "https://youbilliards.com/legal/cuephys-terms/")
        XCTAssertEqual(AppConfig.privacyURL?.absoluteString, "https://youbilliards.com/legal/cuephys-privacy/")
        let cases: [(CueLanguage, String, String)] = [
            (.simplified, "用户协议", "隐私政策"),
            (.traditional, "使用者條款", "隱私權政策"),
            (.english, "User Agreement", "Privacy Policy")
        ]
        for (language, agreement, privacy) in cases {
            XCTAssertEqual(language.text(.aboutTerms), agreement)
            XCTAssertEqual(language.text(.proTerms), agreement)
            XCTAssertEqual(language.text(.proPrivacy), privacy)
            XCTAssertEqual(language.text(.loginTerms), language == .english ? agreement : "《\(agreement)》")
            XCTAssertEqual(language.text(.loginPrivacy), language == .english ? privacy : "《\(privacy)》")
        }
    }

    func testStatisticsPreserveUnitOrderAndCounts() {
        var score = CategorySuccessRate(id: "old", nameZh: "旧分类", rate: 1, totalSets: 1,
                                        made: 1, target: 1, units: ["局"])
        XCTAssertEqual(CueLanguage.english.statsScore(score), "1/1 rack")
        score.target = 3
        score.units = ["球", "局", "次", "user"]
        XCTAssertEqual(CueLanguage.english.statsScore(score), "1/3 user/racks/attempts/balls")
        for language in [CueLanguage.simplified, .traditional] {
            XCTAssertEqual(language.statsScore(score), score.countSummary)
        }
        XCTAssertEqual(CueLanguage.english.statsBreakdown(days: 1, minutes: 3), "1 day · 3 min")
        XCTAssertEqual(CueLanguage.english.statsBreakdown(days: 2, minutes: 2164), "2 days · 2164 min")
        XCTAssertEqual(StatisticsTimeRange.allCases.map(CueLanguage.english.statsRange), ["Week", "Month", "Year"])
        XCTAssertEqual(StatisticsTimeRange.allCases.map(\.rawValue), ["周", "月", "年"])
    }

    private struct DeviceLanguageProbe: View {
        @Environment(\.cueLanguage) private var language
        let read: (CueLanguage) -> Void

        var body: some View {
            let _ = read(language)
            Color.clear.frame(width: 4, height: 4)
        }
    }

    @MainActor
    func testLegacyDevicePreferencesSurviveLanguageEnvironmentRebuilds() throws {
        let suite = "CueLanguageTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        // Keys and raw values as written by an installation without the language picker.
        defaults.set(false, forKey: "soundEffectsEnabled")
        defaults.set(true, forKey: "backgroundMusicEnabled")
        defaults.set("koi", forKey: "cueStyle.v1")
        let owner = CurrentOwnerContext(defaults: defaults)
        let guest = owner.ownerKey
        let automatic = CueLanguage.resolve(CueLanguage.system, preferred: Locale.preferredLanguages)

        // Recreate the actual root modifier for each read. No live app view,
        // reminder refresh, or global defaults store participates in the switch.
        func check(_ raw: String?, _ expected: CueLanguage) throws {
            let store = try XCTUnwrap(UserDefaults(suiteName: suite))
            let preferences = UserPreferences(defaults: store)
            var observed: CueLanguage?
            let root = DeviceLanguageProbe { observed = $0 }
                .id(owner.ownerKey)
                .modifier(CueLanguageEnvironment())
                .defaultAppStorage(store)
                .environment(AppRouter())
            let renderer = ImageRenderer(content: root)
            XCTAssertNotNil(renderer.uiImage)
            let actual = try XCTUnwrap(observed)
            XCTAssertEqual(actual, expected)
            XCTAssertFalse(preferences.soundEffectsEnabled)
            XCTAssertTrue(preferences.backgroundMusicEnabled)
            XCTAssertEqual(preferences.cueStyle, .koi)
            XCTAssertEqual(CueStyle.selected(in: store), .koi)
            let names: [CueLanguage: String] = [.simplified: "锦鲤", .traditional: "錦鯉", .english: "Koi"]
            XCTAssertEqual(preferences.cueStyle.displayName(in: actual), names[expected])
            let saved = try XCTUnwrap(store.persistentDomain(forName: suite))
            XCTAssertEqual(saved["app.language.v1"] as? String, raw)
            XCTAssertEqual(saved["soundEffectsEnabled"] as? Bool, false)
            XCTAssertEqual(saved["backgroundMusicEnabled"] as? Bool, true)
            XCTAssertEqual(saved["cueStyle.v1"] as? String, "koi")
        }

        try check(nil, automatic)
        defaults.set("old-unsupported", forKey: "app.language.v1")
        try check("old-unsupported", automatic)
        let selection = AppStorage(wrappedValue: CueLanguage.system, CueLanguage.preferenceKey, store: defaults)
        selection.wrappedValue = CueLanguage.english.rawValue
        try check("en", .english)
        owner.useAccount(userID: "isolated-language-test")
        XCTAssertNotEqual(owner.ownerKey, guest)
        try check("en", .english)
        selection.wrappedValue = CueLanguage.traditional.rawValue
        try check("zh-Hant", .traditional)
        owner.useGuest()
        XCTAssertEqual(owner.ownerKey, guest)
        try check("zh-Hant", .traditional)
        selection.wrappedValue = CueLanguage.simplified.rawValue
        try check("zh-Hans", .simplified)
        selection.wrappedValue = CueLanguage.system
        try check("system", automatic)
    }

    @MainActor
    func testCurrentTemplateNamesArePerRowAndNeverRenameThePlan() throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        let access = ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false })
        let service = TodayTrainingScheduleService(context: context, access: access)
        let template = CustomPlan(name: "定杆停点 · My 练习", sessionsPerWeek: 1, ownerKey: "guest:template")
        context.insert(template)
        let entries = [("drill_c010", "定杆停点", 1), ("drill_c010", "旧动作名", 2),
                       ("drill_c001", "半台直线球", 3), ("drill_c076", "小角度带塞", 2),
                       ("drill_c065", "Ghost Game 单人练习", 1)]
        for (order, entry) in entries.enumerated() {
            let drill = CustomPlanDrill(drillId: entry.0, drillNameZh: entry.1,
                                        roundsPerFormation: entry.2, order: order)
            context.insert(drill)
            template.drills.append(drill)
        }
        guard case let .added(item) = try service.addTemplate(template) else { return XCTFail("Expected template") }
        let snapshot = item.payloadSnapshot
        let block = try ScheduledTrainingBlock(item: item)
        let home = CueScheduledDrillNames(item: item, projected: block.drills)
        for names in [home, CueScheduledDrillNames(block: block)] {
            XCTAssertEqual(names.name(at: 0, language: .english), "Stop Shots")
            XCTAssertEqual(names.name(at: 2, language: .traditional), "半檯直線球")
            XCTAssertNil(names.name(at: 1, language: .english))
            XCTAssertEqual(names.name(at: 3, language: .traditional), "小角度加側旋")
            XCTAssertEqual(names.name(at: 4, language: .english), "Solo Chinese 8-Ball · Ghost Game")
            XCTAssertNil(names.name(at: 5, language: .english))
            XCTAssertNil(names.name(at: 0, language: .simplified))
        }
        XCTAssertEqual(block.drills.map { $0.sets.count }, [7, 14, 15, 56, 8])
        XCTAssertEqual(item.sourceTitleSnapshot, "定杆停点 · My 练习")
        XCTAssertEqual(item.payloadSnapshot, snapshot)
        let linked = try ScheduledTrainingBlock(item: item, hasLinkedSession: true)
        XCTAssertNil(CueScheduledDrillNames(block: linked).name(at: 0, language: .english))
        item.state = TodayScheduleItemState.completed
        XCTAssertNil(CueScheduledDrillNames(item: item, projected: block.drills).name(at: 2, language: .traditional))
    }

    @MainActor
    func testCurrentLibraryNamesCoverEveryScheduledFormationAndPreserveSource() throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let access = ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false })
        let service = TodayTrainingScheduleService(context: container.mainContext, access: access)
        let ids = CueDrillText.contentIndex.filter { $0.value.drills == nil }.keys.sorted()
        XCTAssertEqual(ids.count, 74)
        for id in ids {
            let source = try XCTUnwrap(CueDrillText.currentSource(id: id, language: .english), id)
            let result = try service.addLibraryDrill(id: id, title: source.nameZh,
                                                    ownerKey: "guest:catalog-" + id, roundsPerFormation: 2)
            guard case let .added(item) = result else { return XCTFail(id) }
            let snapshot = item.payloadSnapshot
            let block = try ScheduledTrainingBlock(item: item)
            let names = CueScheduledDrillNames(block: block)
            for language in [CueLanguage.english, .traditional] {
                let expected = try XCTUnwrap(CueDrillText.localizedName(id: id, original: source.nameZh,
                                                                      language: language), id)
                XCTAssertEqual(names.name(at: 0, language: language), expected, id)
            }
            XCTAssertEqual(item.payloadSnapshot, snapshot, id)
            XCTAssertEqual(block.drills.first?.name, source.nameZh, id)
        }
    }

    @MainActor
    func testPendingLibraryDrillTitleRequiresUnmodifiedSnapshotAndNoSavedResult() throws {
        let owner = "guest:current-library"
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        let access = ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false })
        let service = TodayTrainingScheduleService(context: context, access: access)
        for (id, zh, tw, en, count) in [
            ("drill_c001", "半台直线球", "半檯直線球", "Half-Table Straight Shots", 5),
            ("drill_c010", "定杆停点", "定桿停點", "Stop Shots", 7),
            ("drill_c013", "底袋小角度", "底袋小角度", "Small-Angle Cuts to a Corner Pocket", 17),
            ("drill_c065", "Ghost Game 单人练习", "中式八號球單人練習 · Ghost Game", "Solo Chinese 8-Ball · Ghost Game", 8)
        ] {
            let result = try service.addLibraryDrill(id: id, title: zh, ownerKey: owner, roundsPerFormation: 2)
            guard case let .added(item) = result else { return XCTFail("Expected a new library item") }
            let original = item.payloadSnapshot
            let projected = try ScheduledTrainingBlock(item: item).drills
            XCTAssertEqual(projected.first?.sets.count, count * 2)
            func name(_ language: CueLanguage = .english) -> String? {
                CueScheduledDrillNames(item: item, projected: projected).name(at: 0, language: language)
            }
            XCTAssertNil(name(.simplified))
            XCTAssertEqual(name(.traditional), tw)
            XCTAssertEqual(name(), en)
            XCTAssertEqual(item.sourceTitleSnapshot, zh)
            XCTAssertEqual(item.payloadSnapshot, original)
            XCTAssertNil(CueScheduledDrillNames(item: item, projected: []).name(at: 0, language: .english))
            item.state = TodayScheduleItemState.inProgress
            XCTAssertEqual(name(), en)
            for state in [TodayScheduleItemState.completed, TodayScheduleItemState.abandoned] {
                item.state = state
                XCTAssertNil(name())
            }
            item.state = TodayScheduleItemState.pending
            item.trainingSessionId = UUID()
            XCTAssertNil(name())
            item.trainingSessionId = nil
            item.sourceTitleSnapshot = "旧课 " + zh
            XCTAssertNil(name())
            item.sourceTitleSnapshot = zh
            item.payloadVersion = 9
            XCTAssertNil(name())
            item.payloadVersion = 1
            let payload = try XCTUnwrap(JSONSerialization.jsonObject(with: original) as? [String: Any])
            for (field, value) in [("version", 2 as Any), ("drillID", "other"), ("title", "My drill"),
                                   ("roundsPerFormation", Int.max), ("resolvedDrill", NSNull())] {
                var changed = payload
                changed[field] = value
                item.payloadSnapshot = try JSONSerialization.data(withJSONObject: changed)
                XCTAssertNil(name(), field)
            }
            var changed = payload
            var drill = try XCTUnwrap(payload["resolvedDrill"] as? [String: Any])
            if id == "drill_c013" {
                var sets = try XCTUnwrap(drill["sets"] as? [[String: Any]])
                XCTAssertEqual(sets.compactMap { $0["formationToken"] as? String },
                               Array(repeating: "manual01", count: 16) + Array(repeating: "manual02", count: 18))
                var reordered = drill
                sets.swapAt(0, sets.count - 1)
                reordered["sets"] = sets
                changed["resolvedDrill"] = reordered
                item.payloadSnapshot = try JSONSerialization.data(withJSONObject: changed)
                let wrongOrder = try ScheduledTrainingBlock(item: item).drills
                XCTAssertNil(CueScheduledDrillNames(item: item, projected: wrongOrder).name(at: 0, language: .english))
            }
            drill["standardCriteria"] = "Old instructions"
            changed["resolvedDrill"] = drill
            item.payloadSnapshot = try JSONSerialization.data(withJSONObject: changed)
            let oldRows = try ScheduledTrainingBlock(item: item).drills
            XCTAssertNil(CueScheduledDrillNames(item: item, projected: oldRows).name(at: 0, language: .english))
            item.payloadSnapshot = Data()
            XCTAssertNil(name())
            item.payloadSnapshot = original
            XCTAssertNil(CueScheduledDrillNames(item: item, projected: oldRows).name(at: 0, language: .english))
            XCTAssertEqual(name(), en)
            XCTAssertEqual(item.payloadSnapshot, original)
            XCTAssertEqual(try ScheduledTrainingBlock(item: item).drills.first?.name, zh)
        }
    }
    #endif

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

    func test_loadTranslations_damagedTextFallsBackOnlyAtItsOwnPath() throws {
        let valid = CueLanguage.translations
        for language in [CueLanguage.english, .traditional] {
            let code = language.rawValue
            let bad: [CueLanguage.Key: String] = [
                .shareTitle: "Shot 8\u{202E} 15", .shareBackground: "\u{2067}12\u{2069}",
                .shareFont: "字\u{FFFD}體", .shareOptions: "\u{2800}", .shareHideRate: "A\u{000B}B",
                .shareFriend: "A\u{0085}B", .shareTimeline: "A\u{000C}B", .sharePhotos: "A\u{FFFC}"
            ]
            var input = valid
            var expected = valid
            for (key, value) in bad {
                XCTAssertNotNil(valid[code]?[key.rawValue])
                input[code]?[key.rawValue] = value
                expected[code]?[key.rawValue] = nil
            }
            let data = try JSONEncoder().encode(input)
            var issues = [String]()
            let tables = CueLanguage.loadTranslations(read: { data }, report: { issues.append($0) })
            XCTAssertEqual(tables, expected)
            XCTAssertEqual(issues.count, bad.count)
            for key in bad.keys {
                XCTAssertTrue(issues.contains { $0.hasPrefix("CueLanguagePilot.json/\(code)/\(key.rawValue):") })
                XCTAssertEqual(language.text(key, in: tables), CueLanguage.simplified.text(key))
            }
        }
    }

    func test_readable_preservesLegitimateFormattingAndCombiningCharacters() {
        for text in ["e\u{301}", "3\u{202F}°", "球\n桿", "A\r\nB\tC", "👩‍🦽", "❤️", "🎱"] {
            XCTAssertTrue(CueTranslationObject.readable(text))
        }
        for text in ["\u{3164}", "\u{FFA0}", "\u{0903}", "\u{2800}\u{200B}", "\u{E000}"] {
            XCTAssertFalse(CueTranslationObject.readable(text))
        }
    }

    func testQuizResultKeepsDegreeRunsAndRejectsMissingUnits() throws {
        let valid = CueLanguage.translations
        for language in [CueLanguage.english, .traditional] {
            let code = language.rawValue
            for (sample, expected) in [
                ("{actual}\u{202F}° / {guess} °", "{actual}° / {guess}°"),
                ("{guess}\u{00A0}° / {actual}°", "{guess}° / {actual}°"),
                ("{guess} / {actual}°", nil),
                ("{guess}° / {actual}%", nil),
                ("{guess}° / {actual}", nil)
            ] as [(String, String?)] {
                var input = valid
                input[code]?["quizResult"] = sample
                let data = try JSONEncoder().encode(input)
                var issues = [String]()
                let tables = CueLanguage.loadTranslations(read: { data }, report: { issues.append($0) })
                var reference = valid
                reference[code]?["quizResult"] = expected
                XCTAssertEqual(tables, reference, sample)
                XCTAssertEqual(issues.count, expected == nil ? 1 : 0)
                if expected == nil {
                    XCTAssertTrue(issues.first?.hasPrefix("CueLanguagePilot.json/\(code)/quizResult:") == true)
                    XCTAssertEqual(language.text(.quizResult, in: tables), CueLanguage.simplified.text(.quizResult))
                }
            }
        }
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
    func testInvalidSchedulePayloadCannotLaunchOrLoseDrills() throws {
        let owner = "guest:i18n-snapshot"
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        let access = ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false })
        let service = TodayTrainingScheduleService(context: context, access: access)
        let (_, lesson) = try scheduleFirstLesson(owner: owner, context: context, access: access)
        let schedule = try XCTUnwrap(lesson.schedule)
        let ids = ["drill_c001", "drill_c010"]
        XCTAssertEqual(try ScheduledTrainingBlock(item: lesson).drills.map(\.drillID), ids)

        func rejected(_ item: TodayScheduleItem, version: Int = 1,
                      change: (inout [String: Any]) throws -> Void) throws {
            let original = item.payloadSnapshot
            defer { item.payloadSnapshot = original; item.payloadVersion = 1 }
            var data = try XCTUnwrap(JSONSerialization.jsonObject(with: original) as? [String: Any])
            try change(&data)
            item.payloadVersion = version
            item.payloadSnapshot = try JSONSerialization.data(withJSONObject: data)
            let corrupt = item.payloadSnapshot
            let previousUpdate = schedule.updatedAt
            let projection = TodayTrainingProjection.make(
                ownerKey: owner, schedules: [schedule], sessions: [], suggestion: nil, now: schedule.createdAt
            )
            XCTAssertTrue(projection.hasUnavailableContent)
            let row = try XCTUnwrap(projection.queued.first { $0.id == item.id })
            XCTAssertNotNil(row.unavailableReason)
            XCTAssertTrue(row.drills.isEmpty)
            XCTAssertThrowsError(try ScheduledTrainingBlock(item: item))
            XCTAssertThrowsError(try ScheduledTrainingBlock(item: item, hasLinkedSession: true))
            XCTAssertThrowsError(try service.markStarted(item))
            XCTAssertEqual(item.state, TodayScheduleItemState.pending)
            XCTAssertNil(item.startedAt)
            XCTAssertEqual(schedule.updatedAt, previousUpdate)
            XCTAssertEqual(item.payloadSnapshot, corrupt)
            XCTAssertEqual(try context.fetchCount(FetchDescriptor<TrainingSession>()), 0)
        }
        try rejected(lesson, version: 2) { _ in }
        try rejected(lesson) { $0["version"] = 2 }
        try rejected(lesson) { data in
            let rows = try XCTUnwrap(data["drills"] as? [[String: Any]])
            data["drills"] = Array(rows.prefix(1))
        }
        try rejected(lesson) { data in
            let rows = try XCTUnwrap(data["drills"] as? [[String: Any]])
            data["drills"] = Array(rows.reversed())
        }
        let template = CustomPlan(name: "我的练习 · Practice", sessionsPerWeek: 1, ownerKey: owner)
        context.insert(template)
        for order in 0..<2 {
            let drill = CustomPlanDrill(drillId: ids[0], drillNameZh: "旧动作", roundsPerFormation: order + 1, order: order)
            context.insert(drill)
            template.drills.append(drill)
        }
        guard case let .added(custom) = try service.addTemplate(template),
              case let .added(single) = try service.addLibraryDrill(id: ids[1], title: "定杆停点", ownerKey: owner)
        else { return XCTFail("Missing fixture items") }
        try rejected(custom) { $0["version"] = 2 }
        try rejected(custom) { data in
            let rows = try XCTUnwrap(data["resolvedDrills"] as? [[String: Any]])
            data["resolvedDrills"] = Array(rows.prefix(1))
        }
        try rejected(single) { $0["version"] = 2 }
        try rejected(single) { $0["drillID"] = ids[0] }
        XCTAssertEqual(try ScheduledTrainingBlock(item: single).drills.map(\.drillID), [ids[1]])
        XCTAssertEqual(try ScheduledTrainingBlock(item: custom).drills.map(\.drillID), [ids[0], ids[0]])
        // Valid v1 schedules can predate frozen rows. Preserve duplicates and their order.
        var legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: custom.payloadSnapshot) as? [String: Any])
        legacy.removeValue(forKey: "resolvedDrills")
        custom.payloadSnapshot = try JSONSerialization.data(withJSONObject: legacy)
        let restored = try ScheduledTrainingBlock(item: custom)
        XCTAssertEqual(restored.drills.map(\.drillID), [ids[0], ids[0]])
        XCTAssertEqual(restored.drills.map { $0.sets.count }, [5, 10])
        XCTAssertEqual(restored.trainingTitle, template.name)
    }

    @MainActor
    private func scheduleFirstLesson(
        owner: String, context: ModelContext, access: ProContentAccess
    ) throws -> (PlanLesson, TodayScheduleItem) {
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: "plan_beginner"))
        let lesson = try XCTUnwrap(plan.lessons.first { $0.id == "plan_beginner.stage03.lesson01" })
        let active = UserActivePlan(planId: plan.id, ownerKey: owner)
        active.currentLessonId = lesson.id
        context.insert(active)
        let added = try TodayTrainingScheduleService(context: context, access: access)
            .addOfficialLessons(plan: plan, lessonIDs: [lesson.id], activePlan: active)
        let item: TodayScheduleItem?
        switch try XCTUnwrap(added.first) {
        case .added(let value): item = value
        case .alreadyPresent: item = nil
        }
        return (lesson, try XCTUnwrap(item, "Expected a fresh queue"))
    }

    #if DEBUG && targetEnvironment(simulator)
    @MainActor
    func testFirstLessonPreservesCompletedAndPendingSetsTogetherDuringRest() async throws {
        let restoreOwner = CurrentOwnerContext.isolateForTesting(defaults: .standard)
        defer { restoreOwner() }
        let owner = "guest:i18n-mixed-sets"
        CurrentOwnerContext.shared.setOwnerKey(owner)
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        let access = ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false })
        let (_, item) = try scheduleFirstLesson(owner: owner, context: context, access: access)
        let block = try ScheduledTrainingBlock(item: item)
        let recorder = RestLanguageRecorder()
        let vm = ActiveTrainingViewModel(mode: .scheduled(block), liveActivityManager: recorder, access: access)
        defer { vm.cleanup() }
        let router = AppRouter()
        router.activeTrainingVM = vm
        router.activeTrainingMode = vm.mode
        await vm.loadDrills()
        guard vm.drillSetsData.map(\.count) == [5, 7], vm.drillNotes.count == 2 else {
            return XCTFail("Expected the complete first lesson")
        }
        vm.showingOverview = false
        vm.restDuration = 120
        vm.startTimer()
        for _ in 0..<6 { vm.incrementBalls() }
        vm.completeSet(drillIndex: 0, setIndex: 0)
        let (warmup, rest) = try XCTUnwrap(recorder.starts.first)
        XCTAssertEqual(warmup, vm.drills[0].nameZh)
        vm.minimizeRestOverlay()
        vm.goToDrill(at: 1)
        vm.incrementBalls()
        vm.incrementBalls()
        vm.drillNotes[1] = "慢 slow"
        vm.trainingNote = "第一课 · session"
        // A zero-length timer could conceal a restart.
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: .seconds(5))
        while vm.elapsedSeconds == 0 && clock.now < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertGreaterThan(vm.elapsedSeconds, 0)
        for (language, progress) in [(CueLanguage.traditional, "第 1/7 桿"), (.english, "Shot 1 of 7"),
                                     (.simplified, "第 1/7 杆")] {
            if language == .english { vm.pauseTimer() }
            let running = language == .traditional
            let elapsed = vm.elapsedSeconds
            vm.minimizeRestOverlay()
            router.minimizeTraining(vm)
            router.onTrainingDismissed()
            router.switchTab(.profile)
            XCTAssertNil(router.activeTrainingVM)
            XCTAssertTrue(router.minimizedTrainingVM === vm)
            router.minimizedTrainingVM?.restLanguageChanged(language)
            router.resumeMinimizedTraining()
            XCTAssertNil(router.minimizedTrainingVM)
            XCTAssertTrue(router.activeTrainingVM === vm)
            await vm.loadDrills()
            XCTAssertEqual(vm.currentSetProgressText(language: language), progress)
            XCTAssertEqual(vm.currentDrillIndex, 1)
            XCTAssertEqual(vm.currentSetIndex, 0)
            XCTAssertEqual(vm.isTimerRunning, running)
            if running { XCTAssertGreaterThanOrEqual(vm.elapsedSeconds, elapsed) }
            else { XCTAssertEqual(vm.elapsedSeconds, elapsed) }
            XCTAssertEqual(vm.drills.map(\.drillId), ["drill_c001", "drill_c010"])
            XCTAssertEqual(vm.drillSetsData.map { $0.map(\.madeBalls) }, [[6, 0, 0, 0, 0], [2, 0, 0, 0, 0, 0, 0]])
            XCTAssertEqual(vm.drillSetsData.map { $0.map(\.targetBalls) }, [Array(repeating: 10, count: 5), Array(repeating: 15, count: 7)])
            XCTAssertEqual(vm.drillSetsData.map { $0.map(\.isCompleted) },
                           [[true, false, false, false, false], Array(repeating: false, count: 7)])
            XCTAssertEqual(vm.drillNotes, ["", "慢 slow"])
            XCTAssertEqual(vm.trainingNote, "第一课 · session")
            XCTAssertTrue(vm.isRestTimerActive)
            XCTAssertEqual(recorder.starts.count, 1)
            XCTAssertEqual(recorder.reminders, [rest.endDate])
            XCTAssertEqual(recorder.prompts, 1)
            XCTAssertEqual(recorder.cancellations, 0)
            let latest = recorder.updates.last ?? rest
            XCTAssertEqual(latest.language, language)
            XCTAssertEqual(latest.endDate, rest.endDate)
            XCTAssertEqual(latest.totalSeconds, 120)
            XCTAssertEqual(try context.fetchCount(FetchDescriptor<TrainingSession>()), 0)
            XCTAssertEqual(item.payloadSnapshot, block.payloadSnapshot)
        }
        vm.skipRestTimer()
        XCTAssertEqual(recorder.ends, 1)
        XCTAssertEqual(recorder.cancellations, 1)
        XCTAssertEqual(recorder.music, [true, false])
    }

    @MainActor
    func test_loadDrills_firstLesson_keepsCompletedWarmupAcrossLanguages() async throws {
        let host = CurrentOwnerContext.shared
        let hostKey = host.ownerKey
        let restoreOwner = CurrentOwnerContext.isolateForTesting(defaults: .standard)
        defer {
            restoreOwner()
            XCTAssertTrue(CurrentOwnerContext.shared === host)
            XCTAssertEqual(host.ownerKey, hostKey)
        }
        let owner = "guest:i18n-warmup"
        CurrentOwnerContext.shared.setOwnerKey(owner)
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        let access = ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false })
        let (_, item) = try scheduleFirstLesson(owner: owner, context: context, access: access)
        let block = try ScheduledTrainingBlock(item: item)
        let vm = ActiveTrainingViewModel(mode: .scheduled(block), access: access)
        defer { vm.cleanup() }
        await vm.loadDrills()
        XCTAssertEqual(vm.drills.map(\.drillId), ["drill_c001", "drill_c010"])
        vm.showingOverview = false
        for _ in 0..<6 { vm.incrementBalls() }
        vm.completeCurrentSet()
        let router = AppRouter()
        for (language, progress) in [(CueLanguage.simplified, "第 2/5 杆"),
                                     (.traditional, "第 2/5 桿"), (.english, "Shot 2 of 5")] {
            router.minimizeTraining(vm)
            router.onTrainingDismissed()
            router.switchTab(.profile)
            router.resumeMinimizedTraining()
            XCTAssertTrue(router.activeTrainingVM === vm)
            await vm.loadDrills()
            XCTAssertEqual(vm.currentSetProgressText(language: language), progress)
            XCTAssertEqual(vm.currentDrillIndex, 0)
            XCTAssertEqual(vm.currentSetIndex, 1)
            let warmup = try XCTUnwrap(vm.drillSetsData.first)
            XCTAssertEqual(warmup.map(\.id), [1, 2, 3, 4, 5])
            XCTAssertEqual(warmup.map(\.madeBalls), [6, 0, 0, 0, 0])
            XCTAssertEqual(warmup.map(\.targetBalls), [10, 10, 10, 10, 10])
            XCTAssertEqual(warmup.map(\.isCompleted), [true, false, false, false, false])
        }
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TrainingSession>()), 0)
        XCTAssertEqual(item.payloadSnapshot, block.payloadSnapshot)
    }
    #endif

    @MainActor
    func testRealLessonRetainsUnsubmittedScoreAndSavesOneChineseSnapshot() async throws {
        try await checkLessonSnapshotAfterEditing(correctTotal: false)
    }

    @MainActor
    func testCorrectedTotalPersistsAcrossHistoryEditAndSync() async throws {
        try await checkLessonSnapshotAfterEditing(correctTotal: true)
    }

    @MainActor
    private func checkLessonSnapshotAfterEditing(correctTotal: Bool) async throws {
        #if DEBUG && targetEnvironment(simulator)
        let host = CurrentOwnerContext.shared
        let hostKey = host.ownerKey
        let restoreOwner = CurrentOwnerContext.isolateForTesting(defaults: .standard)
        defer {
            restoreOwner()
            XCTAssertTrue(CurrentOwnerContext.shared === host)
            XCTAssertEqual(host.ownerKey, hostKey)
        }
        #endif
        let ownerContext = CurrentOwnerContext.shared
        let previous = ownerContext.ownerKey
        let owner = "guest:i18n-test"
        ownerContext.setOwnerKey(owner)
        defer { ownerContext.setOwnerKey(previous) }
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        let access = ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false })
        let (lesson, item) = try scheduleFirstLesson(owner: owner, context: context, access: access)
        XCTAssertEqual(lesson.phases.map(\.type), ["warmup", "focused", "review"])
        XCTAssertEqual(lesson.phases.map(\.durationMinutes), [20, 50, 5])
        XCTAssertEqual(lesson.phases.map(\.countsTowardSessionMinutes), [true, true, true])
        XCTAssertEqual(lesson.phases.map { $0.drills.map(\.drillId) }, [["drill_c001"], ["drill_c010"], []])
        // The queue estimates the two playable phases from 50 and 105 balls,
        // then counts the empty review's five minutes without adding a third drill.
        let schedule = try XCTUnwrap(item.schedule)
        let today = TodayTrainingProjection.make(
            ownerKey: owner, schedules: [schedule], sessions: [], suggestion: nil, now: schedule.createdAt
        )
        XCTAssertFalse(today.hasUnavailableContent)
        XCTAssertEqual(today.queued.map(\.id), [item.id])
        XCTAssertEqual(today.totalCount, 2)
        XCTAssertEqual(today.estimatedMinutes, 20 + 45 + 5)
        let block = try ScheduledTrainingBlock(item: item)
        let vm = ActiveTrainingViewModel(mode: .scheduled(block), access: access)
        defer { vm.cleanup() }
        await vm.loadDrills()
        XCTAssertEqual(vm.drills.map(\.drillId), ["drill_c001", "drill_c010"])
        XCTAssertEqual(vm.drills.map(\.phaseType), ["warmup", "focused"])
        XCTAssertEqual(vm.drillSetsData.map { $0.map(\.targetBalls) }, [
            Array(repeating: 10, count: 5), Array(repeating: 15, count: 7)
        ])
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
        let rows = vm.setsBinding(for: 1)
        if correctTotal { rows.wrappedValue[0].editTarget("1") }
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
            XCTAssertEqual(rows.wrappedValue[0].displayedTarget, correctTotal ? "1" : "15")
            XCTAssertFalse(vm.drillSetsData[1][0].isCompleted)
            XCTAssertEqual(vm.drillNotes[1], "慢 slow")
        }
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TrainingSession>()), 0)
        XCTAssertEqual(vm.totalSets, 12)
        XCTAssertEqual(vm.totalBallsMade, 2)
        if correctTotal {
            XCTAssertEqual(vm.invalidScoreCount, 1)
            XCTAssertEqual(vm.overallSuccessRate, 2.0 / 155.0, accuracy: 1e-10)
            await vm.saveTraining(context: context)
            XCTAssertFalse(vm.didSaveSuccessfully)
            XCTAssertEqual(vm.saveFailure?.text(in: .english), "Correct the 1 highlighted set before saving.")
            XCTAssertEqual(try context.fetchCount(FetchDescriptor<TrainingSession>()), 0)
            vm.saveFailure = nil
            rows.wrappedValue[0].editTarget("１２")
            XCTAssertEqual(vm.invalidScoreCount, 0)
            XCTAssertNil(rows.wrappedValue[0].targetDraft)
            vm.restDuration = 0
            vm.completeSet(drillIndex: 1, setIndex: 0)
            XCTAssertTrue(rows.wrappedValue[0].isCompleted)
        }
        let firstTotal = correctTotal ? 12 : 15
        let focusedTotal = correctTotal ? 102 : 105
        let lessonTotal = correctTotal ? 152 : 155
        // Summary ranks by success rate. Persisted history retains training order.
        let ranked = vm.drillSummaries
        XCTAssertEqual(ranked.map(\.drillId), ["drill_c010", "drill_c001"])
        XCTAssertEqual(ranked.map(\.totalBallsPossible), [focusedTotal, 50])
        XCTAssertEqual(ranked.map(\.totalBallsMade), [2, 0])
        XCTAssertEqual(vm.overallSuccessRate, 2.0 / Double(lessonTotal), accuracy: 1e-10)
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
        XCTAssertEqual(entry.sets.first { $0.setNumber == 1 }?.targetBalls, firstTotal)
        XCTAssertEqual(saved.sourceTitleSnapshot, block.sourceTitle)
        XCTAssertEqual(saved.sourcePayloadSnapshot, block.payloadSnapshot)
        var draft = TrainingDataDraft(session: saved)
        let i = try XCTUnwrap(draft.entries.firstIndex { $0.drillId == "drill_c010" })
        let j = try XCTUnwrap(draft.entries[i].sets.firstIndex { $0.setNumber == 1 })
        draft.entries[i].sets[j].madeText = String(firstTotal + 1)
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
        XCTAssertEqual(focus.sets.first { $0.setNumber == 1 }?.targetBalls, firstTotal)
        XCTAssertEqual(focus.sets.reduce(0) { $0 + $1.targetBalls }, focusedTotal)
        let sets = entries.flatMap(\.sets)
        XCTAssertEqual(sets.count, 12)
        XCTAssertTrue(sets.allSatisfy { $0.unitLabel == "球" })
        XCTAssertEqual(sets.reduce(0) { $0 + $1.madeBalls }, 4)
        XCTAssertEqual(sets.reduce(0) { $0 + $1.targetBalls }, lessonTotal)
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
    func testRestActivityUsesVerifiedRowAcrossLanguageChanges() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        let access = ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false })
        let service = TodayTrainingScheduleService(context: context, access: access)
        let owner = CurrentOwnerContext.shared.ownerKey
        let source = try XCTUnwrap(DrillContentService.decodeDrillFromBundle(id: "drill_c010"))
        let template = CustomPlan(name: "我的定杆", sessionsPerWeek: 1, ownerKey: owner)
        let row = CustomPlanDrill(drillId: source.id, drillNameZh: source.nameZh, roundsPerFormation: 2, order: 0)
        context.insert(template)
        context.insert(row)
        template.drills = [row]
        guard case .added(let a) = try service.addTemplate(template),
              case .added(let b) = try service.addLibraryDrill(id: source.id, title: source.nameZh, ownerKey: owner)
        else { return XCTFail("Expected a template and a library drill") }
        let current = try ScheduledTrainingBlock(item: a)
        let library = try ScheduledTrainingBlock(item: b)
        let history = try ScheduledTrainingBlock(item: b, hasLinkedSession: true)
        let cases: [(TrainingMode, Bool)] = [
            (.free, true), (.scheduled(library), true),
            (.scheduledSequence([current, history]), true), (.scheduledSequence([history, current]), false)
        ]
        for (mode, verified) in cases {
            let recorder = RestLanguageRecorder()
            let vm = ActiveTrainingViewModel(mode: mode, liveActivityManager: recorder, access: access)
            defer { vm.cleanup() }
            await vm.loadDrills()
            if case .free = mode { vm.addDrill(source) }
            let first = try XCTUnwrap(vm.drills.first)
            XCTAssertEqual(vm.currentDrillName(id: first.id, language: .english), verified ? "Stop Shots" : nil)
            vm.restDuration = 120
            vm.startRestTimer()
            let (original, initial) = try XCTUnwrap(recorder.starts.first)
            XCTAssertEqual(original, "定杆停点")
            XCTAssertEqual(initial.drillName(original: original), initial.language.text(.stopShots))
            vm.minimizeRestOverlay()
            // Both rows have identical IDs and Chinese names, but only one is current.
            if vm.drills.count == 2 { vm.currentDrillIndex = 1 }
            let next: CueLanguage = initial.language == .english ? .traditional : .english
            for language in [next, next == .english ? .traditional : .english, .simplified] {
                vm.restLanguageChanged(language)
                let state = try XCTUnwrap(recorder.updates.last)
                XCTAssertEqual(state.language, language)
                XCTAssertEqual(state.endDate, initial.endDate)
                XCTAssertEqual(state.drillName(original: original), language.text(.stopShots))
            }
            XCTAssertEqual(recorder.starts.count, 1)
            XCTAssertEqual(recorder.reminders, [initial.endDate])
            XCTAssertEqual(recorder.prompts, 0)
            XCTAssertTrue(try context.fetch(FetchDescriptor<TrainingSession>()).isEmpty)
        }
    }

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

extension CueLanguageTests {
    func testReminderEditorKeepsCalendarWeekdayNumbersAndSingularGoal() {
        let mondayFirst = [2, 3, 4, 5, 6, 7, 1]
        for (language, monday, sunday, pair, prefix, one, seven) in [
            (CueLanguage.simplified, "周一", "周日", "周一、周日", "下次提醒：", "1 天", "7 天"),
            (.traditional, "週一", "週日", "週一、週日", "下次提醒：", "1 天", "7 天"),
            (.english, "Mon", "Sun", "Mon, Sun", "Next reminder: ", "1 day", "7 days")
        ] {
            XCTAssertEqual(language.homeDays(1), one)
            XCTAssertEqual(language.homeDays(7), seven)
            XCTAssertEqual(language.reminderDays.map(\.0), mondayFirst)
            XCTAssertEqual(language.reminderDays.first?.1, monday)
            XCTAssertEqual(language.reminderDays.last?.1, sunday)
            XCTAssertEqual(language.reminderSummary([1, 2]), pair)
            XCTAssertEqual(language.reminderSummary([]), "")
            let next = language.reminderNext(Date(timeIntervalSince1970: 1_800_000_000))
            XCTAssertTrue(next.hasPrefix(prefix), next)
            XCTAssertFalse(next.contains("{"))
            for mask in 0..<128 {
                let selected = Set((1...7).filter { mask & (1 << ($0 - 1)) != 0 })
                let summary = language.reminderSummary(selected)
                for (day, value) in language.reminderDays {
                    XCTAssertEqual(summary.contains(value), selected.contains(day))
                }
            }
        }
    }
}
