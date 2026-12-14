import Foundation
#if DEBUG
import CryptoKit
#endif

/// Read-only display strings. The caller keeps the original plan and all training data.
struct CuePlanText: Sendable {
    private let strings: [String: String]
    let isFallback: Bool

    private static let original = Self(strings: [:], isFallback: false)

    static func resolve(planID: String, language: CueLanguage) -> Self {
        #if DEBUG
        guard planID == pilotID else { return original }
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
        strings[path] ?? fallback
    }

    /// Only approved source pairs in the current official lesson can use the pilot titles.
    /// Preserve renamed, unrelated and unavailable content verbatim.
    func drillName(id: String, original: String, language: CueLanguage) -> String {
        guard !strings.isEmpty else { return original }
        let key: CueLanguage.Key
        switch id {
        case "drill_c001": key = .halfTableStraight
        case "drill_c010": key = .stopShots
        default: return original
        }
        guard original == CueLanguage.simplified.text(key) else { return original }
        return language.text(key)
    }

    #if DEBUG
    private static let pilotID = "plan_beginner"

    // Bundle resources are immutable for the process. Cache each language independently,
    // including a failed load, so rendering never retries I/O or reuses another language.
    private static let english = load(language: .english, read: readResource)
    private static let traditional = load(language: .traditional, read: readResource)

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
            let digest = SHA256.hash(data: source).map { String(format: "%02x", $0) }.joined()
            guard digest == "aa0987f1b2ad3d8441242c04db2bfe0fb94ebeaff2b1a48f71860d8d586d9da4"
            else { throw Invalid.field("C44 source revision") }
            let expected = try JSONDecoder().decode(Source.self, from: source).displayPaths()
            let data = try read(tablePath)
            let packet = try CueTranslationObject(data).completePacket()
            guard Set(packet.keys) == ["schema", "id", "language", "sourceSHA256", "strings"]
            else { throw Invalid.field("header") }
            guard let version = packet["schema"] as? NSNumber,
                  CFGetTypeID(version) == CFNumberGetTypeID(), !CFNumberIsFloatType(version), version == 1
            else { throw Invalid.field("schema") }
            guard packet["id"] as? String == pilotID else { throw Invalid.field("id") }
            guard packet["language"] as? String == language.rawValue else { throw Invalid.field("language") }
            guard packet["sourceSHA256"] as? String == digest else { throw Invalid.field("sourceSHA256") }
            guard let strings = packet["strings"] as? [String: String] else { throw Invalid.field("strings") }
            let difference = expected.symmetricDifference(strings.keys)
            guard difference.isEmpty else { throw Invalid.paths(difference.sorted()) }
            for (path, value) in strings where !CueTranslationObject.readable(value) {
                throw Invalid.field(path)
            }
            return Self(strings: strings, isFallback: false)
        } catch {
            NSLog("CuePlanText %@ + %@ fallback: %@", sourcePath, tablePath, String(describing: error))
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
        let stages: [Stage]

        struct Stage: Decodable {
            let id: String
            let lessons: [Lesson]
        }

        struct Lesson: Decodable {
            let id: String
        }

        func displayPaths() throws -> Set<String> {
            guard id == pilotID, !stages.isEmpty else { throw Invalid.field("source.id/stages") }
            var paths: Set<String> = ["nameZh", "description"]
            for stage in stages {
                guard stage.id.hasPrefix(id + "."), !stage.lessons.isEmpty,
                      paths.insert(stage.id + "/title").inserted else { throw Invalid.field(stage.id) }
                paths.insert(stage.id + "/goal")
                for lesson in stage.lessons {
                    guard lesson.id.hasPrefix(stage.id + "."),
                          paths.insert(lesson.id + "/title").inserted else { throw Invalid.field(lesson.id) }
                    paths.insert(lesson.id + "/summary")
                }
            }
            return paths
        }
    }
    #endif
}
