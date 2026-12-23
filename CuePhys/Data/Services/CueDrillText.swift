import Foundation
#if DEBUG
import CryptoKit
#endif

/// Presentation only. Never feed this view of the tutorial back into a drill or a training snapshot.
struct CueDrillText {
    struct Details: Equatable {
        let description: String
        let standardCriteria: String
        let coachingPoints: [String]
    }

    let name: String
    private let portraitDetails: Details?
    private let landscapeDetails: Details?
    let sections: [TutorialSection]?
    let formations: [TutorialFormation]?
    let isFallback: Bool
    let isLocalized: Bool

    var landscapeDescription: String? { landscapeDetails?.description }

    /// Only translated fields are returned. Original copy still goes through DrillCopyDisplay.
    func details(for orientation: PocketDisplay.Orientation) -> Details? {
        orientation == .portrait ? portraitDetails : landscapeDetails
    }

    static func resolve(drill: DrillContent, language: CueLanguage) -> Self {
        #if DEBUG
        return resolved(drill, language: language, candidate: live.candidate(id: drill.id, language: language))
        #else
        return original(drill)
        #endif
    }

    /// Compare pending scheduled rows with the same immutable revision as the text.
    static func currentSource(id: String, language: CueLanguage) -> DrillContent? {
        #if DEBUG
        return live.candidate(id: id, language: language)?.content
        #else
        return nil
        #endif
    }

    /// Only for a current library reference without a full DTO. Callers must
    /// retain user titles, old records and historical snapshots verbatim.
    static func currentName(id: String, original: String, language: CueLanguage) -> String {
        localizedName(id: id, original: original, language: language) ?? original
    }

    /// A verified translation may have identical spelling, e.g. 防守 in both Chinese scripts.
    static func localizedName(id: String, original: String, language: CueLanguage) -> String? {
        #if DEBUG
        guard let candidate = live.candidate(id: id, language: language),
              candidate.content.nameZh == original else { return nil }
        return candidate.text.name
        #else
        return nil
        #endif
    }

    private static func original(_ drill: DrillContent, fallback: Bool = false) -> Self {
        Self(name: drill.nameZh, portraitDetails: nil, landscapeDetails: nil, sections: drill.tutorial?.sections,
             formations: drill.tutorial?.formations, isFallback: fallback, isLocalized: false)
    }

    #if DEBUG
    static func resolve(drill: DrillContent, language: CueLanguage, read: (String) throws -> Data) -> Self {
        resolved(drill, language: language, candidate: load(id: drill.id, language: language, read: read))
    }

    private static func resolved(_ drill: DrillContent, language: CueLanguage, candidate: Candidate?) -> Self {
        guard let candidate else {
            let missing = language != .simplified && (reviewed.lessons[drill.id] != nil || contentIndex.isEmpty)
            return original(drill, fallback: missing)
        }
        return candidate.display(for: drill)
    }

    struct Table {
        let sha256: String
        let mapping: DisplayMapping
    }

    struct Lesson {
        let category: String
        let sourceSHA256: String
        let tables: [CueLanguage: Table]
    }

    /// Independent review inputs. Files discovered in the bundle never enroll a lesson.
    struct Registry {
        let posterSHA256: String
        let lessons: [String: Lesson]
    }

    // Generated from the pinned v1 sources, approved display fields and orientation map.
    // Never trust a packet's own declaration of its source, filename or language.
    struct ContentEntry: Decodable {
        struct Translation: Decodable {
            let sha256: String
            let landscape: [String: String]
        }
        let source: String
        let category: String?
        let roles: [String: String]?
        let drills: Set<String>?
        let languages: [String: Translation]
    }

    static let contentIndex: [String: ContentEntry] = {
        do {
            let data = try resource("CueContentIndex.json")
            guard digest(data) == "6998b13142e137565431563ac467f7dae793e533589f3e15a188dd9270d0ee99"
            else { throw Invalid.field("content index revision") }
            return try JSONDecoder().decode([String: ContentEntry].self, from: data)
        } catch {
            NSLog("CueContentIndex fallback: %@", String(describing: error))
            return [:]
        }
    }()

