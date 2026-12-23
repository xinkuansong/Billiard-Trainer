import Foundation

// Isolate all proposed titles from the app's registry and the live reader cache.
private struct Lesson: Decodable {
    struct Translation: Decodable {
        let digest, title, file: String
    }
    let id, category, revision, source: String
    let translations: [String: Translation]
}

private struct Result: Encodable {
    let id: String
    let originals, active, proposed, references, addEnglish, addHant: [String]
}

private struct Hit: Encodable {
    let id, kind, query: String
    let activeLibrary, activePicker, proposedLibrary, proposedPicker: [String]
    let referencesLibrary, referencesPicker: [String]
    let addEnglishLibrary, addEnglishPicker, addHantLibrary, addHantPicker: [String]
}

private enum Invalid: Error { case lookup(String) }

@main enum SearchProjection {
    static func main() throws {
        let decoder = JSONDecoder()
        let input = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
        let records = try decoder.decode([Lesson].self, from: input)
        let languages: [CueLanguage] = [.traditional, .english]
        var rows: [Result] = []
        for record in records {
            let bytes = try Data(contentsOf: URL(fileURLWithPath: record.source))
            let drill = try decoder.decode(DrillContent.self, from: bytes)
            guard drill.id == record.id else { throw Invalid.lookup(record.id) }
            let source = "Drills/\(record.category)/\(drill.id).json"
            var files = [source: bytes]
            var tables: [CueLanguage: CueDrillText.Table] = [:]
            var titles: [String] = []
            func path(_ language: CueLanguage) -> String { "CueDrill-\(drill.id)-\(language.rawValue).json" }
            for language in languages {
                guard let packet = record.translations[language.rawValue] else { throw Invalid.lookup(record.id) }
                files[path(language)] = try Data(contentsOf: URL(fileURLWithPath: packet.file))
                tables[language] = .init(sha256: packet.digest, mapping: .init(roles: [:], landscape: [:]))
                titles.append(packet.title)
            }
            let lesson = CueDrillText.Lesson(category: record.category, sourceSHA256: record.revision, tables: tables)
            let registry = CueDrillText.Registry(posterSHA256: "", lessons: [record.id: lesson])
            func check(_ dto: DrillContent, replacement: [String: Data] = [:], expected: [String]) throws {
                var reads: [String] = []
                let actual = CueDrillText.searchAliases(dto, registry: registry) { key in
                    reads.append(key)
                    guard let file = replacement[key] ?? files[key] else { throw Invalid.lookup(key) }
                    return file
                }
                let allowed = expected.isEmpty ? [source] : Array(files.keys)
                guard actual == expected, reads.sorted() == allowed.sorted() else { throw Invalid.lookup(record.id) }
            }
            try check(drill, expected: titles)
            // A well-formed packet with valid-looking text can still be the wrong one.
            for (i, language) in languages.enumerated() {
                let other = path(languages[1-i])
                guard let swapped = files[other], let original = files[path(language)] else {
                    throw Invalid.lookup(record.id)
                }
                for invalid in [Data(), swapped, original + Data([0x20])] {
                    try check(drill, replacement: [path(language): invalid], expected: [titles[1-i]])
                }
            }
            var custom = try JSONSerialization.jsonObject(with: bytes) as? [String: Any]
            custom?["nameZh"] = drill.nameZh + " · 自订"
            guard let custom else { throw Invalid.lookup(record.id) }
            let edited = try decoder.decode(DrillContent.self, from: JSONSerialization.data(withJSONObject: custom))
            try check(edited, expected: [])
            try check(drill, replacement: [source: bytes + Data([0x20])], expected: [])
            let active = CueDrillText.searchAliases(drill)
            guard active == titles, CueDrillText.searchAliases(edited).isEmpty else {
                throw Invalid.lookup(record.id + " enrolled titles")
            }
            // Keep exercising partial enrollment even when the app ships both tables internally.
            let empty = CueDrillText.Registry(posterSHA256: "", lessons: [:])
            let references = CueDrillText.searchAliases(drill, registry: empty)
            func adding(_ language: CueLanguage?) throws -> [String] {
                let partial = CueDrillText.Lesson(category: record.category, sourceSHA256: record.revision,
                                                 tables: tables.filter { $0.key == language })
                let staged = CueDrillText.Registry(posterSHA256: "", lessons: [record.id: partial])
                var unexpected = [String]()
                func read(_ key: String) throws -> Data {
                    if (key == source || key == language.map(path)), let file = files[key] { return file }
                    if drill.id == "drill_c014", key == "CueDrill-drill_c010-zh-Hant.json",
                       let root = Bundle.main.resourceURL {
                        return try Data(contentsOf: root.appendingPathComponent(key))
                    }
                    unexpected.append(key)
                    throw Invalid.lookup(key)
                }
                let aliases = CueDrillText.searchAliases(drill, registry: staged, read: read)
                let customAliases = CueDrillText.searchAliases(edited, registry: staged, read: read)
                var expected = Set(references)
                if let language, let title = record.translations[language.rawValue]?.title { expected.insert(title) }
                guard unexpected.isEmpty, Set(aliases) == expected, aliases.count == expected.count, customAliases.isEmpty
                else { throw Invalid.lookup(record.id) }
                if let language {
                    let damaged = CueDrillText.searchAliases(drill, registry: staged) { key in
                        if key == path(language) { return Data() }
                        return try read(key)
                    }
                    let referenceOnly = references.filter { $0 != record.translations[language.rawValue]?.title }
                    guard damaged == referenceOnly, unexpected.isEmpty else { throw Invalid.lookup(record.id + " damaged") }
                }
                if drill.id == "drill_c014", language != .traditional {
                    let invalidGuide = CueDrillText.searchAliases(drill, registry: staged) { key in
                        if key == "CueDrill-drill_c010-zh-Hant.json" { return Data() }
                        return try read(key)
                    }
                    guard invalidGuide == aliases.filter({ !references.contains($0) }), unexpected.isEmpty
                    else { throw Invalid.lookup(record.id + " guide") }
                }
                return aliases
            }
            // X1 can register only the artwork. It must leave every existing search alias intact.
            guard try adding(nil) == references else { throw Invalid.lookup(record.id + " artwork") }
            rows.append(Result(id: record.id, originals: [drill.nameZh, drill.nameEn], active: active,
                               proposed: titles, references: references,
                               addEnglish: try adding(.english), addHant: try adding(.traditional)))
        }
        struct Entry { let id: String; let names: [String] }
        func index(_ key: KeyPath<Result, [String]>) -> [Entry] {
            rows.map { row in
                let names = row.originals + row[keyPath: key]
                return Entry(id: row.id, names: names.map { $0.lowercased() })
            }
        }
        let active = index(\.active), proposed = index(\.proposed)
        let references = index(\.references)
        let addEnglish = index(\.addEnglish), addHant = index(\.addHant)
        // check_search.py includes the production query type in this compilation.
        func matches(_ text: String, _ drills: [Entry], picker: Bool) -> [String] {
            let query = DrillNameQuery(text)
            if picker { return drills.filter { query.matches($0.names) }.map(\.id) }
            let searchNames = Dictionary(uniqueKeysWithValues: drills.map { ($0.id, $0.names) })
            return drills.filter { query.matches(searchNames[$0.id] ?? []) }.map(\.id)
        }
        var hits: [Hit] = []
        for row in rows {
            let fields = ["zh-Hans", "legacy", "zh-Hant", "en"]
            for (key, query) in zip(fields, row.originals + row.proposed) {
                hits.append(Hit(id: row.id, kind: key, query: query,
                                activeLibrary: matches(query, active, picker: false),
                                activePicker: matches(query, active, picker: true),
                                proposedLibrary: matches(query, proposed, picker: false),
                                proposedPicker: matches(query, proposed, picker: true),
                                referencesLibrary: matches(query, references, picker: false),
                                referencesPicker: matches(query, references, picker: true),
                                addEnglishLibrary: matches(query, addEnglish, picker: false),
                                addEnglishPicker: matches(query, addEnglish, picker: true),
                                addHantLibrary: matches(query, addHant, picker: false),
                                addHantPicker: matches(query, addHant, picker: true)))
            }
        }
        let output = try JSONEncoder().encode([Locale.current.identifier: hits])
        FileHandle.standardOutput.write(output)
    }
}
