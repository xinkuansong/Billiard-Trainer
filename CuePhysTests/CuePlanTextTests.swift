import CryptoKit
import XCTest
import SwiftData
@testable import CuePhys

final class CuePlanTextTests: XCTestCase {
    #if DEBUG
    @MainActor
    func testRecordedJournalFindsBothOriginalAndTranslatedDrillWithoutTranslatingNotes() {
        let record = TrainingSession(ownerKey: "test")
        let drill = DrillEntry(drillId: "drill_c001", drillNameZh: "半台直线球")
        drill.note = "1. 慢 slow"
        record.drillEntries = [drill]
        for (language, title) in [(CueLanguage.english, "Half-Table Straight Shots"), (.traditional, "半檯直線球")] {
            XCTAssertEqual(TrainingJournalText.title(record, language: language), title)
            for query in [title, "半台直线球", "慢 slow"] {
                XCTAssertEqual(TrainingJournalText.visibleSessions([record], search: query,
                    isPremium: true, language: language).map(\.id), [record.id])
            }
        }
        XCTAssertEqual(drill.note, "1. 慢 slow")
    }

    @MainActor
    func testRecordedNamesFollowLanguageWithoutChangingPersonalTextOrSnapshots() {
        let session = TrainingSession(ownerKey: "test")
        session.sourceKind = TodayScheduleSourceKind.officialLesson
        session.lessonId = "plan_beginner.stage03.lesson01"
        session.sourceTitleSnapshot = "定杆停点"
        session.sourceSubtitleSnapshot = "定杆停点与五分点 · 第 1 课"
        session.note = "慢 slow"
        XCTAssertEqual(CueRecordText.sourceTitle(session, language: .english), "Stop Shots")
        XCTAssertEqual(CueRecordText.sourceTitle(session, language: .traditional), "定桿停點")
        XCTAssertEqual(CueRecordText.sourceSubtitle(session, language: .english),
                       "Stop Shots and Diagonal Shots · Lesson 1")
        XCTAssertEqual(session.sourceTitleSnapshot, "定杆停点")
        XCTAssertEqual(session.sourceSubtitleSnapshot, "定杆停点与五分点 · 第 1 课")
        XCTAssertEqual(session.note, "慢 slow")
        session.sourceKind = TodayScheduleSourceKind.template
        session.sourceId = "drill_c010"
        XCTAssertEqual(CueRecordText.sourceTitle(session, language: .english), "定杆停点")
        session.sourceTitleSnapshot = "赛前热身"
        XCTAssertEqual(CueRecordText.sourceTitle(session, language: .traditional), "赛前热身")
        XCTAssertEqual(CueRecordText.sourceTitle(session, language: .english), "赛前热身")
        for id: String? in [nil, "unknown", "drill_c001"] {
            XCTAssertEqual(CueRecordText.display("定杆停点", id: id, language: .english), "定杆停点")
        }
        let entry = DrillEntry(drillId: "drill_c010", drillNameZh: "定杆停点")
        XCTAssertEqual(entry.recordedName(in: .english), "Stop Shots")
        XCTAssertEqual(entry.recordedName(in: .traditional), "定桿停點")
        XCTAssertEqual(entry.recordedName(in: .simplified), "定杆停点")
        XCTAssertEqual(entry.drillNameZh, "定杆停点")
        XCTAssertEqual(CueRecordText.display("原版定杆", id: entry.drillId, language: .english), "原版定杆")
    }
    #endif

    private let planID = "plan_beginner"
    private let title = "plan_beginner.stage03.lesson01/title"

    func test_resolve_originalAndOtherPlans_passThroughWithoutFailure() {
        for (id, language) in [(planID, CueLanguage.simplified), ("plan_accuracy", .english), ("custom", .traditional)] {
            let plan = CuePlanText.resolve(planID: id, language: language)
            XCTAssertFalse(plan.isFallback)
            XCTAssertEqual(plan.text("nameZh", fallback: "慢 slow"), "慢 slow")
        }
    }