    static let reviewed: Registry = {
        func lesson(_ category: String, source: String, en: String, hant: String, roles: [String: String],
                    corner: [String], side: [String] = [], checkSingleCorner: Bool = false) -> Lesson {
            func table(_ sha: String, english: Bool) -> Table {
                var map = DisplayMapping(roles: roles, landscape: [:])
                map.checkSingleCorner = checkSingleCorner
                for key in corner {
                    map.rotations[key, default: []].append(english
                        ? ("bottom left corner pocket", "top left corner pocket") : ("左下角袋", "左上角袋"))
                }
                for key in side {
                    map.rotations[key, default: []].append(english
                        ? ("left side pocket", "top side pocket") : ("左側中袋", "上中袋"))
                }
                return Table(sha256: sha, mapping: map)
            }
            return Lesson(category: category, sourceSHA256: source,
                          tables: [.english: table(en, english: true), .traditional: table(hant, english: false)])
        }
        var lessons = [
            "drill_c001": lesson("fundamentals",
                source: "f590c39b1436eb93e3dc0519f298d387ef4d47f5c645a434e37f3be3d14534ee",
                en: "34c2644db14b5360342a00dbea5ad1d6e6d21ed062ce83e092a6509edd7636d8",
                hant: "4a83fe6ded1d28aabf9cd8dd97f394fa939a2790cf289f3077d18b9f74cc82af",
                roles: ["接近直线，也要重新看准": "principle", "常见错误与纠正": "corrections", "进球与停位分开看": "practice"],
                corner: ["description", "coaching/057106cb09f84f21/text"], checkSingleCorner: true),
            "drill_c010": lesson("fundamentals",
                source: "d2072fa113f063ae55babc6bd532659266c8c5394856c935b8b555384b9b112f",
                en: "720a190660db6a2570730667a1ff612ed8c7434db9bba1ac4dbe31e0c8d2bdd6",
                hant: "aa5bfd647454e92be8b53592a7e0d23ed4e239c8f75a37bc1f8ba8d5d184bb39",
                roles: ["技术原理": "principle", "母球没定住时": "corrections", "继续练习": "practice"],
                corner: ["description", "standardCriteria"], checkSingleCorner: true),
            "drill_c076": lesson("accuracy",
                source: "487d976918a5dfb7554433fa7ea7518b39667b4cf3a92dbc39e1c79fb988557b",
                en: "143c21b0ef3319d35e16458e0610ed26085c3bdd1dfe61ffb9eab83ac8a9e2f1",
                hant: "fac538926ce8c00e8889ea14c8d249f1d7ba1eb5196fcf283592861cfe102148",
                roles: ["带塞进球，也看吃库后的路线": "principle", "换成角袋，重新看厚薄和第一库": "principle",
                        "常见错误与纠正": "corrections", "练习提醒": "practice"],
                corner: ["standardCriteria"], side: ["standardCriteria"])
        ]
        for (id, entry) in contentIndex where lessons[id] == nil {
            guard let category = entry.category, let roles = entry.roles else { continue }
            var tables: [CueLanguage: Table] = [:]
            for language in [CueLanguage.english, .traditional] {
                guard let translation = entry.languages[language.rawValue] else { continue }
                tables[language] = Table(sha256: translation.sha256,
                    mapping: DisplayMapping(roles: roles, landscape: translation.landscape))
            }
            lessons[id] = Lesson(category: category, sourceSHA256: entry.source, tables: tables)
        }
        return Registry(posterSHA256: "8810f6a700dd898e5b061cca3d230bf3c94c02925cad7bc58f498fc847a745b6", lessons: lessons)
    }()

    /// A cache owns one immutable reader. A separate offline cache cannot affect the app.
    final class Cache {
        private struct Key: Hashable {
            let id: String
            let language: CueLanguage
        }

        private let registry: Registry
        private let read: (String) throws -> Data
        private let lock = NSLock()
        private var recent: [Key] = []
        private var results: [Key: Candidate?] = [:]

        init(registry: Registry, read: @escaping (String) throws -> Data) {
            self.registry = registry
            self.read = read
        }

        func candidate(id: String, language: CueLanguage) -> Candidate? {
            guard language != .simplified, registry.lessons[id]?.tables[language] != nil else { return nil }
            let key = Key(id: id, language: language)
            return lock.withLock {
                if let cached = results[key] {
                    recent.removeAll { $0 == key }
                    recent.append(key)
                    return cached
                }
                let value = load(id: id, language: language, registry: registry, read: read)
                if recent.count == 8 { results.removeValue(forKey: recent.removeFirst()) }
                recent.append(key)
                // updateValue records a failed load as well. No image bytes are retained.
                results.updateValue(value, forKey: key)
                return value
            }
        }
    }

    private static let live = Cache(registry: reviewed, read: resource)

