import CryptoKit
import XCTest
@testable import CuePhys

final class CueDrillTextTests: XCTestCase {
    private let straight = "drill_c001"
    private let stop = "drill_c010"
    private let sidespin = "drill_c076"

    private func resource(_ path: String) throws -> Data {
        let root = try XCTUnwrap(Bundle.main.resourceURL)
        return try Data(contentsOf: root.appendingPathComponent(path))
    }

    private func source(_ id: String) throws -> Data {
        let category = id == sidespin ? "accuracy" : "fundamentals"
        return try resource("Drills/\(category)/\(id).json")
    }

    private func drill(_ id: String) throws -> DrillContent {
        try JSONDecoder().decode(DrillContent.self, from: source(id))
    }

    private func assertOriginal(_ result: CueDrillText, _ drill: DrillContent, fallback: Bool) throws {
        XCTAssertEqual(result.isFallback, fallback)
        XCTAssertFalse(result.isLocalized)
        XCTAssertNil(result.landscapeDescription)
        XCTAssertNil(result.details(for: .portrait))
        XCTAssertNil(result.details(for: .landscape))
        XCTAssertEqual(result.name, drill.nameZh)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        XCTAssertEqual(try encoder.encode(result.sections), try encoder.encode(drill.tutorial?.sections))
        XCTAssertEqual(try encoder.encode(result.formations), try encoder.encode(drill.tutorial?.formations))
    }

    func test_resolve_simplifiedAndUnrelated_passThrough() throws {
        let input = try drill(straight)
        try assertOriginal(.resolve(drill: input, language: .simplified), input, fallback: false)
        let changed = try changedDrill { $0["id"] = "custom" }
        try assertOriginal(.resolve(drill: changed, language: .english), changed, fallback: false)
    }

    private func changedDrill(_ id: String? = nil, _ mutate: (inout [String: Any]) throws -> Void) throws -> DrillContent {
        var payload = try XCTUnwrap(JSONSerialization.jsonObject(with: source(id ?? stop)) as? [String: Any])
        try mutate(&payload)
        return try JSONDecoder().decode(DrillContent.self, from: JSONSerialization.data(withJSONObject: payload))
    }

    func test_resolve_sidespinWithoutPublishedTable_keepsBothOriginalFormations() throws {
        let input = try drill(sidespin)
        for language in CueLanguage.allCases {
            #if DEBUG
            var requested = false
            let value = CueDrillText.resolve(drill: input, language: language) { path in
                if path == "CueDrill-\(sidespin)-\(language.rawValue).json" {
                    requested = true
                    throw CocoaError(.fileNoSuchFile)
                }
                return try resource(path)
            }
            XCTAssertEqual(requested, language != .simplified)
            try assertOriginal(value, input, fallback: language != .simplified)
            #else
            try assertOriginal(.resolve(drill: input, language: language), input, fallback: false)
            #endif
        }
    }