    func test_decodeTemplate_legacyKeys_preservesCurrentWireFormatAndRejectsCorruption() throws {
        func decode(_ value: [String: Any]) throws -> ScheduledTemplatePayload {
            try JSONDecoder().decode(ScheduledTemplatePayload.self, from: JSONSerialization.data(withJSONObject: value))
        }
        let drill: [String: Any] = ["drillId": "drill_c010", "drillNameZh": "定杆停点",
                                    "roundsPerFormation": 2, "order": 0]
        var legacy: [String: Any] = ["version": 1, "templateId": "original", "title": "原文", "drills": [drill]]
        let decoded = try decode(legacy)
        XCTAssertNil(decoded.resolvedDrills)
        let encoded = try JSONEncoder().encode(decoded)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        XCTAssertEqual(Set(object.keys), ["version", "templateID", "title", "drills"])
        let row = try XCTUnwrap((object["drills"] as? [[String: Any]])?.first)
        XCTAssertEqual(Set(row.keys), ["drillID", "drillName", "roundsPerFormation", "order"])
        let current = try decode(object)
        XCTAssertEqual(current.templateID, "original")
        XCTAssertEqual(current.drills.map(\.drillID), ["drill_c010"])
        XCTAssertEqual(current.drills.map(\.drillName), ["定杆停点"])

        // A corrupt current value must not silently fall through to a legacy alias.
        legacy["templateID"] = NSNull()
        XCTAssertThrowsError(try decode(legacy))
        legacy["templateID"] = "current"
        XCTAssertEqual(try decode(legacy).templateID, "current")
        for field in ["drillID", "drillName"] {
            legacy["drills"] = [drill.merging([field: 123]) { _, new in new }]
            XCTAssertThrowsError(try decode(legacy), field)
        }
        for field in drill.keys {
            legacy["drills"] = [drill, drill.filter { $0.key != field }]
            XCTAssertThrowsError(try decode(legacy), field)
        }
    }

    // V4 predates schedule provenance. Use the published schema and the production
    // migration plan on a fresh store. Never open the app's default database.
    @MainActor
    private func withV4Store(
        seed: (ModelContext) -> Void,
        verify: @MainActor (URL) async throws -> Void
    ) async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("CuePlanText-V4-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // SwiftData may retain the store after verification. Leave the UUID directory
        // in the isolated host's temporary storage until the process has closed SQLite.
        let url = directory.appendingPathComponent("legacy.store")
        do {
            let schema = Schema(versionedSchema: QiuJiSchemaV4.self)
            let old = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
            let context = ModelContext(old)
            seed(context)
            try context.save()
        }
        try await verify(url)
    }