    private static func resource(_ path: String) throws -> Data {
        #if targetEnvironment(simulator)
        if path.hasPrefix("CueDrill-drill_c076-"),
           ProcessInfo.processInfo.arguments.contains("-languagePilot.missingSidespin") {
            throw CocoaError(.fileNoSuchFile)
        }
        #endif
        guard let root = Bundle.main.resourceURL else { throw CocoaError(.fileNoSuchFile) }
        return try Data(contentsOf: root.appendingPathComponent(path))
    }

    struct Candidate {
        fileprivate let source: Data
        fileprivate let content: DrillContent
        fileprivate let text: CueDrillText

        // Same ID is insufficient for cached, edited or OTA drills. Match the entire decoded DTO.
        fileprivate static func identity(_ drill: DrillContent) throws -> Data {
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            return try encoder.encode(drill)
        }

        func display(for drill: DrillContent) -> CueDrillText {
            do {
                guard try Self.identity(drill) == source else { throw Invalid.field("input revision") }
                return text
            } catch {
                NSLog("CueDrillText %@ fallback: %@", drill.id, String(describing: error))
                return .original(drill, fallback: true)
            }
        }
    }

    private static func source(id: String, lesson: Lesson, read: (String) throws -> Data) throws -> DrillContent {
        let raw = try read("Drills/\(lesson.category)/\(id).json")
        guard digest(raw) == lesson.sourceSHA256 else { throw Invalid.field("source revision") }
        let dto = try JSONDecoder().decode(DrillContent.self, from: raw)
        guard dto.id == id, dto.tutorial != nil else { throw Invalid.field("source.id/tutorial") }
        return dto
    }

    /// Artwork stays usable without a translation packet. Verify the original
    /// tutorial separately so a cached or OTA revision cannot reuse a bundled
    /// scene after moving a section or changing its shot parameters.
    static func matchesBundledTutorial(_ drill: DrillContent) -> Bool {
        guard let lesson = reviewed.lessons[drill.id], let incoming = drill.tutorial else { return false }
        do {
            let bundled = try source(id: drill.id, lesson: lesson, read: resource)
            let encoder = JSONEncoder()
            encoder.outputFormatting = .sortedKeys
            guard let original = bundled.tutorial,
                  try encoder.encode(original) == encoder.encode(incoming) else {
                throw Invalid.field("tutorial revision")
            }
            return true
        } catch {
            NSLog("Tutorial artwork %@: %@", drill.id, String(describing: error))
            return false
        }
    }

    // A plan or a guide can name a lesson before its own translation is enabled.
    // These are search terms only. Never apply them to rows, history or custom drills.
    private static func referencedNames(_ drill: DrillContent, verifiedLesson: Lesson? = nil,
                                        read: (String) throws -> Data) -> [String] {
        let signature: String
        let terms: [(CueLanguage, String, String)]
        switch drill.id {
        case "drill_c009":
            signature = "e29e3704adbd462a53ba46991efba6828efdb40c235fd5965cfc8a686c0c9a88"
            terms = [(.traditional, "stage01.lesson01/title", "底袋直線出桿")]
        case "drill_c022":
            signature = "2d6b56acee42f93a0701463eb1bfccea44e2985c8216ded0387395bff61dec97"
            terms = [(.traditional, "stage02.lesson01/title", "直線推母球"),
                     (.english, "stage02.lesson01/title", "Sending the Cue Ball Straight")]
        case "drill_c023":
            signature = "76904ac90f11ca5bed1b9b7702df56fa7215a63d6254514f5f9a8d83a5d44003"
            terms = [(.traditional, "stage03/title", "對角線控球"), (.english, "stage03/title", "Diagonal Shots")]
        case "drill_c014":
            signature = "6a84c994ae667bd455e7c08cbcfe8e7f8417cf1785ba390d28a5131c11d1209d"
            terms = []
        default: return []
        }
        let category = drill.id == "drill_c014" ? "cueAction" : "fundamentals"
        do {
            if let verifiedLesson {
                guard verifiedLesson.category == category, verifiedLesson.sourceSHA256 == signature else { return [] }
            } else {
                let lesson = Lesson(category: category, sourceSHA256: signature, tables: [:])
                let target = try source(id: drill.id, lesson: lesson, read: read)
                guard try Candidate.identity(target) == Candidate.identity(drill) else { return [] }
            }
            if drill.id == "drill_c014" {
                guard verifiedLesson?.tables[.traditional] == nil else { return [] }
                let guide = try read("CueDrill-drill_c010-zh-Hant.json")
                guard digest(guide) == reviewed.lessons["drill_c010"]?.tables[.traditional]?.sha256,
                      let fields = try CueTranslationObject(guide).completePacket()["strings"] as? [String: String],
                      fields["tutorial/manual01/practice/content"]?.contains("「定桿距離階梯」") == true
                else { return [] }
                return ["定桿距離階梯"]
            }
            return terms.compactMap { language, path, term in
                guard verifiedLesson?.tables[language] == nil else { return nil }
                let plan = CuePlanText.resolve(planID: "plan_beginner", language: language)
                return plan.text("plan_beginner." + path, fallback: "").contains(term) ? term : nil
            }
        } catch {
            NSLog("CueDrillText %@ reference: %@", drill.id, String(describing: error))
            return []
        }
    }

