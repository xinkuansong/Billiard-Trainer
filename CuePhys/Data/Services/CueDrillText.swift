import Foundation
#if DEBUG
import CryptoKit
#endif

/// Presentation only. Never feed this view of the tutorial back into a drill or a training snapshot.
struct CueDrillText {
    let name: String
    let landscapeDescription: String?
    let sections: [TutorialSection]?
    let formations: [TutorialFormation]?
    let isFallback: Bool
    let isLocalized: Bool

    static func resolve(drill: DrillContent, language: CueLanguage) -> Self {
        #if DEBUG
        let candidate: Candidate?
        switch (drill.id, language) {
        case ("drill_c001", .english): candidate = straightEnglish
        case ("drill_c001", .traditional): candidate = straightTraditional
        case ("drill_c010", .english): candidate = stopEnglish
        case ("drill_c010", .traditional): candidate = stopTraditional
        case ("drill_c076", .english): candidate = sidespinEnglish
        case ("drill_c076", .traditional): candidate = sidespinTraditional
        default: return original(drill)
        }
        return candidate?.display(for: drill) ?? original(drill, fallback: true)
        #else
        return original(drill)
        #endif
    }

    private static func original(_ drill: DrillContent, fallback: Bool = false) -> Self {
        Self(name: drill.nameZh, landscapeDescription: nil, sections: drill.tutorial?.sections,
             formations: drill.tutorial?.formations, isFallback: fallback, isLocalized: false)
    }

    #if DEBUG
    // Immutable bundle only. Each lazy property caches success or failure independently.
    private static let straightEnglish = load(id: "drill_c001", language: .english, read: resource)
    private static let straightTraditional = load(id: "drill_c001", language: .traditional, read: resource)
    private static let stopEnglish = load(id: "drill_c010", language: .english, read: resource)
    private static let stopTraditional = load(id: "drill_c010", language: .traditional, read: resource)

    private static let sidespinEnglish = load(id: "drill_c076", language: .english, read: resource)
    private static let sidespinTraditional = load(id: "drill_c076", language: .traditional, read: resource)

    private static func resource(_ path: String) throws -> Data {
        guard let root = Bundle.main.resourceURL else { throw CocoaError(.fileNoSuchFile) }
        return try Data(contentsOf: root.appendingPathComponent(path))
    }

    struct Candidate {
        fileprivate let source: Data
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