    #if DEBUG
    func testEntireInternalCatalogLoadsBothLanguagesWithoutChangingRawNames() throws {
        let entries = CueDrillText.contentIndex
        XCTAssertEqual(entries.count, 86)
        XCTAssertEqual(CueDrillText.reviewed.lessons.count, 74)
        for language in [CueLanguage.english, .traditional] {
            var lessons = 0
            for (id, item) in entries.sorted(by: { $0.key < $1.key }) {
                if let drills = item.drills {
                    let source = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: id))
                    let text = CuePlanText.resolve(planID: id, language: language)
                    XCTAssertFalse(text.isFallback, id)
                    XCTAssertFalse(text.text("nameZh", fallback: "").isEmpty, id)
                    XCTAssertEqual(text.text("nameZh", fallback: "旧记录"), "旧记录")
                    for stage in source.stages {
                        for lesson in stage.lessons {
                            lessons += 1
                            XCTAssertFalse(text.text(lesson.id + "/title", fallback: "").isEmpty, lesson.id)
                            XCTAssertFalse(text.text(lesson.id + "/summary", fallback: "").isEmpty, lesson.id)
                        }
                    }
                    XCTAssertTrue(drills.isSubset(of: Set(CueDrillText.reviewed.lessons.keys)))
                } else {
                    let source = try XCTUnwrap(CueDrillText.currentSource(id: id, language: language), id)
                    let original = source.nameZh
                    let text = CueDrillText.resolve(drill: source, language: language)
                    XCTAssertTrue(text.isLocalized, id)
                    XCTAssertFalse(text.isFallback, id)
                    XCTAssertEqual(source.nameZh, original)
                    XCTAssertEqual(CueDrillText.currentName(id: id, original: "旧记录", language: language), "旧记录")
                }
            }
            XCTAssertEqual(lessons, 129)
        }
    }

    func test_currentName_requiresOriginalPairAndKeepsUserCopy() throws {
        for (id, original, traditional, english) in [
            (straight, "半台直线球", "半檯直線球", "Half-Table Straight Shots"),
            (stop, "定杆停点", "定桿停點", "Stop Shots"),
            (sidespin, "小角度带塞", "小角度加側旋", "Small-Angle Cuts with Sidespin")
        ] {
            let input = try drill(id)
            for (language, expected) in [(CueLanguage.simplified, original), (.traditional, traditional), (.english, english)] {
                let current = CueDrillText.currentSource(id: id, language: language)
                XCTAssertEqual(current?.nameZh, language == .simplified ? nil : original)
                XCTAssertNil(CueDrillText.currentSource(id: "user", language: language))
                XCTAssertEqual(CueDrillText.currentName(id: id, original: original, language: language), expected)
                XCTAssertEqual(CueDrillText.resolve(drill: input, language: language).name, expected)
                for name in [original + " / A", "我的 {title}", "  " + original, "", id == straight ? "定杆停点" : "半台直线球"] {
                    XCTAssertEqual(CueDrillText.currentName(id: id, original: name, language: language), name)
                }
                XCTAssertEqual(CueDrillText.currentName(id: "user", original: original, language: language), original)
            }
            XCTAssertEqual(input.nameZh, original)
        }
    }

    @MainActor
    func testReferencedTitlesFindOnlyTheOriginalDrillAfterEnrollment() throws {
        for (category, id, terms) in [
            ("fundamentals", "drill_c009", ["底袋直線出桿"]),
            ("fundamentals", "drill_c022", ["直線推母球", "Sending the Cue Ball Straight"]),
            ("fundamentals", "drill_c023", ["對角線控球", "Diagonal Shots"]),
            ("cueAction", "drill_c014", ["定桿距離階梯", "Stop Shot Distance Ladder"])
        ] {
            let bytes = try resource("Drills/\(category)/\(id).json")
            let original = try JSONDecoder().decode(DrillContent.self, from: bytes)
            let names = DrillListViewModel.searchableNames(original)
            for term in terms { XCTAssertTrue(names.contains(term.lowercased()), term) }
            XCTAssertTrue(names.contains(original.nameZh.lowercased()))
            XCTAssertTrue(names.contains(original.nameEn.lowercased()))
            for language in [CueLanguage.traditional, .english] {
                let local = CueDrillText.resolve(drill: original, language: language)
                XCTAssertTrue(local.isLocalized)
                XCTAssertFalse(local.isFallback)
                XCTAssertTrue(names.contains(local.name.lowercased()))
            }
            var changed = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
            changed["nameZh"] = "我的練習"
            let custom = try JSONDecoder().decode(DrillContent.self, from: JSONSerialization.data(withJSONObject: changed))
            XCTAssertTrue(CueDrillText.searchAliases(custom).isEmpty)
            XCTAssertTrue(CueDrillText.searchAliases(original, read: { _ in Data() }).isEmpty)
            if id == "drill_c014" {
                let aliases = CueDrillText.searchAliases(original, registry: .init(posterSHA256: "", lessons: [:])) { path in
                    if path.hasSuffix("-zh-Hant.json") { return Data() }
                    return try resource(path)
                }
                XCTAssertTrue(aliases.isEmpty)
            }
        }
    }

    func test_searchAliases_artworkAndPartialEnrollment_keepIndependentPlanReferences() throws {
        let id = "drill_c022"
        let data = try source(id)
        let input = try JSONDecoder().decode(DrillContent.self, from: data)
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        let original = "直線推母球"
        let english = "Sending the Cue Ball Straight"
        let sourcePath = "Drills/fundamentals/" + id + ".json"
        let invalid = CueDrillText.Table(sha256: digest, mapping: .init(roles: [:], landscape: [:]))
        func check(_ tables: [CueLanguage: CueDrillText.Table], _ expected: [String], paths: [String]) {
            let lesson = CueDrillText.Lesson(category: "fundamentals", sourceSHA256: digest, tables: tables)
            let registry = CueDrillText.Registry(posterSHA256: "", lessons: [id: lesson])
            var reads = [String]()
            let aliases = CueDrillText.searchAliases(input, registry: registry) { path in
                reads.append(path)
                guard path == sourcePath else { throw CocoaError(.fileNoSuchFile) }
                return data
            }
            XCTAssertEqual(aliases, expected)
            XCTAssertEqual(reads, [sourcePath] + paths)
        }
        check([:], [original, english], paths: [])
        check([.english: invalid], [original], paths: ["CueDrill-drill_c022-en.json"])
        check([.traditional: invalid], [english], paths: ["CueDrill-drill_c022-zh-Hant.json"])
    }

    func test_searchAliases_readOnlyTheMatchingSourceAndSignedTitles() throws {
        let input = try drill(sidespin)
        var paths = [String]()
        let names = CueDrillText.searchAliases(input) { path in
            paths.append(path)
            return try resource(path)
        }
        XCTAssertEqual(names, ["小角度加側旋", "Small-Angle Cuts with Sidespin"])
        XCTAssertEqual(paths, ["Drills/accuracy/drill_c076.json", "CueDrill-drill_c076-zh-Hant.json",
                               "CueDrill-drill_c076-en.json"])
        let changed = try changedDrill(sidespin) { $0["description"] = "new revision" }
        XCTAssertTrue(CueDrillText.searchAliases(changed).isEmpty)
        let partial = CueDrillText.searchAliases(input) { path in
            if path.hasSuffix("-en.json") { return Data() }
            return try resource(path)
        }
        XCTAssertEqual(partial, ["小角度加側旋"])
    }

    func test_registryIsLazyAndCachesFailuresByLessonAndLanguage() throws {
        var paths = [String]()
        let cache = CueDrillText.Cache(registry: CueDrillText.reviewed, read: { path in
            paths.append(path)
            if path == "CueDrill-drill_c010-en.json" { throw CocoaError(.fileNoSuchFile) }
            return try self.resource(path)
        })
        XCTAssertNil(cache.candidate(id: stop, language: .simplified))
        XCTAssertNil(cache.candidate(id: "unregistered", language: .english))
        XCTAssertTrue(paths.isEmpty)
        for _ in 0..<2 { XCTAssertNil(cache.candidate(id: stop, language: .english)) }
        XCTAssertEqual(paths, ["Drills/fundamentals/drill_c010.json", "CueDrill-drill_c010-en.json"])
        XCTAssertNotNil(cache.candidate(id: stop, language: .traditional))
        let cold = paths
        XCTAssertNotNil(cache.candidate(id: stop, language: .traditional))
        XCTAssertEqual(paths, cold)
        XCTAssertFalse(paths.contains(where: { $0.contains("drill_c076") }))
        XCTAssertNotNil(cache.candidate(id: straight, language: .english))
        XCTAssertTrue(CueDrillText.resolve(drill: try drill(stop), language: .english).isLocalized)
    }

    func test_details_bothPilots_rotateOnlyReviewedFieldsAndKeepTutorialPortrait() throws {
        let order = [straight: ["057106cb09f84f21", "3c6583b0e8b71adf", "0cff4cf01793401e"],
                     stop: ["ffbd4f2e45f63a41", "a72098541355e47b", "837dc4aeec1168a4"]]
        for id in [straight, stop] {
            let input = try drill(id)
            for language in [CueLanguage.english, .traditional] {
                let raw = try resource("CueDrill-\(id)-\(language.rawValue).json")
                let packet = try XCTUnwrap(JSONSerialization.jsonObject(with: raw) as? [String: Any])
                let strings = try XCTUnwrap(packet["strings"] as? [String: String])
                let description = try XCTUnwrap(strings["description"])
                let criteria = try XCTUnwrap(strings["standardCriteria"])
                let points = try XCTUnwrap(order[id]).map { try XCTUnwrap(strings["coaching/\($0)/text"]) }
                let display = CueDrillText.resolve(drill: input, language: language)
                let portrait = try XCTUnwrap(display.details(for: .portrait))
                XCTAssertEqual(portrait.description, description)
                XCTAssertEqual(portrait.standardCriteria, criteria)
                XCTAssertEqual(portrait.coachingPoints, points)

                let from = language == .english ? "bottom left corner pocket" : "左下角袋"
                let to = language == .english ? "top left corner pocket" : "左上角袋"
                XCTAssertTrue(description.contains(from))
                XCTAssertEqual(criteria.contains(from), id == stop)
                XCTAssertEqual(points.map { $0.contains(from) }, [id == straight, false, false])
                let horizontal = try XCTUnwrap(display.details(for: .landscape))
                XCTAssertEqual(horizontal.description, description.replacingOccurrences(of: from, with: to))
                XCTAssertEqual(display.landscapeDescription, horizontal.description)
                XCTAssertEqual(horizontal.standardCriteria,
                               id == stop ? criteria.replacingOccurrences(of: from, with: to) : criteria)
                var expected = points
                if id == straight { expected[0] = points[0].replacingOccurrences(of: from, with: to) }
                XCTAssertEqual(horizontal.coachingPoints, expected)
                XCTAssertEqual(display.details(for: .portrait), portrait)
                let shots = try XCTUnwrap(display.sections).filter { $0.params != nil }
                XCTAssertEqual(shots.count, id == straight ? 5 : 7)
                for shot in shots {
                    XCTAssertTrue(shot.title.contains(language == .english ? "bottom left corner" : "左下角袋"))
                }
            }
        }
    }

    func test_details_changedSourceFieldsWithWarmCache_fallBackTogetherAndRecover() throws {
        for id in [straight, stop] {
            let input = try drill(id)
            let edited = try changedDrill(id) { $0["description"] = "说明修订" }
            let altered = try changedDrill(id) { $0["standardCriteria"] = "要求修订" }
            let reordered = try changedDrill(id) { $0["coachingPoints"] = Array(input.coachingPoints.reversed()) }
            for language in [CueLanguage.english, .traditional] {
                let warm = CueDrillText.resolve(drill: input, language: language)
                XCTAssertNotNil(warm.details(for: .landscape))
                for revision in [edited, altered, reordered] {
                    try assertOriginal(.resolve(drill: revision, language: language), revision, fallback: true)
                }
                let recovered = CueDrillText.resolve(drill: input, language: language)
                XCTAssertEqual(recovered.details(for: .landscape), warm.details(for: .landscape))
                XCTAssertEqual(recovered.details(for: .portrait), warm.details(for: .portrait))
            }
        }
    }

    func test_load_pilotDirectionAndFieldCorruption_rejectsWholeTable() throws {
        for id in [straight, stop] {
            for language in [CueLanguage.english, .traditional] {
                let path = "CueDrill-\(id)-\(language.rawValue).json"
                let packet = try XCTUnwrap(JSONSerialization.jsonObject(with: resource(path)) as? [String: Any])
                let fields = try XCTUnwrap(packet["strings"] as? [String: String])
                func load(_ changed: [String: String], useBundlePin: Bool = false) throws -> CueDrillText.Candidate? {
                    var copy = packet
                    copy["strings"] = changed
                    let bytes = try JSONSerialization.data(withJSONObject: copy, options: .sortedKeys)
                    // Exercise semantic checks even when the supplied bytes match their test-only pin.
                    let live = CueDrillText.reviewed
                    let lesson = try XCTUnwrap(live.lessons[id])
                    let table = try XCTUnwrap(lesson.tables[language])
                    let digest = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
                    let isolated = CueDrillText.Registry(posterSHA256: live.posterSHA256, lessons: [
                        id: .init(category: lesson.category, sourceSHA256: lesson.sourceSHA256, tables: [
                            language: .init(sha256: digest, mapping: table.mapping)
                        ])
                    ])
                    return CueDrillText.load(id: id, language: language, registry: useBundlePin ? live : isolated) { file in
                        if file == path { return bytes }
                        return try self.resource(file)
                    }
                }
                // Reordered and compacted JSON alone must still decode.
                XCTAssertNotNil(try load(fields))
                var rephrased = fields
                rephrased["description"] = try XCTUnwrap(fields["description"]) + "!"
                XCTAssertNotNil(try load(rephrased))
                XCTAssertNil(try load(fields, useBundlePin: true))
                XCTAssertNil(try load(rephrased, useBundlePin: true))
                let from = language == .english ? "bottom left corner pocket" : "左下角袋"
                let to = language == .english ? "top left corner pocket" : "左上角袋"
                let focal = "coaching/057106cb09f84f21/text"
                let rotating = id == straight ? focal : "standardCriteria"
                let staticField = id == straight ? "standardCriteria" : "coaching/ffbd4f2e45f63a41/text"
                let original = try XCTUnwrap(fields[rotating])
                let criteria = try XCTUnwrap(fields["standardCriteria"])
                let count = id == straight ? (language == .english ? "five" : "五") : "3"
                let first = "tutorial/manual01/\(id)_s01/"
                let second = "tutorial/manual01/\(id)_s02/"
                let invalid: [(String, String?)] = [
                    (rotating, nil), (staticField, nil), (rotating, " \n"),
                    (rotating, original.replacingOccurrences(of: from, with: to)),
                    (rotating, original + from), (rotating, original + to),
                    (staticField, from), ("description", original),
                    ("standardCriteria", criteria.replacingOccurrences(of: count, with: "9")),
                    (first + "title", to), (first + "title", fields[second + "title"]),
                    (first + "caption", fields[second + "caption"]),
                    (first + "caption", "1 · 9.9°")
                ]
                for (key, replacement) in invalid {
                    var changed = fields
                    changed[key] = replacement
                    XCTAssertNil(try load(changed), "\(path) \(key)")
                }
            }
        }
    }

    func test_loadDrillFromBundle_pilotUsesOnlyLocalSourcesAndPreservesScoring() async throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        for (id, rounds) in [(straight, 5), (stop, 7)] {
            let loaded = await DrillContentService.shared.loadDrillFromBundle(id: id)
            let input = try XCTUnwrap(loaded)
            XCTAssertEqual(input.id, id)
            let dose = TrainingDoseResolver.resolve(content: input)
            XCTAssertEqual(dose.plannedSets.map(\.targetBalls), Array(repeating: 15, count: rounds))
            XCTAssertTrue(dose.plannedSets.allSatisfy { $0.mode == .repetition && $0.formationToken == nil })

            for language in [CueLanguage.traditional, .english] {
                // Allow only the source, its locale table, the shared manifest and referenced HEICs.
                let sourcePath = "Drills/fundamentals/\(id).json"
                let tablePath = "CueDrill-\(id)-\(language.rawValue).json"
                let manifest = "CueTutorialFigures.json"
                var files = try [sourcePath: source(id), tablePath: resource(tablePath), manifest: resource(manifest)]
                for image in try XCTUnwrap(input.tutorial?.sections).compactMap(\.image) {
                    let path = "TutorialFigures/\(image).heic"
                    files[path] = try resource(path)
                }
                XCTAssertEqual(files.count, rounds + 4)
                var requested = Set<String>()
                let candidate = try XCTUnwrap(CueDrillText.load(id: id, language: language) { path in
                    requested.insert(path)
                    return try XCTUnwrap(files[path], path)
                })
                XCTAssertEqual(requested, Set(files.keys))
                let local = candidate.display(for: input)
                let display = CueDrillText.resolve(drill: input, language: language)
                XCTAssertTrue(local.isLocalized && display.isLocalized)
                XCTAssertEqual(display.name, local.name)
                XCTAssertEqual(display.landscapeDescription, local.landscapeDescription)
                XCTAssertEqual(try encoder.encode(display.sections), try encoder.encode(local.sections))
                XCTAssertEqual(TrainingDoseResolver.resolve(content: input), dose)
            }
        }
    }

    func test_resolve_warmPilotWithChangedOrMissingTutorial_neverReusesTranslatedSections() throws {
        let bundled = try XCTUnwrap(DrillContentService.decodeDrillFromBundle(id: stop))
        let languages: [CueLanguage] = [.english, .traditional]
        for language in languages {
            XCTAssertTrue(CueDrillText.resolve(drill: bundled, language: language).isLocalized)
        }

        // Keep the installed bundle immutable. Decode alternate revisions with the
        // same production decoder and ID, then run each through the warm resolver.
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: file) }
        for missing in [false, true] {
            var payload = try XCTUnwrap(JSONSerialization.jsonObject(with: source(stop)) as? [String: Any])
            if missing {
                payload.removeValue(forKey: "tutorial")
            } else {
                var tutorial = try XCTUnwrap(payload["tutorial"] as? [String: Any])
                var sections = try XCTUnwrap(tutorial["sections"] as? [[String: Any]])
                let shot = try XCTUnwrap(sections.firstIndex { $0["image"] as? String == "drill_c010_s04" })
                sections[shot]["content"] = "第四杆修订说明"
                tutorial["sections"] = sections
                payload["tutorial"] = tutorial
            }
            try JSONSerialization.data(withJSONObject: payload).write(to: file, options: .atomic)
            let revision = BundledContentResource(bundle: .main, contentVersion: missing ? "missing" : "edited",
                                                 kind: "drill", id: stop, url: file, diagnosticName: file.lastPathComponent)
            let incoming = try XCTUnwrap(DrillContentService.decode(revision))
            XCTAssertEqual(incoming.id, bundled.id)
            XCTAssertEqual(incoming.tutorial == nil, missing)
            if !missing {
                XCTAssertEqual(incoming.tutorial?.sections?.first { $0.image == "drill_c010_s04" }?.content,
                               "第四杆修订说明")
            }
            for language in languages {
                try assertOriginal(.resolve(drill: incoming, language: language), incoming, fallback: true)
                XCTAssertTrue(CueDrillText.resolve(drill: bundled, language: language).isLocalized)
            }
        }
    }

    func test_resolve_bothDrills_andLanguageChanges_preserveMediaAndReadings() throws {
        for id in [straight, stop] {
            let input = try drill(id)
            let original = try XCTUnwrap(input.tutorial?.sections)
            for language in [CueLanguage.english, .traditional, .english] {
                let result = CueDrillText.resolve(drill: input, language: language)
                XCTAssertFalse(result.isFallback)
                XCTAssertTrue(result.isLocalized)
                let preview = try XCTUnwrap(result.landscapeDescription)
                XCTAssertTrue(preview.contains(language == .english ? "top left corner pocket" : "左上角袋"))
                XCTAssertFalse(preview.contains(language == .english ? "bottom left corner pocket" : "左下角袋"))
                XCTAssertEqual(result.name, language.text(id == straight ? .halfTableStraight : .stopShots))
                let sections = try XCTUnwrap(result.sections)
                XCTAssertEqual(sections.count, original.count)
                for (before, after) in zip(original, sections) {
                    XCTAssertEqual(after.image, before.image)
                    XCTAssertEqual(after.clip, before.clip)
                    XCTAssertEqual(after.params?.spinX, before.params?.spinX)
                    XCTAssertEqual(after.params?.spinY, before.params?.spinY)
                    XCTAssertEqual(after.params?.velocity, before.params?.velocity)
                    XCTAssertEqual(after.items?.count, before.items?.count)
                    XCTAssertEqual(after.content?.isEmpty, before.content?.isEmpty)
                }
                if id == straight {
                    let item = try XCTUnwrap(sections.compactMap(\.items).first?.first)
                    XCTAssertEqual(item.label, language == .english
                                   ? "Steering the cue after you get down on a new shot" : "換位置後，趴下來才轉動球桿找方向")
                } else {
                    let shot = try XCTUnwrap(sections.first { $0.image == "drill_c010_s04" })
                    XCTAssertEqual(shot.title, language == .english
                                   ? "Shot 4 · 8 ball to the bottom left corner" : "第 4 桿 · 8 號球進左下角袋")
                }
            }
            try assertOriginal(.resolve(drill: input, language: .simplified), input, fallback: false)
        }
    }

    func test_resolve_sameIDDifferentRevision_returnsWholeIncomingDrill() throws {
        let renamed = try changedDrill { $0["nameZh"] = "改名" }
        let reordered = try changedDrill { payload in
            var tutorial = try XCTUnwrap(payload["tutorial"] as? [String: Any])
            let sections = try XCTUnwrap(tutorial["sections"] as? [[String: Any]])
            tutorial["sections"] = Array(sections.reversed())
            payload["tutorial"] = tutorial
        }
        let changedDose = try changedDrill { payload in
            var sets = try XCTUnwrap(payload["sets"] as? [String: Any])
            sets["defaultSets"] = 12
            payload["sets"] = sets
        }
        for input in [renamed, reordered, changedDose] {
            try assertOriginal(.resolve(drill: input, language: .english), input, fallback: true)
        }
        XCTAssertTrue(CueDrillText.resolve(drill: try drill(stop), language: .english).isLocalized)
    }

    private func reject(_ mutate: (inout [String: Any]) throws -> Void) throws {
        let input = try resource("CueDrill-\(straight)-en.json")
        var packet = try XCTUnwrap(JSONSerialization.jsonObject(with: input) as? [String: Any])
        try mutate(&packet)
        let table = try JSONSerialization.data(withJSONObject: packet)
        let raw = try source(straight)
        XCTAssertNil(CueDrillText.load(id: straight, language: .english) { path in
            if path.hasPrefix("Drills/") { return raw }
            if path.hasPrefix("CueDrill-") { return table }
            return try self.resource(path)
        })
    }

    func test_load_singleFormationMissingCorruptOrSwappedArtwork_rejectsWholeDrill() throws {
        for id in [straight, stop] {
            let path = "TutorialFigures/\(id)_s04.heic"
            let wrong = try resource("TutorialFigures/\(id)_s05.heic")
            for value in [nil, Data([0xFF]), wrong] as [Data?] {
                var reached = false
                let result = CueDrillText.load(id: id, language: .english) { file in
                    guard file == path else { return try self.resource(file) }
                    reached = true
                    guard let value else { throw CocoaError(.fileNoSuchFile) }
                    return value
                }
                XCTAssertTrue(reached)
                XCTAssertNil(result)
            }
            XCTAssertNil(CueDrillText.load(id: id, language: .traditional) { file in
                if file == "CueTutorialFigures.json" { return Data("{}".utf8) }
                return try self.resource(file)
            })
        }
    }

    func test_load_swappedFormationPosters_rejectsCandidate() throws {
        var reached = false
        let result = CueDrillText.load(id: sidespin, language: .english) { file in
            if file == "TutorialFigures/drill_c076_manual02_s01.heic" {
                reached = true
                return try self.resource("TutorialFigures/drill_c076_manual01_s01.heic")
            }
            return try self.resource(file)
        }
        XCTAssertTrue(reached)
        XCTAssertNil(result)
    }

    func test_load_repeatedHeaderOrEscapedPath_neverSelectsOneValue() throws {
        let path = "CueDrill-\(stop)-en.json"
        let text = String(decoding: try resource(path), as: UTF8.self)
        let duplicated = text.replacingOccurrences(of: #""nameZh":"#, with: #""name\u005Ah":"Old","nameZh":"#)
        XCTAssertNotEqual(duplicated, text)
        for invalid in [duplicated, #"{"schema":1,"# + String(text.dropFirst())] {
            XCTAssertNil(CueDrillText.load(id: stop, language: .english) { file in
                if file == path { return Data(invalid.utf8) }
                return try self.resource(file)
            })
        }
    }

    func test_load_reorderedSectionsWithRehashedPacket_requiresReview() throws {
        let raw = try source(stop)
        var payload = try XCTUnwrap(JSONSerialization.jsonObject(with: raw) as? [String: Any])
        var tutorial = try XCTUnwrap(payload["tutorial"] as? [String: Any])
        var sections = try XCTUnwrap(tutorial["sections"] as? [[String: Any]])
        sections.swapAt(2, 3)
        tutorial["sections"] = sections
        payload["tutorial"] = tutorial
        let changed = try JSONSerialization.data(withJSONObject: payload)
        let path = "CueDrill-\(stop)-en.json"
        var packet = try XCTUnwrap(JSONSerialization.jsonObject(with: resource(path)) as? [String: Any])
        packet["sourceSHA256"] = SHA256.hash(data: changed).map { String(format: "%02x", $0) }.joined()
        let bytes = try JSONSerialization.data(withJSONObject: packet)
        XCTAssertNil(CueDrillText.load(id: stop, language: .english) { file in
            if file.hasPrefix("Drills/") { return changed }
            if file == path { return bytes }
            return try self.resource(file)
        })
    }

    func test_load_invalidHeader_rejectsTable() throws {
        let invalid: [(String, Any)] = [("schema", true), ("schema", 2), ("language", "zh-Hant"),
                                        ("id", stop), ("sourceSHA256", "old"), ("dose", 10)]
        for (key, value) in invalid { try reject { $0[key] = value } }
    }

    func test_load_missingBlankAndUnexpectedPaths_rejectsTable() throws {
        let item = "tutorial/manual01/corrections/items/fb4b53e6dbf465c7/text"
        let invalid: [(String, String?)] = [(item, nil), ("standardCriteria", " \n"),
                                            (item, "Ball \u{202e}12"), (item, "\u{2800}"),
                                            (item, "Pocket \u{fffd}"),
                                            ("description", "top right corner pocket"),
                                            ("description", "bottom left corner pocket twice bottom left corner pocket"),
                                            ("coaching/057106cb09f84f21/text", nil),
                                            ("tutorial/manual01/drill_c001_s03/content", "invented"),
                                            ("sets", "3")]
        for (path, value) in invalid {
            try reject { packet in
                var strings = try XCTUnwrap(packet["strings"] as? [String: String])
                strings[path] = value
                packet["strings"] = strings
            }
        }
    }

    func test_load_missingCorruptOrChangedSource_rejectsTable() throws {
        let raw = try source(stop)
        let table = try resource("CueDrill-\(stop)-en.json")
        XCTAssertNil(CueDrillText.load(id: stop, language: .english) { _ in throw CocoaError(.fileNoSuchFile) })
        for (input, candidate) in [(raw, Data("{".utf8)), (raw + Data("\n".utf8), table), (try source(straight), table)] {
            XCTAssertNil(CueDrillText.load(id: stop, language: .english) { path in
                path.hasPrefix("Drills/") ? input : candidate
            })
        }
    }

    // Independent C09 D0 fixture. Every value is its own field path, never a translation.
    private func sidespinPacket(_ language: CueLanguage) -> [String: Any] {
        var keys = ["nameZh", "description", "standardCriteria"]
        keys += ["9f9047f0f336beea", "8e8c49ccc809406b", "75f725e7649cd196"].map { "coaching/\($0)/text" }
        let items = ["manual01": ["7aaaa4582bc3766c", "7da39dbd64b5d2fe", "b314236c2bca966c"],
                     "manual02": ["a2268eb8d2a03266", "d708f83d173fc1c0", "258f706f51c62724"]]
        for (token, labels) in items {
            let base = "tutorial/\(token)/"
            keys += ["title", "principle/title", "principle/content", "practice/title", "practice/content",
                     "corrections/title"].map { base + $0 }
            for label in labels {
                keys += ["label", "text"].map { base + "corrections/items/\(label)/" + $0 }
            }
            for suffix in ["initial"] + (1...14).map({ String(format: "s%02d", $0) }) {
                keys += ["title", "content", "caption"].map { base + "drill_c076_\(token)_\(suffix)/" + $0 }
            }
        }
        XCTAssertEqual(keys.count, 120)
        return ["schema": 1, "id": sidespin, "language": language.rawValue,
                "sourceSHA256": "487d976918a5dfb7554433fa7ea7518b39667b4cf3a92dbc39e1c79fb988557b",
                "strings": Dictionary(uniqueKeysWithValues: keys.map { ($0, $0) })]
    }

    func testPreviewChecksRevisionsAndDoesNotActivateTheDraft() throws {
        let raw = try source(sidespin)
        let packet = try JSONSerialization.data(withJSONObject: sidespinPacket(.english))
        func digest(_ data: Data) -> String {
            SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        }
        let roles = ["带塞进球，也看吃库后的路线": "principle", "换成角袋，重新看厚薄和第一库": "principle",
                     "常见错误与纠正": "corrections", "练习提醒": "practice"]
        func preview(_ replacements: [String: String], input: Data? = nil, table: Data? = nil) throws -> CueDrillText {
            try CueDrillText.preview(source: input ?? raw, sourceRevision: digest(raw), language: .english,
                                     packet: table ?? packet, packetRevision: digest(packet),
                                     mapping: .init(roles: roles, landscape: replacements))
        }
        let result = try preview(["description": "Landscape"])
        XCTAssertEqual(result.details(for: .portrait)?.description, "description")
        XCTAssertEqual(result.landscapeDescription, "Landscape")
        XCTAssertEqual(result.formations?.last?.title, "tutorial/manual02/title")
        XCTAssertThrowsError(try preview(["tutorial/manual02/title": "Landscape"]))
        XCTAssertThrowsError(try preview(["description": "description"]))
        XCTAssertThrowsError(try preview([:], input: raw + Data([32])))
        XCTAssertThrowsError(try preview([:], table: packet + Data([32])))
        let original = try drill(sidespin)
        let live = CueDrillText.resolve(drill: original, language: .english)
        XCTAssertEqual(live.name, "Small-Angle Cuts with Sidespin")
        XCTAssertEqual(live.formations?.last?.title, "Layout 2 · Bottom left corner")
        XCTAssertNotEqual(live.formations?.last?.title, result.formations?.last?.title)
    }

    private func loadSidespin(_ language: CueLanguage, missing: String? = nil,
                              mutate: (inout [String: Any]) throws -> Void = { _ in }) throws -> CueDrillText.Candidate? {
        let name = "CueDrill-\(sidespin)-\(language.rawValue).json"
        let raw = language == .simplified ? Data() : try resource(name)
        var packet = raw.isEmpty ? [:] : try XCTUnwrap(JSONSerialization.jsonObject(with: raw) as? [String: Any])
        let original = packet as NSDictionary
        try mutate(&packet)
        let data = original.isEqual(to: packet) ? raw : try JSONSerialization.data(withJSONObject: packet)
        return CueDrillText.load(id: sidespin, language: language) { path in
            if path == missing { throw CocoaError(.fileNoSuchFile) }
            if path == name { return data }
            return try resource(path)
        }
    }

    @MainActor
    func test_sidespinSearchAndRotation_keepPortraitLayoutTitlesAndSpin() throws {
        let input = try drill(sidespin)
        let names = DrillListViewModel.searchableNames(input)
        for name in [input.nameZh, input.nameEn, "小角度加側旋", "Small-Angle Cuts with Sidespin"] {
            XCTAssertTrue(names.contains(name.lowercased()))
        }
        for language in [CueLanguage.english, .traditional] {
            let result = CueDrillText.resolve(drill: input, language: language)
            let portrait = try XCTUnwrap(result.details(for: .portrait))
            let landscape = try XCTUnwrap(result.details(for: .landscape))
            let en = language == .english
            let side = en ? ("left side pocket", "top side pocket") : ("左側中袋", "上中袋")
            let corner = en ? ("bottom left corner pocket", "top left corner pocket") : ("左下角袋", "左上角袋")
            XCTAssertEqual(landscape.description, portrait.description)
            XCTAssertEqual(landscape.coachingPoints, portrait.coachingPoints)
            XCTAssertTrue(portrait.standardCriteria.contains(side.0))
            XCTAssertTrue(portrait.standardCriteria.contains(corner.0))
            XCTAssertEqual(landscape.standardCriteria, portrait.standardCriteria
                .replacingOccurrences(of: side.0, with: side.1).replacingOccurrences(of: corner.0, with: corner.1))
            XCTAssertEqual(result.formations?.map(\.title), en
                ? ["Layout 1 · Left side pocket", "Layout 2 · Bottom left corner"]
                : ["球形 1 · 左側中袋", "球形 2 · 左下角袋"])
        }
        try assertOriginal(.resolve(drill: input, language: .simplified), input, fallback: false)
    }

    func test_sidespinSwappedProseOrMissingArtFallsBackAsAUnit() throws {
        let input = try drill(sidespin)
        for language in [CueLanguage.english, .traditional] {
            for path in ["CueDrill-\(sidespin)-\(language.rawValue).json", "CueTutorialFigures.json",
                         "TutorialFigures/drill_c076_manual01_initial.heic", "TutorialFigures/drill_c076_manual02_s14.heic"] {
                var reached = false
                let result = CueDrillText.resolve(drill: input, language: language) { file in
                    guard file == path else { return try resource(file) }
                    reached = true
                    guard file.hasPrefix("CueDrill-") else { throw CocoaError(.fileNoSuchFile) }
                    let raw = try resource(file)
                    var packet = try XCTUnwrap(JSONSerialization.jsonObject(with: raw) as? [String: Any])
                    var fields = try XCTUnwrap(packet["strings"] as? [String: String])
                    let first = "tutorial/manual01/drill_c076_manual01_s01/content"
                    let second = "tutorial/manual02/drill_c076_manual02_s01/content"
                    XCTAssertNotEqual(fields[first], fields[second])
                    (fields[first], fields[second]) = (fields[second], fields[first])
                    packet["strings"] = fields
                    return try JSONSerialization.data(withJSONObject: packet)
                }
                XCTAssertTrue(reached, path)
                try assertOriginal(result, input, fallback: true)
            }
            XCTAssertTrue(CueDrillText.resolve(drill: input, language: language).isLocalized)
        }
    }

    func test_load_sidespinMatchingShotNumbers_stayInTheirOwnFormation() throws {
        let input = try drill(sidespin)
        let original = try XCTUnwrap(input.tutorial?.formations)
        for language in [CueLanguage.english, .traditional] {
            let raw = try resource("CueDrill-\(sidespin)-\(language.rawValue).json")
            let packet = try XCTUnwrap(JSONSerialization.jsonObject(with: raw) as? [String: Any])
            let fields = try XCTUnwrap(packet["strings"] as? [String: String])
            let expected = try XCTUnwrap(sidespinPacket(language)["strings"] as? [String: String])
            XCTAssertEqual(Set(fields.keys), Set(expected.keys))
            let result = try XCTUnwrap(loadSidespin(language)).display(for: input)
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            let live = CueDrillText.resolve(drill: input, language: language)
            XCTAssertEqual(try encoder.encode(result.formations), try encoder.encode(live.formations))
            XCTAssertFalse(result.isFallback)
            XCTAssertTrue(result.isLocalized)
            XCTAssertNil(result.sections)
            XCTAssertEqual(result.name, fields["nameZh"])
            XCTAssertEqual(result.landscapeDescription, fields["description"])
            let formations = try XCTUnwrap(result.formations)
            XCTAssertEqual(formations.map(\.id), ["manual01", "manual02"])
            for (before, after) in zip(original, formations) {
                let prefix = "tutorial/\(before.id)/"
                XCTAssertEqual(after.title, fields[prefix + "title"])
                XCTAssertEqual(after.sections.count, 18)
                XCTAssertEqual(after.sections.first?.title, fields[prefix + "principle/title"])
                XCTAssertEqual(after.sections.last?.content, fields[prefix + "practice/content"])
                for (source, section) in zip(before.sections, after.sections) {
                    XCTAssertEqual(section.image, source.image)
                    XCTAssertEqual(section.clip, source.clip)
                    XCTAssertEqual(section.params?.spinX, source.params?.spinX)
                    XCTAssertEqual(section.params?.spinY, source.params?.spinY)
                    XCTAssertEqual(section.params?.velocity, source.params?.velocity)
                    if let image = source.image {
                        XCTAssertTrue(image.hasPrefix("drill_c076_\(before.id)_"))
                        XCTAssertEqual(section.title, fields[prefix + image + "/title"])
                        XCTAssertEqual(section.content, fields[prefix + image + "/content"])
                        XCTAssertEqual(section.caption, fields[prefix + image + "/caption"])
                    }
                    if let items = source.items {
                        let localized = try XCTUnwrap(section.items)
                        XCTAssertEqual(localized.count, items.count)
                        for (old, item) in zip(items, localized) {
                            let key = SHA256.hash(data: Data(old.label.utf8)).prefix(8).map { String(format: "%02x", $0) }.joined()
                            let stem = prefix + "corrections/items/" + key
                            XCTAssertEqual(item.label, fields[stem + "/label"])
                            XCTAssertEqual(item.text, fields[stem + "/text"])
                        }
                    }
                }
            }
        }
    }

    func test_load_sidespinMissingOrMisplacedFieldOrPoster_rejectsWholeCandidate() throws {
        let first = "tutorial/manual02/drill_c076_manual02_s01/"
        for key in ["title", "content", "caption"] {
            XCTAssertNil(try loadSidespin(.english) { packet in
                var fields = try XCTUnwrap(packet["strings"] as? [String: String])
                fields[first + key] = nil
                packet["strings"] = fields
            })
        }
        XCTAssertNil(try loadSidespin(.english) { packet in
            var fields = try XCTUnwrap(packet["strings"] as? [String: String])
            fields["tutorial/manual01/drill_c076_manual02_s01/title"] = fields.removeValue(forKey: first + "title")
            packet["strings"] = fields
        })
        XCTAssertNil(try loadSidespin(.english) { packet in
            let fields = try XCTUnwrap(packet["strings"] as? [String: String])
            packet["strings"] = fields.filter { !$0.key.hasPrefix(first) }
        })
        XCTAssertNil(try loadSidespin(.english, missing: "TutorialFigures/drill_c076_manual02_s14.heic"))
        XCTAssertNil(try loadSidespin(.english) { $0["language"] = "zh-Hant" })
        XCTAssertNil(try loadSidespin(.english) { $0["sourceSHA256"] = "old" })
        XCTAssertNil(try loadSidespin(.english) { $0["schema"] = 2 })
        XCTAssertNil(try loadSidespin(.simplified))
    }

    func test_display_sidespinChangedTokenOrOrder_fallsBackToEntireIncomingSource() throws {
        let candidate = try XCTUnwrap(loadSidespin(.english))
        for change in ["token", "formation order", "section order", "missing section"] {
            let input = try changedDrill(sidespin) { payload in
                var tutorial = try XCTUnwrap(payload["tutorial"] as? [String: Any])
                var formations = try XCTUnwrap(tutorial["formations"] as? [[String: Any]])
                var sections = try XCTUnwrap(formations[1]["sections"] as? [[String: Any]])
                switch change {
                case "token": formations[1]["id"] = "manual01"
                case "formation order": formations.reverse()
                case "section order":
                    sections.swapAt(2, 3)
                    formations[1]["sections"] = sections
                default:
                    sections.removeLast()
                    formations[1]["sections"] = sections
                }
                tutorial["formations"] = formations
                payload["tutorial"] = tutorial
            }
            try assertOriginal(candidate.display(for: input), input, fallback: true)
        }
    }
    #else
    func test_resolve_release_ignoresPilotLanguages() throws {
        for id in [straight, stop, sidespin] {
            let input = try drill(id)
            for language in CueLanguage.allCases {
                try assertOriginal(.resolve(drill: input, language: language), input, fallback: false)
                XCTAssertEqual(CueDrillText.currentName(id: id, original: input.nameZh, language: language), input.nameZh)
                XCTAssertNil(CueDrillText.currentSource(id: id, language: language))
            }
        }
    }
    #endif
}