    /// Search aliases only. Visible rows always resolve the full candidate and its artwork.
    static func searchAliases(_ drill: DrillContent, registry: Registry = reviewed,
                              read: (String) throws -> Data = resource) -> [String] {
        struct Title: Decodable {
            struct Fields: Decodable { let nameZh: String }
            let id, language, sourceSHA256: String
            let strings: Fields
        }
        guard let lesson = registry.lessons[drill.id] else { return referencedNames(drill, read: read) }
        do {
            let dto = try source(id: drill.id, lesson: lesson, read: read)
            guard try Candidate.identity(dto) == Candidate.identity(drill) else { return [] }
            let languages: [CueLanguage] = [.traditional, .english]
            var aliases = languages.compactMap { language -> String? in
                guard let table = lesson.tables[language],
                      let packet = try? read("CueDrill-\(drill.id)-\(language.rawValue).json"),
                      digest(packet) == table.sha256,
                      let title = try? JSONDecoder().decode(Title.self, from: packet),
                      title.id == drill.id, title.language == language.rawValue,
                      title.sourceSHA256 == lesson.sourceSHA256, CueTranslationObject.readable(title.strings.nameZh)
                else { return nil }
                return title.strings.nameZh
            }
            // Enrollment is per language. Keep independently verified references for
            // the other language, without masking an invalid enrolled packet.
            if languages.contains(where: { lesson.tables[$0] == nil }) {
                for name in referencedNames(drill, verifiedLesson: lesson, read: read) where !aliases.contains(name) {
                    aliases.append(name)
                }
            }
            return aliases
        } catch {
            NSLog("CueDrillText %@ aliases: %@", drill.id, String(describing: error))
            return []
        }
    }

    static func load(id: String, language: CueLanguage, registry: Registry = reviewed,
                     read: (String) throws -> Data) -> Candidate? {
        guard language != .simplified, let lesson = registry.lessons[id],
              let table = lesson.tables[language] else { return nil }
        let path = "CueDrill-\(id)-\(language.rawValue).json"
        do {
            let dto = try source(id: id, lesson: lesson, read: read)
            guard let tutorial = dto.tutorial else { throw Invalid.field("tutorial") }
            let packet = try read(path)
            let text = try project(dto, language: language, revision: lesson.sourceSHA256,
                                   packet: packet, mapping: table.mapping)
            // Correctly shaped fields can still contain another shot's prose.
            guard digest(packet) == table.sha256 else { throw Invalid.field("translation revision") }
            try checkPosters(tutorial, expected: registry.posterSHA256, read: read)
            return try Candidate(source: Candidate.identity(dto), content: dto, text: text)
        } catch {
            NSLog("CueDrillText %@ fallback: %@", path, String(describing: error))
            return nil
        }
    }

    struct DisplayMapping {
        let roles: [String: String]
        let landscape: [String: String]
        var rotations: [String: [(String, String)]] = [:]
        var checkSingleCorner = false
    }

    // Preview never populates the bundle cache. Both revisions come from the review inventory.
    static func preview(source: Data, sourceRevision: String, language: CueLanguage,
                        packet: Data, packetRevision: String, mapping: DisplayMapping) throws -> Self {
        guard digest(source) == sourceRevision, digest(packet) == packetRevision
        else { throw Invalid.field("review revision") }
        return try project(JSONDecoder().decode(DrillContent.self, from: source), language: language,
                           revision: sourceRevision, packet: packet, mapping: mapping)
    }

