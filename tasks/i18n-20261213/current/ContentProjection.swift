import Foundation
import CryptoKit

// Test-only reader. Source IDs, dose, shot parameters and media never come from a language packet.
private struct Request: Decodable {
    let id, lang, source, digest, packet, packetDigest, probePath: String
    let count: Int
    let rotated: [String: String]
}

private enum Issue: Error { case mismatch(String) }

private func sha(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

private func read(_ path: String) throws -> Data {
    try Data(contentsOf: URL(fileURLWithPath: path))
}

// An isolated registry exercises the same resource requests as the app. It never
// changes the live cache, published image files or enrollment of a lesson.
private struct ReaderImages: Decodable {
    let selected: Set<String>
    let files: [String: String]
    let original, current, manifest, digest: String

    func verify(_ drill: DrillContent, request r: Request, roles: [String: String], packet: Packet) throws {
        guard let language = CueLanguage(rawValue: r.lang), let tutorial = drill.tutorial else {
            throw Issue.mismatch(r.id)
        }
        let sections = tutorial.formations?.flatMap(\.sections) ?? tutorial.sections ?? []
        let names = sections.compactMap(\.image)
        guard names.allSatisfy({ files[$0] != nil }), names.count == Set(names).count else {
            throw Issue.mismatch(r.id + " image coverage")
        }
        let directory = URL(fileURLWithPath: r.source).deletingLastPathComponent().lastPathComponent
        let table = CueDrillText.Table(sha256: r.packetDigest, mapping: .init(roles: roles, landscape: r.rotated))
        let lesson = CueDrillText.Lesson(category: directory, sourceSHA256: r.digest, tables: [language: table])
        let registry = CueDrillText.Registry(posterSHA256: digest, lessons: [r.id: lesson])
        let source = try read(r.source), text = try read(r.packet), posters = try read(manifest)
        let old = try read(current)
        guard let existing = try JSONSerialization.jsonObject(with: old) as? [String: Any] else { throw Issue.mismatch(current) }
        let registered = names.allSatisfy { existing[$0] != nil }
        var calls = 0
        func candidate(scene: Bool, missing: String? = nil, swapped: String? = nil,
                       prior: Bool = false) throws -> CueDrillText? {
            let expected = Set(names.map { "TutorialFigures/" + $0 + ".heic" })
            var seen = Set<String>()
            var invalidRequest = false
            let cache = CueDrillText.Cache(registry: prior
                ? .init(posterSHA256: sha(old), lessons: [r.id: lesson]) : registry) { path in
                calls += 1
                switch path {
                case "Drills/" + directory + "/" + r.id + ".json": return source
                case "CueDrill-" + r.id + "-" + r.lang + ".json": return text
                case "CueTutorialFigures.json": return prior ? old : posters
                default:
                    guard expected.contains(path) else {
                        invalidRequest = true
                        throw Issue.mismatch(path)
                    }
                    let name = URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
                    seen.insert(name)
                    if missing == name { throw CocoaError(.fileNoSuchFile) }
                    let key = swapped == name ? names.first(where: { $0 != name }) : name
                    guard let key, let file = files[key] else { throw Issue.mismatch(name) }
                    return try read(scene ? file : original + "/" + key + ".heic")
                }
            }
            let first = cache.candidate(id: r.id, language: language)?.display(for: drill)
            let before = calls
            let second = cache.candidate(id: r.id, language: language)?.display(for: drill)
            guard !invalidRequest, before == calls, first?.name == second?.name,
                  first == nil || seen == Set(names), missing.map(seen.contains) ?? true,
                  swapped.map(seen.contains) ?? true else { throw Issue.mismatch(r.id + " cache or file lookup") }
            return first
        }
        for scene in [false, true] {
            guard let result = try candidate(scene: scene) else { throw Issue.mismatch(r.id + " image read") }
            try packet.checkDisplay(drill, request: r, roles: roles, loaded: result)
        }
        guard try (candidate(scene: true, prior: true) != nil) == registered else {
            throw Issue.mismatch(r.id + " original enrollment")
        }
        if let first = names.first, let last = names.last {
            guard try candidate(scene: true, missing: first) == nil,
                  try candidate(scene: false, swapped: last) == nil else {
                throw Issue.mismatch(r.id + " bad image accepted")
            }
        }
        print("reader", r.id, r.lang, names.count, registered ? "current" : "candidate",
              names.isEmpty ? "text-only" : "original+scene missing+swapped", "cache", calls)
    }
}

private struct Packet {
    var remaining: [String: String]
    var rotated: [String: String]

    init(_ request: Request, raw: Data) throws {
        let data = try read(request.packet)
        let object = try CueTranslationObject(data).completePacket()
        guard sha(data) == request.packetDigest, sha(raw) == request.digest,
              Set(object.keys) == ["schema", "id", "language", "sourceSHA256", "strings"],
              let version = object["schema"] as? NSNumber,
              CFGetTypeID(version) == CFNumberGetTypeID(), !CFNumberIsFloatType(version), version == 1,
              object["id"] as? String == request.id, object["language"] as? String == request.lang,
              object["sourceSHA256"] as? String == request.digest,
              let values = object["strings"] as? [String: String], values.count == request.count
        else { throw Issue.mismatch(request.id) }
        remaining = values
        rotated = request.rotated
    }

    @discardableResult
    mutating func take(_ path: String, _ original: String?, detail: Bool = false) throws -> String? {
        guard let original, !original.isEmpty else { return original }
        guard let value = remaining.removeValue(forKey: path), CueTranslationObject.readable(value)
        else { throw Issue.mismatch(path) }
        if detail, let other = rotated.removeValue(forKey: path) {
            guard value != other, CueTranslationObject.readable(other) else { throw Issue.mismatch(path) }
        }
        return value
    }

    // Alter only the in-memory candidate. Recompute its digest so a stale-file
    // rejection cannot masquerade as validation of the damaged teaching field.
    func verifyDamagedField(_ request: Request, source: Data, roles: [String: String]) throws {
        let key = request.probePath
        guard let language = CueLanguage(rawValue: request.lang), let original = remaining[key]
        else { throw Issue.mismatch(request.id + "/" + key) }
        let data = try read(request.packet)
        guard sha(data) == request.packetDigest else { throw Issue.mismatch(request.packet) }
        var packet = try CueTranslationObject(data).completePacket()
        for (kind, value) in [("direction", original + "\u{202E}12"),
                              ("blank", "\u{2800}"), ("replacement", original + "\u{FFFD}")] {
            var fields = remaining
            fields[key] = value
            packet["strings"] = fields
            let damaged = try JSONSerialization.data(withJSONObject: packet)
            if request.id.hasPrefix("plan_") {
                let result = CuePlanText.load(planID: request.id, language: language, revision: request.digest,
                                              source: source, packet: damaged)
                guard result.isFallback, remaining.keys.allSatisfy({ result.text($0, fallback: "原文") == "原文" })
                else { throw Issue.mismatch(request.id + " partial display after " + kind) }
            } else {
                do {
                    _ = try CueDrillText.preview(source: source, sourceRevision: request.digest, language: language,
                                                 packet: damaged, packetRevision: sha(damaged),
                                                 mapping: .init(roles: roles, landscape: rotated))
                } catch {
                    guard String(describing: error) == "field(\"\(key)\")" else { throw error }
                    continue
                }
                throw Issue.mismatch(request.id + " accepted " + kind)
            }
        }
        print("damaged", request.id, request.lang, key, "direction blank replacement")
    }

    mutating func plan(_ plan: OfficialPlan, request: Request, source: Data) throws {
        // Compare all visible values with the app reader before consuming the DTO.
        // The inventory, independent of the packet header, pins the accepted revision.
        guard let language = CueLanguage(rawValue: request.lang) else { throw Issue.mismatch(request.lang) }
        let data = try read(request.packet)
        func load(_ candidate: Data, revision: String = request.digest) -> CuePlanText {
            CuePlanText.load(planID: request.id, language: language, revision: revision,
                             source: source, packet: candidate)
        }
        let display = load(data)
        guard !display.isFallback, display.text("not-a-path", fallback: "历史") == "历史",
              remaining.allSatisfy({ display.text($0.key, fallback: "") == $0.value }) else {
            throw Issue.mismatch(request.id + " display")
        }
        // Removing one lesson must also suppress the plan title, even if the rest is valid.
        var damaged = try CueTranslationObject(data).completePacket()
        var incomplete = remaining
        guard let lesson = plan.lessons.first,
              incomplete.removeValue(forKey: lesson.id + "/title") != nil else {
            throw Issue.mismatch(request.id + " no lesson")
        }
        damaged["strings"] = incomplete
        let partial = load(try JSONSerialization.data(withJSONObject: damaged))
        let stale = load(data, revision: String(repeating: "0", count: 64))
        damaged["strings"] = remaining
        damaged["id"] = request.id + "_other"
        let another = load(try JSONSerialization.data(withJSONObject: damaged))
        for invalid in [partial, stale, another] {
            guard invalid.isFallback, remaining.keys.allSatisfy({ invalid.text($0, fallback: "原文") == "原文" })
            else { throw Issue.mismatch(request.id + " partial fallback") }
        }
        // An unchanged Traditional spelling can conceal a reader that always returns the snapshot.
        var marked = try CueTranslationObject(data).completePacket()
        marked["strings"] = remaining.mapValues { $0 + " · QA" }
        let probe = load(try JSONSerialization.data(withJSONObject: marked))
        guard !probe.isFallback else { throw Issue.mismatch(request.id + " snapshot probe") }
        func checkField(_ path: String, _ sourceText: String?) throws {
            guard let original = sourceText, !original.isEmpty, let expected = try take(path, original),
                  display.text(path, fallback: original) == expected,
                  probe.text(path, fallback: original) == expected + " · QA"
            else { throw Issue.mismatch(request.id + " matching snapshot " + path) }
            // A different, nonempty Chinese value from the same real plan must survive verbatim.
            let other = original == plan.nameZh ? plan.description : plan.nameZh
            guard !other.isEmpty, other != original, other != expected,
                  display.text(path, fallback: other) == other
            else { throw Issue.mismatch(request.id + " mismatched snapshot " + path) }
        }
        try checkField("nameZh", plan.nameZh)
        try checkField("description", plan.description)
        for stage in plan.stages {
            try checkField(stage.id + "/title", stage.title)
            try checkField(stage.id + "/goal", stage.goal)
            for lesson in stage.lessons {
                try checkField(lesson.id + "/title", lesson.title)
                try checkField(lesson.id + "/summary", lesson.summary)
            }
        }
    }

    func checkDisplay(_ source: DrillContent, request: Request, roles: [String: String], loaded: CueDrillText? = nil) throws {
        guard let language = CueLanguage(rawValue: request.lang), let tutorial = source.tutorial
        else { throw Issue.mismatch(request.id) }
        let display = try loaded ?? CueDrillText.preview(source: read(request.source), sourceRevision: request.digest,
                                              language: language, packet: read(request.packet),
                                              packetRevision: request.packetDigest,
                                              mapping: .init(roles: roles, landscape: rotated))
        guard display.isLocalized, !display.isFallback, display.name == remaining["nameZh"]
        else { throw Issue.mismatch(request.id + " name") }
        for orientation in PocketDisplay.Orientation.allCases {
            let expected = orientation == .portrait ? remaining : remaining.merging(rotated) { _, new in new }
            let points = source.coachingPoints.map { expected["coaching/\(sha(Data($0.utf8)).prefix(16))/text"] }
            guard let details = display.details(for: orientation),
                  details.description == expected["description"], details.standardCriteria == expected["standardCriteria"],
                  details.coachingPoints == points else { throw Issue.mismatch(request.id + " orientation") }
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        func compare(_ original: [TutorialSection], _ translated: [TutorialSection]?, token: String) throws {
            guard let translated, translated.count == original.count else { throw Issue.mismatch(token) }
            for (before, after) in zip(original, translated) {
                guard let key = before.image ?? roles[before.title] else { throw Issue.mismatch(before.title) }
                let path = "tutorial/\(token)/\(key)/"
                guard before.image == after.image, before.clip == after.clip,
                      try encoder.encode(before.params) == encoder.encode(after.params),
                      after.title == remaining[path + "title"],
                      after.content == (remaining[path + "content"] ?? before.content),
                      after.caption == (remaining[path + "caption"] ?? before.caption),
                      before.items?.count == after.items?.count else { throw Issue.mismatch(path) }
                for (item, actual) in zip(before.items ?? [], after.items ?? []) {
                    let prefix = path + "items/" + sha(Data(item.label.utf8)).prefix(16) + "/"
                    guard actual.label == remaining[prefix + "label"], actual.text == remaining[prefix + "text"]
                    else { throw Issue.mismatch(prefix) }
                }
            }
        }
        let tokens = source.sets.perFormation?.map(\.token) ?? []
        if let sections = tutorial.sections {
            guard display.formations == nil else { throw Issue.mismatch("unexpected groups") }
            try compare(sections, display.sections, token: tokens.first ?? "rules")
        } else {
            guard let groups = tutorial.formations, let translated = display.formations, display.sections == nil,
                  groups.map(\.id) == translated.map(\.id), groups.count == tokens.count
            else { throw Issue.mismatch("formation identities") }
            for (token, pair) in zip(tokens, zip(groups, translated)) {
                guard pair.1.title == remaining["tutorial/" + token + "/title"] else { throw Issue.mismatch(token) }
                try compare(pair.0.sections, pair.1.sections, token: token)
            }
        }
    }

    mutating func drill(_ source: DrillContent, roles: [String: String]) throws -> Int {
        try take("nameZh", source.nameZh)
        try take("description", source.description, detail: true)
        try take("standardCriteria", source.standardCriteria, detail: true)
        for point in source.coachingPoints {
            let key = sha(Data(point.utf8)).prefix(16)
            try take("coaching/\(key)/text", point, detail: true)
        }
        guard let tutorial = source.tutorial else { throw Issue.mismatch(source.id) }
        let tokens = source.sets.perFormation?.map(\.token) ?? []
        if let sections = tutorial.sections {
            let rules = tokens.isEmpty && tutorial.tutorialKind == .ruleset
            guard tutorial.formations == nil, rules || tokens.count == 1 else { throw Issue.mismatch(source.id) }
            return try consume(sections, token: rules ? "rules" : tokens[0], roles: roles)
        }
        guard let groups = tutorial.formations, groups.count == tokens.count else { throw Issue.mismatch(source.id) }
        var total = 0
        for (group, token) in zip(groups, tokens) {
            // Some display IDs predate the dose tokens. Confirm correspondence via the original image series.
            guard group.sections.first(where: { $0.image != nil })?.image == source.id + "_" + token + "_initial"
            else { throw Issue.mismatch(group.id) }
            try take("tutorial/" + token + "/title", group.title)
            total += try consume(group.sections, token: token, roles: roles)
        }
        return total
    }

    mutating func consume(_ sections: [TutorialSection], token: String, roles: [String: String]) throws -> Int {
        for section in sections {
            guard let key = section.image ?? roles[section.title] else { throw Issue.mismatch(section.title) }
            let prefix = "tutorial/" + token + "/" + key + "/"
            try take(prefix + "title", section.title)
            try take(prefix + "content", section.content)
            try take(prefix + "caption", section.caption)
            for item in section.items ?? [] {
                let base = prefix + "items/" + sha(Data(item.label.utf8)).prefix(16) + "/"
                try take(base + "label", item.label)
                try take(base + "text", item.text)
            }
        }
        return sections.count
    }
}

@main enum ContentProjection {
    // Exercise the process-wide readers in a disposable bundle. The reference packets
    // are kept outside that bundle, so mutating or removing one cannot change the oracle.
    private static func checkBundle(_ requests: [Request], roles: [String: String]) throws {
        let decoder = JSONDecoder()
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        func checkOriginal(_ display: CueDrillText, _ source: DrillContent, fallback: Bool) throws {
            guard !display.isLocalized, display.isFallback == fallback, display.name == source.nameZh,
                  display.details(for: .portrait) == nil, display.landscapeDescription == nil,
                  try encoder.encode(display.sections) == encoder.encode(source.tutorial?.sections),
                  try encoder.encode(display.formations) == encoder.encode(source.tutorial?.formations)
            else { throw Issue.mismatch(source.id + " partial fallback") }
        }
        for pass in ["first", "revisit"] {
            for request in requests {
                let raw = try read(request.source)
                let packet = try Packet(request, raw: raw)
                guard let lang = CueLanguage(rawValue: request.lang), lang != .simplified else {
                    throw Issue.mismatch(request.lang)
                }
                let id = request.id
                let status: String
                if id.hasPrefix("plan_") {
                    let plan = try decoder.decode(OfficialPlan.self, from: raw)
                    let current = CuePlanText.resolve(planID: id, language: lang)
                    let original = CuePlanText.resolve(planID: id, language: .simplified)
                    let name = current.text("nameZh", fallback: "")
                    let warm = CuePlanText.resolve(planID: id, language: lang)
                    guard plan.id == id, !original.isFallback,
                          original.text("nameZh", fallback: plan.nameZh) == plan.nameZh,
                          current.text("nameZh", fallback: "我的原名") == "我的原名",
                          warm.isFallback == current.isFallback else { throw Issue.mismatch(id + " stored name") }
                    for (key, value) in packet.remaining {
                        let expected = name.isEmpty ? "" : value
                        guard current.text(key, fallback: "") == expected, warm.text(key, fallback: "") == expected,
                              original.text(key, fallback: "") == "" else { throw Issue.mismatch(id + "/" + key) }
                    }
                    if name.isEmpty {
                        guard current.text("nameZh", fallback: plan.nameZh) == plan.nameZh else {
                            throw Issue.mismatch(id + " original plan title")
                        }
                        status = current.isFallback ? "fallback" : "unregistered"
                    } else {
                        guard !current.isFallback, current.text("nameZh", fallback: plan.nameZh) == name else {
                            throw Issue.mismatch(id + " title")
                        }
                        status = "translated"
                    }
                } else {
                    let drill = try decoder.decode(DrillContent.self, from: raw)
                    guard drill.id == id else { throw Issue.mismatch(id) }
                    let current = CueDrillText.resolve(drill: drill, language: lang)
                    try checkOriginal(CueDrillText.resolve(drill: drill, language: .simplified), drill, fallback: false)
                    if current.isLocalized {
                        try packet.checkDisplay(drill, request: request, roles: roles, loaded: current)
                        if pass == "first" {
                            // Keep ID and name unchanged, just like a new revision with revised instructions.
                            var changed = try JSONSerialization.jsonObject(with: raw) as! [String: Any]
                            changed["description"] = drill.description + " · 旧稿"
                            let stale = try decoder.decode(DrillContent.self, from: JSONSerialization.data(withJSONObject: changed))
                            guard stale.description != drill.description else { throw Issue.mismatch(id + " probe") }
                            try checkOriginal(CueDrillText.resolve(drill: stale, language: lang), stale, fallback: true)
                        }
                        try packet.checkDisplay(drill, request: request, roles: roles,
                                                loaded: CueDrillText.resolve(drill: drill, language: lang))
                        status = "translated"
                    } else {
                        try checkOriginal(current, drill, fallback: true)
                        try checkOriginal(CueDrillText.resolve(drill: drill, language: lang), drill, fallback: true)
                        status = "fallback"
                    }
                }
                print(pass, id, request.lang, status, request.count, request.packetDigest)
            }
        }
    }

    static func main() throws {
        let decoder = JSONDecoder()
        let requests = try decoder.decode([Request].self, from: read(CommandLine.arguments[1]))
        let roles = try decoder.decode([String: String].self, from: read(CommandLine.arguments[2]))
        if CommandLine.arguments.count == 4, CommandLine.arguments[3] == "--bundle" {
            try checkBundle(requests, roles: roles)
            return
        }
        let images = try CommandLine.arguments.count > 3
            ? decoder.decode(ReaderImages.self, from: read(CommandLine.arguments[3])) : nil
        for request in requests {
            let raw = try read(request.source)
            var packet = try Packet(request, raw: raw)
            try packet.verifyDamagedField(request, source: raw, roles: roles)
            var count = 0
            if request.id.hasPrefix("plan_") {
                let plan = try decoder.decode(OfficialPlan.self, from: raw)
                guard plan.id == request.id else { throw Issue.mismatch(plan.id) }
                try packet.plan(plan, request: request, source: raw)
                count = plan.lessons.count
            } else {
                let drill = try decoder.decode(DrillContent.self, from: raw)
                guard drill.id == request.id else { throw Issue.mismatch(drill.id) }
                try packet.checkDisplay(drill, request: request, roles: roles)
                if let images, images.selected.contains(request.id) {
                    try images.verify(drill, request: request, roles: roles, packet: packet)
                }
                count = try packet.drill(drill, roles: roles)
            }
            guard packet.remaining.isEmpty, packet.rotated.isEmpty else { throw Issue.mismatch(request.id) }
            print(request.id, request.lang, request.count, count, request.rotated.count, request.packetDigest)
        }
    }
}