    @MainActor
    func test_migrateV4_customPlan_opensOriginalTemplateAcrossLanguages() async throws {
        let owner = "guest:language-legacy"
        #if DEBUG && targetEnvironment(simulator)
        let host = CurrentOwnerContext.shared
        let hostKey = host.ownerKey
        let restoreOwner = CurrentOwnerContext.isolateForTesting(defaults: .standard)
        defer {
            restoreOwner()
            XCTAssertTrue(CurrentOwnerContext.shared === host)
            XCTAssertEqual(host.ownerKey, hostKey)
        }
        CurrentOwnerContext.shared.setOwnerKey(owner)
        #endif
        let templateID = UUID(), drillID = UUID(), activeID = UUID()
        let name = "定杆停点 · 我的小课 Slow ②"
        let renamed = "旧版直线 / A"
        try await withV4Store { context in
            let template = QiuJiSchemaV4.CustomPlan(name: name, sessionsPerWeek: 4, ownerKey: owner)
            template.id = templateID
            let first = QiuJiSchemaV4.CustomPlanDrill(
                drillId: "drill_c010", drillNameZh: "定杆停点", roundsPerFormation: 2, order: 0)
            first.id = drillID
            let second = QiuJiSchemaV4.CustomPlanDrill(
                drillId: "drill_c001", drillNameZh: renamed, roundsPerFormation: 3, order: 1)
            let active = QiuJiSchemaV4.UserActivePlan(planId: templateID.uuidString, isCustom: true, ownerKey: owner)
            active.id = activeID
            context.insert(template)
            context.insert(first)
            context.insert(second)
            template.drills = [second, first]
            context.insert(active)
        } verify: { url in
            var frozen: Data?
            var itemID: UUID?
            for language in [CueLanguage.english, .traditional, .simplified] {
                let container = try ModelContainerFactory.makeContainer(at: url)
                let context = ModelContext(container)
                let templates = try context.fetch(FetchDescriptor<CustomPlan>())
                XCTAssertEqual(templates.map(\.id), [templateID])
                let template = try XCTUnwrap(templates.first)
                XCTAssertEqual(template.name, name)
                XCTAssertEqual(template.ownerKey, owner)
                let drills = template.drills.sorted { $0.order < $1.order }
                XCTAssertEqual(drills.first?.id, drillID)
                XCTAssertEqual(drills.map(\.drillNameZh), ["定杆停点", renamed])
                XCTAssertEqual(try context.fetchCount(FetchDescriptor<UserActivePlan>()), 0)
                let items = try context.fetch(FetchDescriptor<TodayScheduleItem>())
                XCTAssertEqual(items.count, 1)
                let item = try XCTUnwrap(items.first)
                XCTAssertEqual(item.migrationKey, "v54:\(activeID.uuidString)")
                if let frozen, let itemID {
                    XCTAssertEqual(item.payloadSnapshot, frozen)
                    XCTAssertEqual(item.id, itemID)
                }
                frozen = item.payloadSnapshot
                itemID = item.id

                // Decode through the launch path, including V54's legacy JSON spellings.
                let block = try ScheduledTrainingBlock(item: item)
                XCTAssertEqual(block.ownerKey, owner)
                XCTAssertEqual(block.sourceKind, TodayScheduleSourceKind.template)
                XCTAssertEqual(block.sourceID, templateID.uuidString)
                XCTAssertNil(block.planID)
                XCTAssertEqual(block.sourceTitle, name)
                XCTAssertEqual(block.trainingTitle, name)
                XCTAssertEqual(block.sourceSubtitle, "2 个动作")
                XCTAssertEqual(block.drills.map(\.drillID), ["drill_c010", "drill_c001"])
                let payload = try JSONDecoder().decode(ScheduledTemplatePayload.self, from: block.payloadSnapshot)
                XCTAssertEqual(payload.templateID, templateID.uuidString)
                XCTAssertEqual(payload.drills.map(\.drillName), ["定杆停点", renamed])
                XCTAssertEqual(payload.drills.map(\.roundsPerFormation), [2, 3])
                let display = CuePlanText.resolve(planID: block.planID ?? "", language: language)
                XCTAssertEqual(payload.drills.map {
                    display.drillName(id: $0.drillID, original: $0.drillName, language: language)
                }, ["定杆停点", renamed])
                let breadcrumb = TrainingSourceBreadcrumbModel.make(
                    sourceKind: block.sourceKind, title: block.sourceTitle, subtitle: block.sourceSubtitle,
                    sourceExists: true, language: language)
                XCTAssertEqual(breadcrumb?.text, "\(language.text(.historyTemplates)) › 2 个动作 › \(name)")
                #if DEBUG && targetEnvironment(simulator)
                // V4 kept the old drill names but had no frozen launch rows. The
                // scheduled session uses current Bundle names and template multipliers.
                XCTAssertNil(payload.resolvedDrills)
                let access = ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false })
                let vm = ActiveTrainingViewModel(mode: .scheduled(block), access: access)
                defer { vm.cleanup() }
                await vm.loadDrills()
                XCTAssertNil(vm.saveError)
                XCTAssertEqual(vm.ownerKey, owner)
                XCTAssertTrue(vm.hasCurrentOwner)
                XCTAssertEqual(vm.trainingTitle, name)
                XCTAssertEqual(vm.mode.scheduledBlocks.map(\.scheduleItemID), [item.id])
                let launched = try XCTUnwrap(vm.mode.scheduledBlocks.first)
                XCTAssertEqual(launched.sourceKind, TodayScheduleSourceKind.template)
                XCTAssertEqual(launched.sourceID, templateID.uuidString)
                XCTAssertEqual(launched.sourceTitle, name)
                XCTAssertEqual(launched.payloadSnapshot, item.payloadSnapshot)
                XCTAssertEqual(vm.drills.map(\.drillId), ["drill_c010", "drill_c001"])
                XCTAssertEqual(vm.drills.map(\.nameZh), ["定杆停点", "半台直线球"])
                XCTAssertEqual(vm.drills.map {
                    display.drillName(id: $0.drillId, original: $0.nameZh, language: language)
                }, ["定杆停点", "半台直线球"])
                XCTAssertEqual(vm.drills.map(\.sets), [7 * 2, 5 * 3])
                XCTAssertEqual(vm.drillSetsData.map { $0.map(\.targetBalls) }, [
                    Array(repeating: 15, count: 14), Array(repeating: 15, count: 15)
                ])
                XCTAssertEqual(item.payloadSnapshot, frozen)
                XCTAssertEqual(template.name, name)
                XCTAssertEqual(drills.map(\.drillNameZh), ["定杆停点", renamed])
                XCTAssertEqual(try context.fetchCount(FetchDescriptor<TrainingSession>()), 0)
                #endif
                XCTAssertFalse(context.hasChanges)
            }
        }
    }

    @MainActor
    func test_migrateV4_history_keepsOriginalUnitsAndNotesAfterLocalizedEdit() async throws {
        let owner = "guest:language-legacy"
        let sessionID = UUID(), entryID = UUID(), setIDs = [UUID(), UUID(), UUID()]
        let units = ["局", "球", "次"]
        let date = Date(timeIntervalSince1970: 1_788_393_600)
        let note = "  慢 slow\n保留空格  "
        let oldName = "旧定杆 · 复练"
        try await withV4Store { context in
            let session = QiuJiSchemaV4.TrainingSession(ownerKey: owner)
            session.id = sessionID
            session.date = date
            session.planId = planID
            session.note = note
            let entry = QiuJiSchemaV4.DrillEntry(drillId: "drill_c010", drillNameZh: oldName)
            entry.id = entryID
            entry.note = "定杆停点"
            entry.criteriaText = "旧标准 2/4"
            // iOS 17 registers unmanaged descendants recursively when a root is inserted.
            context.insert(session)
            context.insert(entry)
            entry.session = session
            for index in units.indices {
                let set = QiuJiSchemaV4.DrillSet(setNumber: index + 1, targetBalls: 4, madeBalls: 1)
                set.id = setIDs[index]
                set.unitLabel = units[index]
                set.formationToken = "old-\(index)"
                set.formationName = "原球形 \(index)"
                set.passMade = 2
                set.passTotal = 4
                context.insert(set)
                set.entry = entry
            }
        } verify: { url in
            for language in [CueLanguage.english, .traditional, .simplified] {
                let container = try ModelContainerFactory.makeContainer(at: url)
                let context = ModelContext(container)
                let records = try context.fetch(FetchDescriptor<TrainingSession>())
                XCTAssertEqual(records.map(\.id), [sessionID])
                let session = try XCTUnwrap(records.first)
                XCTAssertEqual(session.ownerKey, owner)
                XCTAssertEqual(session.date, date)
                let summary = TrainingSummarySource(session: session, revision: UUID())
                XCTAssertEqual(summary.drills.map(\.title), [oldName])
                XCTAssertEqual(summary.drills.first?.units, Set(units))
                XCTAssertNil(TrainingSourceBreadcrumbModel.make(
                    sourceKind: session.sourceKind, title: session.sourceTitleSnapshot,
                    subtitle: session.sourceSubtitleSnapshot, sourceExists: true, language: language))
                var draft = TrainingDataDraft(session: session)
                XCTAssertEqual(draft.entries.map(\.id), [entryID])
                let entry = try XCTUnwrap(draft.entries.first)
                XCTAssertEqual(entry.drillNameZh, oldName)
                XCTAssertEqual(entry.sets.map(\.id), setIDs)
                XCTAssertEqual(entry.sets.map(\.unitLabel), units)
                var invalid = try XCTUnwrap(entry.sets.first)
                invalid.madeText = "5"
                XCTAssertEqual(TrainingDataDraft.error(for: invalid, language: language)?.message,
                               language == .simplified ? "成功数不能大于总数（4）"
                                 : language.historyNumber(.historyMadeTooHigh, 4))
                XCTAssertFalse(context.hasChanges)
                let wire = try JSONEncoder().encode(TrainingSessionDTO(from: session))
                let dto = try JSONDecoder().decode(TrainingSessionDTO.self, from: wire)
                XCTAssertEqual(dto.clientId, sessionID.uuidString)
                XCTAssertEqual(dto.note, note)
                XCTAssertEqual(dto.planId, planID)
                XCTAssertNil(dto.sourceTitleSnapshot)
                XCTAssertNil(dto.sourcePayloadSnapshot)
                XCTAssertNil(dto.lessonId)
                let original = try XCTUnwrap(dto.drillEntries.first)
                XCTAssertEqual(original.drillId, "drill_c010")
                XCTAssertEqual(original.drillNameZh, oldName)
                XCTAssertEqual(original.note, "定杆停点")
                XCTAssertEqual(original.criteriaText, "旧标准 2/4")
                let sets = original.sets.sorted { $0.setNumber < $1.setNumber }
                XCTAssertEqual(sets.map(\.unitLabel), units)
                XCTAssertEqual(sets.map(\.madeBalls), language == .english ? [1, 1, 1] : [3, 1, 1])
                for (index, set) in sets.enumerated() {
                    XCTAssertEqual(set.formationToken, "old-\(index)")
                    XCTAssertEqual(set.formationName, "原球形 \(index)")
                    XCTAssertEqual(set.passMade, 2)
                    XCTAssertEqual(set.passTotal, 4)
                    XCTAssertEqual(set.targetBalls, 4)
                }
                if language == .english {
                    draft.entries[0].sets[0].madeText = "3"
                    try draft.apply(to: session)
                    try context.save()
                }
            }
        }
    }

    #if DEBUG
    func testTraditionalIdenticalDrillSpellingHasProvenanceAndPreservesOldCopy() throws {
        let names = ["drill_c013": "底袋小角度", "drill_c053": "中袋角度球", "drill_c063": "底袋中大角度",
                     "drill_c079": "四球走位", "drill_c081": "四球同袋走位", "drill_c046": "控力走位", "drill_c060": "防守"]
        var covered = Set<String>()
        for (id, entry) in CueDrillText.contentIndex where entry.drills != nil {
            let plan = CuePlanText.resolve(planID: id, language: .traditional)
            for (key, raw) in names {
                let expected = entry.drills?.contains(key) == true ? raw : nil
                XCTAssertEqual(plan.localizedDrillName(id: key, original: raw, language: .traditional), expected, id)
                XCTAssertNil(plan.localizedDrillName(id: key, original: raw + " 舊", language: .traditional))
                XCTAssertNil(plan.localizedDrillName(id: key, original: raw, language: .english))
                if expected != nil { covered.insert(key) }
            }
        }
        XCTAssertEqual(covered, Set(names.keys))
    }

    func test_resolve_languageSwitch_readsIndependentBundledTables() throws {
        for (language, expected) in [(CueLanguage.english, "Stop Shots"), (.traditional, "定桿停點"),
                                     (.simplified, "定杆停点"), (.english, "Stop Shots")] {
            let plan = CuePlanText.resolve(planID: planID, language: language)
            XCTAssertFalse(plan.isFallback)
            XCTAssertEqual(plan.text(title, fallback: "定杆停点"), expected)
            XCTAssertEqual(plan.text("dose", fallback: "5×10"), "5×10")
            guard language != .simplified else { continue }
            let table = try packet(language)
            let strings = try XCTUnwrap(table["strings"] as? [String: String])
            XCTAssertEqual(strings.count, 26)
            for (path, value) in strings {
                XCTAssertEqual(plan.text(path, fallback: ""), value, path)
            }
        }
    }

    func test_load_validHeaderWithExchangedLessonTitles_rejectsOnlyLivePacket() throws {
        let raw = try source()
        let digest = SHA256.hash(data: raw).map { String(format: "%02x", $0) }.joined()
        for language in [CueLanguage.english, .traditional] {
            var table = try packet(language)
            var fields = try XCTUnwrap(table["strings"] as? [String: String])
            let other = "plan_beginner.stage01.lesson01/title"
            let expected = try XCTUnwrap(fields[title])
            let exchanged = try XCTUnwrap(fields[other])
            XCTAssertNotEqual(expected, exchanged)
            fields[title] = exchanged
            fields[other] = expected
            table["strings"] = fields
            let bytes = try JSONSerialization.data(withJSONObject: table)
            // Offline review still needs to read future wording before it earns a trusted hash.
            let preview = CuePlanText.load(planID: planID, language: language, revision: digest,
                                           source: raw, packet: bytes)
            XCTAssertFalse(preview.isFallback)
            XCTAssertEqual(preview.text(title, fallback: "定杆停点"), exchanged)
            XCTAssertEqual(preview.drillName(id: "drill_c010", original: "定杆停点", language: language), "定杆停点")
            let damaged = CuePlanText.load(language: language) { path in
                path.hasPrefix("Plans/") ? raw : bytes
            }
            assertOriginal(damaged, reason: language.rawValue)
            XCTAssertEqual(damaged.drillName(id: "drill_c010", original: "定杆停点", language: language), "定杆停点")
            let live = CuePlanText.resolve(planID: planID, language: language)
            XCTAssertEqual(live.text(title, fallback: "定杆停点"), expected)
        }
    }

    func test_resolve_preservesOldCopyAndUsesOnlyTheMatchingLessonAndLanguage() throws {
        for language in [CueLanguage.english, .traditional] {
            let plan = CuePlanText.resolve(planID: planID, language: language)
            let other: CueLanguage = language == .english ? .traditional : .english
            let expected = language == .english ? "Stop Shots" : "定桿停點"
            XCTAssertEqual(plan.text(title, fallback: "定杆停点"), expected)
            XCTAssertEqual(plan.text(title, fallback: ""), expected)
            for path in ["nameZh", "description", "plan_beginner.stage03/title", "plan_beginner.stage03/goal",
                         title, "plan_beginner.stage03.lesson01/summary"] {
                let snapshot = "旧版 {count} · " + path
                XCTAssertEqual(plan.text(path, fallback: snapshot), snapshot)
            }
            for (id, original) in [("drill_c001", "半台直线球"), ("drill_c010", "定杆停点")] {
                let source = try XCTUnwrap(CueDrillText.currentSource(id: id, language: language))
                let display = CueDrillText.resolve(drill: source, language: language)
                XCTAssertTrue(display.isLocalized)
                XCTAssertEqual(plan.drillName(id: id, original: original, language: language), display.name)
                XCTAssertEqual(plan.drillName(id: id, original: original, language: other), original)
                XCTAssertEqual(plan.drillName(id: id, original: original + " · 旧", language: language), original + " · 旧")
            }
            let sidespin = try XCTUnwrap(CueDrillText.currentSource(id: "drill_c076", language: language))
            XCTAssertEqual(plan.drillName(id: sidespin.id, original: sidespin.nameZh, language: language), sidespin.nameZh)
        }
    }

    func test_load_rawDuplicatesAndInvisibleFields_rejectsWholeTable() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "CuePlan-en", withExtension: "json"))
        let valid = String(decoding: try Data(contentsOf: url), as: UTF8.self)
        let duplicate = valid.replacingOccurrences(of: #""nameZh":"#, with: #""name\u005Ah":"Old","nameZh":"#)
        XCTAssertNotEqual(duplicate, valid)
        for invalid in [duplicate, #"{"schema":1,"# + String(valid.dropFirst())] {
            let result = CuePlanText.load(language: .english) { file in
                if file.hasPrefix("Plans/") { return try self.source() }
                return Data(invalid.utf8)
            }
            assertOriginal(result, reason: "duplicate raw key")
        }
        var bad = try packet(.english)
        var fields = try XCTUnwrap(bad["strings"] as? [String: String])
        for invalid in ["\u{fe0f}", "\u{2800}", "Set 1\u{202e}23", "Set \u{fffd}"] {
            fields[title] = invalid
            bad["strings"] = fields
            try assertRejected(bad, reason: "invisible or damaged title")
        }
    }

    func test_load_invalidHeader_rejectsWholeTable() throws {
        let valid = try packet(.english)
        let invalid: [(String, Any)] = [("schema", 2), ("schema", true), ("id", "plan_accuracy"),
                                        ("language", "zh-Hant"), ("sourceSHA256", "old"), ("dose", 5)]
        for (key, value) in invalid {
            var table = valid
            table[key] = value
            try assertRejected(table, reason: key)
        }
    }

    func test_load_invalidDisplayPaths_rejectsWholeTable() throws {
        var table = try packet(.english)
        let original = try XCTUnwrap(table["strings"] as? [String: String])
        let path = "plan_beginner.stage01.lesson03/summary"
        for value in [nil, "", " \n\t"] as [String?] {
            var strings = original
            strings[path] = value
            table["strings"] = strings
            try assertRejected(table, reason: path)
        }
        table["strings"] = original.merging(["drillId": "drill_c001"]) { _, new in new }
        try assertRejected(table, reason: "unexpected business key")
    }

    func test_load_sourceWhitespaceChanges_rejectsStaleTranslation() throws {
        var table = try packet(.english)
        let suffix = Data("\n".utf8)
        try assertRejected(table, reason: "changed raw bytes", sourceSuffix: suffix)
        let changed = try source() + suffix
        table["sourceSHA256"] = SHA256.hash(data: changed).map { String(format: "%02x", $0) }.joined()
        try assertRejected(table, reason: "rehashed unreviewed plan", sourceSuffix: suffix)
    }

    func test_load_missingOrCorruptResources_rejectsWholeTable() {
        let missing = CuePlanText.load(language: .english) { _ in throw CocoaError(.fileNoSuchFile) }
        assertOriginal(missing, reason: "missing source")
        let corrupt = CuePlanText.load(language: .english) { path in
            if path.hasPrefix("Plans/") { return try self.source() }
            return Data("{".utf8)
        }
        assertOriginal(corrupt, reason: "corrupt translation")
    }

    private func source() throws -> Data {
        let url = try XCTUnwrap(Bundle.main.url(forResource: planID, withExtension: "json", subdirectory: "Plans"))
        return try Data(contentsOf: url)
    }

    private func packet(_ language: CueLanguage) throws -> [String: Any] {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "CuePlan-" + language.rawValue, withExtension: "json"))
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    }

    private func assertRejected(_ table: [String: Any], reason: String, sourceSuffix: Data = Data()) throws {
        let sourceData = try source() + sourceSuffix
        let translation = try JSONSerialization.data(withJSONObject: table)
        let result = CuePlanText.load(language: .english) { path in
            path.hasPrefix("Plans/") ? sourceData : translation
        }
        assertOriginal(result, reason: reason)
    }

    private func assertOriginal(_ plan: CuePlanText, reason: String) {
        XCTAssertTrue(plan.isFallback, reason)
        XCTAssertEqual(plan.text("nameZh", fallback: "基本功"), "基本功", reason)
        XCTAssertEqual(plan.text(title, fallback: "定杆停点"), "定杆停点", reason)
    }
    #else
    func test_resolve_releaseWithPilotLanguage_returnsOriginal() {
        for language in CueLanguage.allCases {
            let plan = CuePlanText.resolve(planID: planID, language: language)
            XCTAssertFalse(plan.isFallback)
            XCTAssertEqual(plan.text(title, fallback: "定杆停点"), "定杆停点")
        }
    }
    #endif
}