    private static func project(_ source: DrillContent, language: CueLanguage, revision: String,
                                packet: Data, mapping: DisplayMapping) throws -> Self {
        guard let tutorial = source.tutorial, language != .simplified else { throw Invalid.field("tutorial/language") }
        let id = source.id
        let checkPilot = mapping.checkSingleCorner
        let table = try CueTranslationObject(packet).completePacket()
        guard Set(table.keys) == ["schema", "id", "language", "sourceSHA256", "strings"]
        else { throw Invalid.field("header") }
        guard let version = table["schema"] as? NSNumber,
              CFGetTypeID(version) == CFNumberGetTypeID(), !CFNumberIsFloatType(version), version == 1
        else { throw Invalid.field("schema") }
        guard table["id"] as? String == id else { throw Invalid.field("id") }
        guard table["language"] as? String == language.rawValue else { throw Invalid.field("language") }
        guard table["sourceSHA256"] as? String == revision else { throw Invalid.field("sourceSHA256") }
        guard var strings = table["strings"] as? [String: String] else { throw Invalid.field("strings") }

        // Consume each D0 semantic path exactly once.
        func take(_ key: String, _ original: String) throws -> String {
            guard let value = strings.removeValue(forKey: key),
                  CueTranslationObject.readable(value)
            else { throw Invalid.field(key) }
            if checkPilot { try checkPocket(value, original: original, language: language, key: key) }
            return value
        }
        func optional(_ value: String?, _ key: String) throws -> String? {
            guard let value, !value.isEmpty else { return value }
            return try take(key, value)
        }
        let name = try take("nameZh", source.nameZh)
        let points = source.coachingPoints.map { "coaching/\(fingerprint($0))/text" }
        let portrait = try Details(
            description: take("description", source.description),
            standardCriteria: take("standardCriteria", source.standardCriteria),
            coachingPoints: zip(points, source.coachingPoints).map { try take($0, $1) }
        )
        if checkPilot {
            let values = portrait.coachingPoints + [portrait.description, portrait.standardCriteria]
            guard Set(values).count == values.count,
                  criteriaNumbers(portrait.standardCriteria) == criteriaNumbers(source.standardCriteria)
            else { throw Invalid.field("C00 details") }
        }
        var remaining = mapping.landscape
        var rotations = mapping.rotations
        func rotate(_ path: String, _ value: String) throws -> String {
            if let replacement = remaining.removeValue(forKey: path) {
                guard value != replacement, CueTranslationObject.readable(replacement)
                else { throw Invalid.field(path + ".landscape") }
                return replacement
            }
            var result = value
            for (from, to) in rotations.removeValue(forKey: path) ?? [] {
                let parts = result.components(separatedBy: from)
                guard parts.count == 2, !result.contains(to) else { throw Invalid.field(path + ".pocket") }
                result = parts.joined(separator: to)
            }
            return result
        }
        let landscape = try Details(description: rotate("description", portrait.description),
                                    standardCriteria: rotate("standardCriteria", portrait.standardCriteria),
                                    coachingPoints: zip(points, portrait.coachingPoints).map { try rotate($0, $1) })
        guard remaining.isEmpty, rotations.isEmpty else { throw Invalid.field("unused landscape mapping") }
        func localize(_ section: TutorialSection, token: String) throws -> TutorialSection {
            guard let key = section.image ?? mapping.roles[section.title] else { throw Invalid.field(section.title) }
            let base = "tutorial/\(token)/\(key)/"
            let items = try section.items?.map { item in
                let prefix = base + "items/\(fingerprint(item.label))/"
                return try TutorialItem(label: take(prefix + "label", item.label), text: take(prefix + "text", item.text))
            }
            let title = try take(base + "title", section.title)
            let caption = try optional(section.caption, base + "caption")
            if checkPilot, section.params != nil {
                // Source captions contain shot number and aiming angle. The source titles
                // spell out the ordinal, while both target titles use digits before the ball.
                guard let original = section.caption, let caption,
                      let shot = numbers(original).first, numbers(caption) == numbers(original),
                      numbers(title) == [shot] + numbers(section.title)
                else { throw Invalid.field(base + "shot") }
            }
            return try TutorialSection(
                title: title, content: optional(section.content, base + "content"),
                image: section.image, clip: section.clip, caption: caption,
                items: items, params: section.params
            )
        }
        let tokens = source.sets.perFormation?.map(\.token) ?? []
        let sections: [TutorialSection]?
        let formations: [TutorialFormation]?
        if let rows = tutorial.sections {
            let rules = tutorial.tutorialKind == .ruleset && tokens.isEmpty
            guard tutorial.formations == nil, !rows.isEmpty,
                  rules ? rows.allSatisfy({ $0.image == nil && $0.params == nil }) : tokens.count == 1
            else { throw Invalid.field("tutorial.sections") }
            let token = rules ? "rules" : tokens[0]
            sections = try rows.map { try localize($0, token: token) }
            formations = nil
        } else {
            guard let groups = tutorial.formations, !groups.isEmpty, groups.count == tokens.count,
                  Set(tokens).count == tokens.count, Set(groups.map(\.id)).count == groups.count
            else { throw Invalid.field("tutorial.formations") }
            sections = nil
            formations = try zip(groups, tokens).map { formation, token in
                // Display IDs can predate dose tokens. The original initial image binds the two.
                guard formation.sections.first(where: { $0.image != nil })?.image == id + "_" + token + "_initial"
                else { throw Invalid.field(formation.id + ".token") }
                return try TutorialFormation(
                    id: formation.id, title: take("tutorial/\(token)/title", formation.title),
                    sections: formation.sections.map { try localize($0, token: token) }
                )
            }
        }
        guard strings.isEmpty else { throw Invalid.extra(strings.keys.sorted()) }
        return Self(name: name, portraitDetails: portrait, landscapeDetails: landscape, sections: sections,
                    formations: formations, isFallback: false, isLocalized: true)
    }