    static func load(id: String, language: CueLanguage, read: (String) throws -> Data) -> Candidate? {
        let sidespin = id == "drill_c076"
        let category = sidespin ? "accuracy" : "fundamentals"
        let sourcePath = "Drills/\(category)/\(id).json"
        let tablePath = "CueDrill-\(id)-\(language.rawValue).json"
        do {
            guard language == .english || language == .traditional else { throw Invalid.field("language") }
            let raw = try read(sourcePath)
            let source = try JSONDecoder().decode(DrillContent.self, from: raw)
            guard source.id == id, let tutorial = source.tutorial else { throw Invalid.field("source.id/tutorial") }
            let revision = digest(raw)
            let tokens = source.sets.perFormation?.map(\.token)
            if sidespin {
                // C09's reviewed D0 revision fixes both ordered sets of sections, image IDs and readings.
                // A matching header alone cannot authorize a newly reordered source + table pair.
                guard tutorial.sections == nil, tokens == ["manual01", "manual02"],
                      tutorial.formations?.map(\.id) == tokens else { throw Invalid.field("tutorial.formations") }
                guard revision == "487d976918a5dfb7554433fa7ea7518b39667b4cf3a92dbc39e1c79fb988557b"
                else { throw Invalid.field("C09 source revision") }
            } else {
                let approved = [
                    "drill_c001": "f590c39b1436eb93e3dc0519f298d387ef4d47f5c645a434e37f3be3d14534ee",
                    "drill_c010": "d2072fa113f063ae55babc6bd532659266c8c5394856c935b8b555384b9b112f"
                ]
                guard approved[id] == revision else { throw Invalid.field("C00 source revision") }
                guard tutorial.formations == nil, tutorial.sections?.isEmpty == false, tokens == ["manual01"]
                else { throw Invalid.field("source.id/tutorial/formation") }
            }
            let table = try CueTranslationObject(read(tablePath)).completePacket()
            guard Set(table.keys) == ["schema", "id", "language", "sourceSHA256", "strings"]
            else { throw Invalid.field("header") }
            guard let version = table["schema"] as? NSNumber,
                  CFGetTypeID(version) == CFNumberGetTypeID(), !CFNumberIsFloatType(version), version == 1
            else { throw Invalid.field("schema") }
            guard table["id"] as? String == id else { throw Invalid.field("id") }
            guard table["language"] as? String == language.rawValue else { throw Invalid.field("language") }
            guard table["sourceSHA256"] as? String == revision else { throw Invalid.field("sourceSHA256") }
            guard var strings = table["strings"] as? [String: String] else { throw Invalid.field("strings") }

            // Consume each D0 semantic path exactly once, including fields used outside this reader.
            func take(_ key: String) throws -> String {
                guard let value = strings.removeValue(forKey: key),
                      CueTranslationObject.readable(value)
                else { throw Invalid.field(key) }
                return value
            }
            func optional(_ value: String?, _ key: String) throws -> String? {
                guard let value, !value.isEmpty else { return value }
                return try take(key)
            }
            let name = try take("nameZh")
            let description = try take("description")
            // Only c001/c010 identify pocket 0. C09 names pocket types without a direction.
            let preview: String
            if sidespin {
                preview = description
            } else {
                let portrait = language == .english ? "bottom left corner pocket"
                    : PocketDisplay.name(index: 0, orientation: .portrait)
                let landscape = language == .english ? "top left corner pocket"
                    : PocketDisplay.name(index: 0, orientation: .landscape)
                guard description.components(separatedBy: portrait).count == 2 else {
                    throw Invalid.field("description.pocket")
                }
                preview = description.replacingOccurrences(of: portrait, with: landscape)
            }
            _ = try take("standardCriteria")
            for point in source.coachingPoints {
                _ = try take("coaching/\(fingerprint(point))/text")
            }
            func localize(_ section: TutorialSection, token: String) throws -> TutorialSection {
                let base = "tutorial/\(token)/\(try sectionKey(section))/"
                let items = try section.items?.map { item in
                    let prefix = base + "items/\(fingerprint(item.label))/"
                    return try TutorialItem(label: take(prefix + "label"), text: take(prefix + "text"))
                }
                return try TutorialSection(
                    title: take(base + "title"), content: optional(section.content, base + "content"),
                    image: section.image, clip: section.clip, caption: optional(section.caption, base + "caption"),
                    items: items, params: section.params
                )
            }
            let sections = try tutorial.sections?.map { try localize($0, token: "manual01") }
            let formations = try tutorial.formations?.map { formation in
                try TutorialFormation(
                    id: formation.id, title: take("tutorial/\(formation.id)/title"),
                    sections: formation.sections.map { try localize($0, token: formation.id) }
                )
            }
            guard strings.isEmpty else { throw Invalid.extra(strings.keys.sorted()) }
            try checkPosters(tutorial, read: read)
            let text = Self(name: name, landscapeDescription: preview, sections: sections,
                            formations: formations, isFallback: false, isLocalized: true)
            return try Candidate(source: Candidate.identity(source), text: text)
        } catch {
            NSLog("CueDrillText %@ + %@ fallback: %@", sourcePath, tablePath, String(describing: error))
            return nil
        }
    }

    private struct Poster: Decodable {
        let scene, original: String
        let shot: Bool
    }

    // Validate once per immutable candidate, after rejecting missing or incomplete tables.
    // The approved hashes bind image identity to the section without decoding every bitmap.
    private static func checkPosters(_ tutorial: DrillTutorial, read: (String) throws -> Data) throws {
        func hash(_ name: String) throws -> String {
            let path = "\(TutorialAssets.bundleSubdirectory)/\(name).heic"
            do { return digest(try read(path)) }
            catch { throw Invalid.field("\(path): \(error)") }
        }

        if let formations = tutorial.formations {
            // C09 has no published translation or X1 art. Its two ordered groups use
            // the 30 original HEICs. Hash fixed-length hex digests in the pinned source order.
            let images = formations.flatMap { $0.sections.compactMap(\.image) }
            let series = try images.map(hash).joined()
            guard digest(Data(series.utf8)) == "e9bb55aaf38021477fd6b3e74c4f91ce7a585f34d5581b10b6e582ce5be2973e"
            else { throw Invalid.field("TutorialFigures/drill_c076 series") }
            return
        }

        let manifest = try read("CueTutorialFigures.json")
        guard digest(manifest) == "c2cd30ab81eb1b42370f1e86890786bd766820e3a4280112c91a0df0f8c8a97f"
        else { throw Invalid.field("CueTutorialFigures.json revision") }
        let posters = try JSONDecoder().decode([String: Poster].self, from: manifest)
        for section in tutorial.sections ?? [] {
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

    // Mirrors the reviewed mapping in current/content.py, never a section index.
    private static func sectionKey(_ section: TutorialSection) throws -> String {
        if let image = section.image { return image }
        switch section.title {
        case "接近直线，也要重新看准", "技术原理", "带塞进球，也看吃库后的路线", "换成角袋，重新看厚薄和第一库": return "principle"
        case "常见错误与纠正", "母球没定住时": return "corrections"
        case "进球与停位分开看", "继续练习", "练习提醒": return "practice"
        default: throw Invalid.field("unmapped section: \(section.title)")
        }
    }

    private static func fingerprint(_ value: String) -> String {
        String(digest(Data(value.utf8)).prefix(16))
    }

    private static func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
    #endif
}
