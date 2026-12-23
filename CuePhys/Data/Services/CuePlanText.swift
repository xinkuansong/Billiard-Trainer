import Foundation
#if DEBUG
import CryptoKit
#endif

/// Read-only display strings. The caller keeps the original plan and all training data.
struct CuePlanText: Sendable {
    private let strings: [String: String]
    private var originals: [String: String] = [:]
    private var pilotLanguage: CueLanguage?
    private var referencedDrills: Set<String> = []
    let isFallback: Bool

    private static let original = Self(strings: [:], isFallback: false)

    static func resolve(planID: String, language: CueLanguage) -> Self {
        #if DEBUG
        guard planID == pilotID else {
            guard language != .simplified, CueDrillText.contentIndex[planID]?.drills != nil else { return original }
            return cache.value(for: planID, language: language)
        }
        switch language {
        case .simplified: return original
        case .traditional: return traditional
        case .english: return english
        }
        #else
        return original
        #endif
    }

    func text(_ path: String, fallback: String) -> String {
        // Empty fallback probes availability. A nonempty snapshot must still match the source.
        guard fallback.isEmpty || originals[path] == fallback else { return fallback }
        return strings[path] ?? fallback
    }

    /// Only approved source pairs in the current official lesson can use the pilot titles.
    /// Preserve renamed, unrelated and unavailable content verbatim.
    func drillName(id: String, original: String, language: CueLanguage) -> String {
        localizedDrillName(id: id, original: original, language: language) ?? original
    }

    func localizedDrillName(id: String, original: String, language: CueLanguage) -> String? {
        guard pilotLanguage == language, referencedDrills.contains(id) else { return nil }
        return CueDrillText.localizedName(id: id, original: original, language: language)
    }

    #if DEBUG
    private static let pilotID = "plan_beginner"

    // Bundle resources are immutable for the process. Cache each language independently,
    // including a failed load, so rendering never retries I/O or reuses another language.
    private static let english = load(language: .english, read: readResource)
    private static let traditional = load(language: .traditional, read: readResource)

    private static let cache = PlanCache()

    // Only current bundled plans can enter the cache, at most one entry per ID and language.
    private final class PlanCache: @unchecked Sendable {
        private var values: [String: [CueLanguage: CuePlanText]] = [:]
        private let lock = NSLock()

        func value(for id: String, language: CueLanguage) -> CuePlanText {
            lock.withLock {
                if let value = values[id]?[language] { return value }
                let value = CuePlanText.loadRegistered(id: id, language: language, read: readResource)
                values[id, default: [:]][language] = value
                return value
            }
        }
    }

    static func loadRegistered(id: String, language: CueLanguage, read: (String) throws -> Data) -> Self {
        guard language != .simplified else { return original }
        if id == pilotID { return load(language: language, read: read) }
        guard let entry = CueDrillText.contentIndex[id], let drills = entry.drills,
              let translation = entry.languages[language.rawValue] else { return original }
        do {
            let source = try read("Plans/\(id).json")
            let packet = try read("CuePlan-\(id)-\(language.rawValue).json")
            let digest = SHA256.hash(data: packet).map { String(format: "%02x", $0) }.joined()
            guard digest == translation.sha256 else { throw Invalid.field("packet revision") }
            var result = load(planID: id, language: language, revision: entry.source, source: source, packet: packet)
            guard !result.isFallback else { return result }
            result.referencedDrills = drills
            result.pilotLanguage = language
            return result
        } catch {
            NSLog("CuePlanText %@ %@ fallback: %@", id, language.rawValue, String(describing: error))
            return Self(strings: [:], isFallback: true)
        }
    }

    private static func readResource(_ path: String) throws -> Data {
        guard let root = Bundle.main.resourceURL else { throw CocoaError(.fileNoSuchFile) }
        return try Data(contentsOf: root.appendingPathComponent(path))
    }