    // The two pilots use a single pocket throughout. Verify portrait text at its original
    // semantic path, including the shorter English form used in shot titles. Do not rotate it here.
    private static func checkPocket(_ text: String, original: String, language: CueLanguage, key: String) throws {
        let expected = original.contains("左下角袋") ? 1 : 0
        let locations = text.matches(
            of: #/(?i)\b(?:top|bottom)[\s-]+(?:left|right)\b|\b(?:left|right|top|bottom)[\s-]+side pocket\b|[左右][上下]角袋|[上下左右](?:側|侧)?中袋/#
        )
        let portrait = language == .english ? "bottom left corner" : "左下角袋"
        guard locations.count == expected, text.components(separatedBy: portrait).count == expected + 1
        else { throw Invalid.field(key + ".pocket") }
    }

    private static func numbers(_ value: String) -> [String] {
        // Swift's Unicode digit class also matches written ordinals such as the 一 in 第一杆.
        value.matches(of: #/[+-]?[0-9]+(?:\.[0-9]+)?°?/#).map { String($0.output) }
    }

    private static func criteriaNumbers(_ value: String) -> (words: [String], digits: [String]) {
        // "3 ... at each of the seven distances" reverses the order of the two clauses.
        // Compare written quantities separately from the numeric success count and ball IDs.
        let words = value.lowercased().matches(of: #/两|兩|五|七|\b(?:two|five|seven)\b/#).map { word in
            switch word.output {
            case "两", "兩", "two": return "2"
            case "五", "five": return "5"
            default: return "7"
            }
        }
        return (words, numbers(value))
    }

    static func approvedPosterManifest(_ data: Data) -> Bool {
        digest(data) == reviewed.posterSHA256
    }

    private struct Poster: Decodable {
        let scene, original: String
        let shot: Bool
    }

    // Validate once per immutable candidate, after rejecting missing or incomplete tables.
    // The approved hashes bind image identity to the section without decoding every bitmap.
    private static func checkPosters(_ tutorial: DrillTutorial, expected: String, read: (String) throws -> Data) throws {
        func hash(_ name: String) throws -> String {
            let path = "\(TutorialAssets.bundleSubdirectory)/\(name).heic"
            do { return digest(try read(path)) }
            catch { throw Invalid.field("\(path): \(error)") }
        }

        let sections = tutorial.formations?.flatMap(\.sections) ?? tutorial.sections ?? []
        guard sections.contains(where: { $0.image != nil }) else { return }
        let manifest = try read("CueTutorialFigures.json")
        guard digest(manifest) == expected else { throw Invalid.field("CueTutorialFigures.json revision") }
        let posters = try JSONDecoder().decode([String: Poster].self, from: manifest)
        for section in sections {
            guard let image = section.image else { continue }
            let value = try hash(image)
            guard let poster = posters[image], poster.shot == (section.params != nil),
                  value == poster.scene || value == poster.original
            else { throw Invalid.field("TutorialFigures/\(image).heic") }
        }
    }

    private enum Invalid: Error {
        case field(String)
        case extra([String])
    }

    private static func fingerprint(_ value: String) -> String {
        String(digest(Data(value.utf8)).prefix(16))
    }

    private static func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
    #endif
}