#if DEBUG
extension CueDrillTextTests {
    @MainActor
    func testVerifiedLessonCannotBorrowOtherLessonArtworkFromCache() throws {
        defer { DrillTutorialImageStore.resetCache() }
        let current = TutorialArtworkScope(drill: try drill(stop))
        let other = try drill(straight)
        let verified = TutorialArtworkScope(drill: other)
        let name = "drill_c001_s01"
        XCTAssertNotNil(verified.image(named: name))
        XCTAssertNil(current.image(named: name))
        let sections = try XCTUnwrap(other.tutorial?.sections)
        XCTAssertTrue(TutorialReader.mediaItems(for: sections, artwork: current).isEmpty)
        XCTAssertNotNil(current.image(named: "drill_c010_s04"))
        XCTAssertNotNil(verified.image(named: name))
    }

    @MainActor
    func testNewlyEnrolledLessonSeparatesFooterAndRejectsForeignCache() throws {
        defer { DrillTutorialImageStore.resetCache() }
        let raw = try resource("Drills/accuracy/drill_c011.json")
        let legacy = try JSONDecoder().decode(DrillContent.self, from: raw)
        XCTAssertNotNil(CueDrillText.reviewed.lessons[legacy.id])
        let scope = TutorialArtworkScope(drill: legacy)
        let name = "drill_c010_s01"
        XCTAssertNotNil(TutorialArtworkScope(drill: try drill(stop)).image(named: name))
        XCTAssertNil(scope.image(named: name))
        let sections = try XCTUnwrap(legacy.tutorial?.sections)
        let gallery = TutorialReader.mediaItems(for: sections, artwork: scope)
        XCTAssertEqual(gallery.map(\.id), sections.compactMap(\.image))
        let shot = try XCTUnwrap(gallery.first { $0.id == "drill_c011_s01" })
        XCTAssertNotNil(shot.params)
        XCTAssertEqual(shot.poster.cgImage?.width, 1440)
        XCTAssertEqual(shot.poster.cgImage?.height, 2560)
        XCTAssertEqual(scope.image(named: shot.id)?.cgImage?.height, 2560)
    }