    static func load(language: CueLanguage, read: (String) throws -> Data) -> Self {
        guard language != .simplified else { return original }
        let sourcePath = "Plans/\(pilotID).json"
        let tablePath = "CuePlan-\(language.rawValue).json"
        do {
            let source = try read(sourcePath)
            let packet = try read(tablePath)
            var checked = load(planID: pilotID, language: language, revision: "aa0987f1b2ad3d8441242c04db2bfe0fb94ebeaff2b1a48f71860d8d586d9da4",
                               source: source, packet: packet)
            guard !checked.isFallback else { return checked }
            // Keep unsigned previews independent. Only the reviewed bundle may supply live titles.
            let approved = language == .english
                ? "9bd74692659866dc1d2b3d20f476fb566b1c6675d227de547f797ed11c9b780b"
                : "e2970abf0819791b5137f70d866ef8663e549116c1b614fd9c206b68ff414e8b"
            let digest = SHA256.hash(data: packet).map { String(format: "%02x", $0) }.joined()
            guard digest == approved else { throw Invalid.field("packet revision") }
            checked.referencedDrills = CueDrillText.contentIndex[pilotID]?.drills ?? ["drill_c001", "drill_c010"]
            checked.pilotLanguage = language
            return checked
        } catch {
            NSLog("CuePlanText %@ + %@ fallback: %@", sourcePath, tablePath, String(describing: error))
            return Self(strings: [:], isFallback: true)
        }
    }

    // The accepted revision must come from the reviewed inventory, never from the packet.
    // This path has no bundle lookup or cache and can also check staged plans before activation.
    static func load(planID: String, language: CueLanguage, revision: String,
                     source: Data, packet packetData: Data) -> Self {
        guard language != .simplified else { return original }
        do {
            let digest = SHA256.hash(data: source).map { String(format: "%02x", $0) }.joined()
            guard digest == revision
            else { throw Invalid.field("source revision") }
            let expected = try JSONDecoder().decode(Source.self, from: source).displayPaths(planID: planID)
            let packet = try CueTranslationObject(packetData).completePacket()
            guard Set(packet.keys) == ["schema", "id", "language", "sourceSHA256", "strings"]
            else { throw Invalid.field("header") }
            guard let version = packet["schema"] as? NSNumber,
                  CFGetTypeID(version) == CFNumberGetTypeID(), !CFNumberIsFloatType(version), version == 1
            else { throw Invalid.field("schema") }
            guard packet["id"] as? String == planID else { throw Invalid.field("id") }
            guard packet["language"] as? String == language.rawValue else { throw Invalid.field("language") }
            guard packet["sourceSHA256"] as? String == digest else { throw Invalid.field("sourceSHA256") }
            guard let strings = packet["strings"] as? [String: String] else { throw Invalid.field("strings") }
            let difference = Set(expected.keys).symmetricDifference(strings.keys)
            guard difference.isEmpty else { throw Invalid.paths(difference.sorted()) }
            for (path, value) in strings where !CueTranslationObject.readable(value) {
                throw Invalid.field(path)
            }
            return Self(strings: strings, originals: expected, isFallback: false)
        } catch {
            NSLog("CuePlanText %@ %@ fallback: %@", planID, language.rawValue, String(describing: error))
            return Self(strings: [:], isFallback: true)
        }
    }

    private enum Invalid: Error {
        case field(String)
        case paths([String])
    }

    // Only stable identities determine the pilot's required paths, never localized text or order.
    private struct Source: Decodable {
        let id: String
        let nameZh, description: String
        let stages: [Stage]

        struct Stage: Decodable {
            let id: String
            let title, goal: String
            let lessons: [Lesson]
        }

        struct Lesson: Decodable {
            let id: String
            let title, summary: String
        }

        func displayPaths(planID: String) throws -> [String: String] {
            guard id == planID, !stages.isEmpty else { throw Invalid.field("source.id/stages") }
            var paths = ["nameZh": nameZh, "description": description]
            for stage in stages {
                guard stage.id.hasPrefix(id + "."), !stage.lessons.isEmpty,
                      paths.updateValue(stage.title, forKey: stage.id + "/title") == nil else { throw Invalid.field(stage.id) }
                paths[stage.id + "/goal"] = stage.goal
                for lesson in stage.lessons {
                    guard lesson.id.hasPrefix(stage.id + "."),
                          paths.updateValue(lesson.title, forKey: lesson.id + "/title") == nil else { throw Invalid.field(lesson.id) }
                    paths[lesson.id + "/summary"] = lesson.summary
                }
            }
            return paths
        }
    }
    #endif
}
