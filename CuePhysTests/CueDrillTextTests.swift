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
            let fallback = language != .simplified
            #else
            let fallback = false
            #endif
            try assertOriginal(.resolve(drill: input, language: language), input, fallback: fallback)
        }
    }

    #if DEBUG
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
        let packet = try JSONSerialization.data(withJSONObject: sidespinPacket(.english))
        var reached = false
        let result = CueDrillText.load(id: sidespin, language: .english) { file in
            if file == "CueDrill-\(sidespin)-en.json" { return packet }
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

    private func loadSidespin(_ language: CueLanguage, missing: String? = nil,
                              mutate: (inout [String: Any]) throws -> Void = { _ in }) throws -> CueDrillText.Candidate? {
        var packet = sidespinPacket(language)
        try mutate(&packet)
        let data = try JSONSerialization.data(withJSONObject: packet)
        return CueDrillText.load(id: sidespin, language: language) { path in
            if path == "CueDrill-\(sidespin)-\(language.rawValue).json" { return data }
            if path == missing { throw CocoaError(.fileNoSuchFile) }
            return try resource(path)
        }
    }

    func test_load_sidespinMatchingShotNumbers_stayInTheirOwnFormation() throws {
        let input = try drill(sidespin)
        let original = try XCTUnwrap(input.tutorial?.formations)
        for language in [CueLanguage.english, .traditional] {
            let result = try XCTUnwrap(loadSidespin(language)).display(for: input)
            XCTAssertFalse(result.isFallback)
            XCTAssertTrue(result.isLocalized)
            XCTAssertNil(result.sections)
            XCTAssertEqual(result.name, "nameZh")
            XCTAssertEqual(result.landscapeDescription, "description")
            let formations = try XCTUnwrap(result.formations)
            XCTAssertEqual(formations.map(\.id), ["manual01", "manual02"])
            for (before, after) in zip(original, formations) {
                let prefix = "tutorial/\(before.id)/"
                XCTAssertEqual(after.title, prefix + "title")
                XCTAssertEqual(after.sections.count, 18)
                XCTAssertEqual(after.sections.first?.title, prefix + "principle/title")
                XCTAssertEqual(after.sections.last?.content, prefix + "practice/content")
                for (source, section) in zip(before.sections, after.sections) {
                    XCTAssertEqual(section.image, source.image)
                    XCTAssertEqual(section.clip, source.clip)
                    XCTAssertEqual(section.params?.spinX, source.params?.spinX)
                    XCTAssertEqual(section.params?.spinY, source.params?.spinY)
                    XCTAssertEqual(section.params?.velocity, source.params?.velocity)
                    if let image = source.image {
                        XCTAssertTrue(image.hasPrefix("drill_c076_\(before.id)_"))
                        XCTAssertEqual(section.title, prefix + image + "/title")
                        XCTAssertEqual(section.content, prefix + image + "/content")
                        XCTAssertEqual(section.caption, prefix + image + "/caption")
                    }
                    if let items = source.items {
                        let localized = try XCTUnwrap(section.items)
                        XCTAssertEqual(localized.count, items.count)
                        for item in localized {
                            XCTAssertTrue(item.label.hasPrefix(prefix + "corrections/items/"))
                            XCTAssertTrue(item.text.hasPrefix(prefix + "corrections/items/"))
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
        let input = try drill(stop)
        for language in CueLanguage.allCases {
            try assertOriginal(.resolve(drill: input, language: language), input, fallback: false)
        }
    }
    #endif
}

#if DEBUG
extension CueDrillTextTests {
    @MainActor
    func testPilotPostersAndShotMetadata() throws {
        for id in ["drill_c001", "drill_c010"] {
            let content = try drill(id)
            let sections = try XCTUnwrap(content.tutorial?.sections)
            let media = TutorialReader.mediaItems(for: sections)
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
    func testPilotArtworkRejectsDifferentShot() throws {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "drill_c010_s05", withExtension: "heic",
                                                subdirectory: TutorialAssets.bundleSubdirectory))
        XCTAssertNil(TutorialPilotArtwork.scene("drill_c010_s04", url: url))
    }
}
#endif