    @MainActor
    func testCachedSceneRequiresMatchingTutorialBeforeInlineAndGalleryAccess() throws {
        let source = try drill(stop)
        let name = "drill_c010_s01"
        let verified = TutorialArtworkScope(drill: source)
        XCTAssertNotNil(verified.image(named: name))
        let foreign = try changedDrill { $0["id"] = "some_other_drill" }
        let modified = try changedDrill { payload in
            var tutorial = try XCTUnwrap(payload["tutorial"] as? [String: Any])
            var sections = try XCTUnwrap(tutorial["sections"] as? [[String: Any]])
            let i = try XCTUnwrap(sections.firstIndex { $0["image"] as? String == name })
            var params = try XCTUnwrap(sections[i]["params"] as? [String: Any])
            params["velocity"] = 4.1
            sections[i]["params"] = params
            tutorial["sections"] = sections
            payload["tutorial"] = tutorial
        }
        let reordered = try changedDrill { payload in
            var tutorial = try XCTUnwrap(payload["tutorial"] as? [String: Any])
            var sections = try XCTUnwrap(tutorial["sections"] as? [[String: Any]])
            sections.swapAt(1, 2)
            tutorial["sections"] = sections
            payload["tutorial"] = tutorial
        }
        for stale in [modified, reordered, foreign] {
            let scope = TutorialArtworkScope(drill: stale)
            XCTAssertNil(scope.image(named: name))
            for language in CueLanguage.allCases {
                let copy = CueDrillText.resolve(drill: stale, language: language)
                XCTAssertFalse(copy.isLocalized)
                let sections = try XCTUnwrap(copy.sections)
                XCTAssertTrue(sections.contains { $0.image == name })
                XCTAssertTrue(TutorialReader.mediaItems(for: sections, artwork: scope).isEmpty)
            }
            XCTAssertNotNil(verified.image(named: name))
        }
    }

    #if DEBUG
    @MainActor
    func testSpeedReferencesMatchGuideReadouts() {
        for language in [CueLanguage.simplified, .traditional, .english] {
            let note = language.text(.theoryT04TableNote)
            let cases: [(StrokePhysics.SpeedLevel, CueLanguage.Key, String)] = [
                (.mediumSoft, .theoryT04LevelMediumSoft, language == .english ? "Medium · 2.4 m/s" : "中 · 2.4 m/s"),
                (.mediumHard, .theoryT04LevelMediumHard, language == .english ? "Firm · 4.4 m/s" : "中大 · 4.4 m/s")
            ]
            for (level, key, expected) in cases {
                let params = TutorialShotParams(spinX: 0, spinY: 0, velocity: Double(level.velocity))
                let readout = TutorialReadout.speed(params, language: language)
                XCTAssertEqual(readout, expected)
                let label = language.text(key)
                let pair: String
                switch language {
                case .english: pair = "\(label) reads “\(readout)”"
                case .traditional: pair = "「\(label)」" + (level == .mediumSoft ? "在精講裡" : "") + "顯示為「\(readout)」"
                case .simplified: pair = "「\(label)」" + (level == .mediumSoft ? "在精讲里" : "") + "显示为「\(readout)」"
                }
                XCTAssertTrue(note.contains(pair), note)
            }
        }
    }
    #endif

    @MainActor
    func testPilotPostersAndShotMetadata() throws {
        for id in ["drill_c001", "drill_c010"] {
            let content = try drill(id)
            let sections = try XCTUnwrap(content.tutorial?.sections)
            let media = TutorialReader.mediaItems(for: sections, artwork: .init(drill: content))
            XCTAssertEqual(media.count, id == "drill_c010" ? 8 : 6)
            XCTAssertNil(media.first?.params)
            for item in media {
                XCTAssertEqual(item.poster.cgImage?.width, 1440)
                XCTAssertEqual(item.poster.cgImage?.height, 2560)
                if item.id.hasSuffix("_initial") { continue }
                let params = try XCTUnwrap(item.params)
                let original = try XCTUnwrap(sections.first { $0.image == item.id }?.params)
                XCTAssertEqual(params.velocity, original.velocity)
                XCTAssertEqual(params.spinX, original.spinX)
                XCTAssertEqual(params.spinY, original.spinY)
                if item.id == "drill_c010_s04" {
                    XCTAssertEqual(TutorialReadout.tip(params, language: .english), "Low 48%")
                    XCTAssertEqual(TutorialReadout.speed(params, language: .english), "Medium · 2.2 m/s")
                    XCTAssertEqual(TutorialReadout.tip(params, language: .traditional), "低48%")
                }
            }
        }
    }

    @MainActor
    func testSidespinReaderSharesScenesAndRestoresBothSetsOfReadouts() throws {
        let input = try drill(sidespin)
        let display = CueDrillText.resolve(drill: input, language: .english)
        XCTAssertTrue(display.isLocalized)
        let groups = try XCTUnwrap(display.formations)
        XCTAssertEqual(groups.count, 2)
        for group in groups {
            let images = group.sections.filter { $0.image != nil }
            XCTAssertEqual(images.count, 15)
            for (index, section) in images.enumerated() {
                try autoreleasepool {
                    let id = try XCTUnwrap(section.image)
                    XCTAssertTrue(TutorialPilotArtwork.includes(id))
                    let item = try XCTUnwrap(TutorialReader.mediaItems(for: [section], artwork: .init(drill: input)).first)
                    XCTAssertEqual(item.id, id)
                    XCTAssertEqual(item.caption, section.caption)
                    XCTAssertEqual(item.poster.cgImage?.width, 1440)
                    XCTAssertEqual(item.poster.cgImage?.height, 2560)
                    if index == 0 {
                        XCTAssertNil(item.params)
                        return
                    }
                    let params = try XCTUnwrap(item.params)
                    XCTAssertEqual(params.velocity, section.params?.velocity)
                    XCTAssertEqual(params.spinX, section.params?.spinX)
                    XCTAssertEqual(params.spinY, section.params?.spinY)
                    let left = index % 2 == 1
                    XCTAssertEqual(TutorialReadout.tip(params, language: .english), left ? "Left 50%" : "Right 50%")
                    XCTAssertEqual(TutorialReadout.tip(params, language: .traditional), left ? "左50%" : "右50%")
                }
            }
        }
    }

    @MainActor
    func testPilotArtworkRejectsDifferentShot() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "drill_c010_s05", withExtension: "heic",
                                                subdirectory: TutorialAssets.bundleSubdirectory))
        XCTAssertNil(TutorialPilotArtwork.scene("drill_c010_s04", url: url))
    }
}
#endif
