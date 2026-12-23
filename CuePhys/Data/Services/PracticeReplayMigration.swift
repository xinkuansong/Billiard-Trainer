import Foundation
import Compression

/// The historical path preserves every byte outside reviewed playback values.
/// In particular it does not decode/re-encode unknown fields or numeric facts.
enum PracticeReplayMigration {
    enum Failure: Error { case invalidJSON, invalidCompressedPayload, inconsistentSummary }
    struct Change: Sendable {
        let payload: Data
        let summary: TrainingSimulationReadInput
        let bytesRemoved: Int
    }
    private struct Header: Decodable {
        struct Question: Decodable { let id: UUID }
        struct Attempt: Decodable { let questionID: UUID }
        let version: Int
        let id: UUID
        let ownerKey: String
        let status: String
        let questions: [Question]
        let cursor: Int
        let attempts: [Attempt]?
    }
    static func prepare(_ source: TrainingSummarySource, retiringSupersededActive: Bool = false) throws -> Change? {
        let magic: String
        switch source.kind {
        case "separationPractice": magic = "SP01"
        case "twoBallPractice": magic = "TB01"
        case "threeBallPractice": magic = "3B01"
        case "bankPractice": magic = "BP01"
        case "kickPractice": magic = "KP01"
        case "kBallPractice": magic = "KB01"
        case "defensePractice": magic = "DP01"
        case "massePractice", "jumpPractice": magic = "SQ01"
        default: return nil // Accuracy stores facts already, not dense recordings.
        }
        guard source.payloadVersion == 1, let data = source.payload, data.count < 1_450_000 else { return nil }
        let compressed = data.starts(with: Data(magic.utf8))
        guard compressed || source.kind == "separationPractice" else { return nil }
        let raw: Data
        if compressed {
            guard let decoded = try decompressReplay(Data(data.dropFirst(4))) else { return nil }
            raw = decoded
        } else { raw = data }
        guard raw.count < 32_000_000 else { return nil }
        let header = try JSONDecoder().decode(Header.self, from: raw)
        guard header.version == 1, header.id == source.key.id, header.ownerKey == source.key.ownerKey,
              ["active", "completed", "ended"].contains(header.status), header.questions.indices.contains(header.cursor) else { return nil }
        let retiring = retiringSupersededActive && header.status == "active"
        let closed = header.status != "active" || retiring
        guard closed || source.kind == "separationPractice" else { return nil }
        let before = TrainingSummaryBuilder.build(source)
        guard before.state != .unreadable else { return nil }
        let planar = ["trajectory": "[]", "frames": "{}", "captures": "[]", "sounds": "[]", "replayDiscarded": "true"]
        let display = ["initialPoses": "{}", "finalPoses": "{}", "viewBookmark": "null", "shotBookmark": "null"]
        var targets: [[String]: [String: String]] = [:]
        if source.kind == "separationPractice" {
            for (index, attempt) in (header.attempts ?? []).enumerated()
                where closed || attempt.questionID != header.questions[header.cursor].id {
                targets[["attempts", String(index)]] = planar
            }
            if closed { targets[["latestShot"]] = planar; targets[[]] = display }
        } else if closed {
            let spatial = magic == "SQ01"
            targets[["latestShot", "physical"]] = spatial
                ? ["paths": "{}", "sounds": "null", "camera": "null", "replayDiscarded": "true"] : planar
            targets[[]] = spatial ? ["bookmark": "null"] : display
            if source.kind == "threeBallPractice" {
                targets[["firstStageCheckpoint", "shot", "physical"]] = planar
                targets[["firstStageCheckpoint"]] = display
            }
        }
        if retiring { targets[[], default: [:]]["status"] = "\"ended\"" }
        var editor = ReplayJSONEditor(data: raw, targets: targets)
        guard let edited = try editor.replacingPlayback() else { return nil }
        let payload = compressed ? Data(magic.utf8) + (try (edited as NSData).compressed(using: .lzfse) as Data) : edited
        guard payload.count < data.count else { return nil }
        let after = TrainingSummaryBuilder.build(source.replacingPayload(payload))
        guard before == after else { throw Failure.inconsistentSummary }
        return .init(payload: payload, summary: .init(key: source.key, kind: source.kind,
            compatible: true, hasAnswers: after.state == .recorded, startedAt: headerDate(after),
            title: after.title, detail: after.simulation?.detail ?? "", activeMinutes: after.simulation?.activeMinutes,
            facts: after.simulation?.facts, scoredCount: after.simulation?.scoredCount),
            bytesRemoved: data.count - payload.count)
    }
    /// Enforce the existing exclusive raw-size limit during decompression, not
    /// after Foundation has already allocated an arbitrarily large result.
    /// A full destination means the source is at least the limit: retain it.
    static func decompressReplay(_ data: Data, limit: Int = 32_000_000) throws -> Data? {
        precondition(limit > 0)
        guard !data.isEmpty else { throw Failure.invalidCompressedPayload }
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: limit)
        defer { buffer.deallocate() }
        let count = data.withUnsafeBytes { bytes in
            compression_decode_buffer(buffer, limit, bytes.bindMemory(to: UInt8.self).baseAddress!,
                                      data.count, nil, COMPRESSION_LZFSE)
        }
        guard count > 0 else { throw Failure.invalidCompressedPayload }
        guard count < limit else { return nil }
        return Data(bytes: buffer, count: count)
    }
    private static func headerDate(_ summary: TrainingRecordSummary) -> Date {
        // Simulated training histories always use their frozen startedAt instant.
        switch summary.historyDayDate {
        case .instant(let date): return date
        case .manual(_, _, _, let fallback): return fallback
        }
    }
}

extension TrainingSummarySource {
    func replacingPayload(_ value: Data) -> Self {
        .init(key: key, revision: revision, kind: kind, date: date, durationMinutes: durationMinutes,
              note: note, payloadVersion: payloadVersion, payload: value, cognitiveAnswers: cognitiveAnswers,
              origin: origin, drills: drills)
    }
}

/// A narrow token editor, not a JSON serializer. The production decoder validates
/// the document first; skipped subtrees remain untouched, including unknown keys.
struct ReplayJSONEditor {
    let bytes: [UInt8]
    let targets: [[String]: [String: String]]
    private var edits: [(Range<Int>, [UInt8])] = []
    init(data: Data, targets: [[String]: [String: String]]) { bytes = Array(data); self.targets = targets }
    mutating func replacingPlayback() throws -> Data? {
        var offset = 0
        try visit(&offset, path: [])
        whitespace(&offset)
        guard offset == bytes.count else { throw PracticeReplayMigration.Failure.invalidJSON }
        guard !edits.isEmpty else { return nil }
        var result = Data(), previous = 0
        for (range, replacement) in edits.sorted(by: { $0.0.lowerBound < $1.0.lowerBound }) {
            guard range.lowerBound >= previous else { throw PracticeReplayMigration.Failure.invalidJSON }
            result.append(contentsOf: bytes[previous..<range.lowerBound]); result.append(contentsOf: replacement)
            previous = range.upperBound
        }
        result.append(contentsOf: bytes[previous...]); return result
    }
    private func whitespace(_ index: inout Int) {
        while index < bytes.count && [9,10,13,32].contains(bytes[index]) { index += 1 }
    }
    private func stringEnd(_ index: inout Int) throws {
        guard index < bytes.count, bytes[index] == 34 else { throw PracticeReplayMigration.Failure.invalidJSON }
        index += 1
        while index < bytes.count {
            let value = bytes[index]; index += 1
            if value == 34 { return }
            if value == 92 { index += 1 }
        }
        throw PracticeReplayMigration.Failure.invalidJSON
    }
    private func skip(_ index: inout Int) throws {
        whitespace(&index)
        guard index < bytes.count else { throw PracticeReplayMigration.Failure.invalidJSON }
        if bytes[index] == 34 { try stringEnd(&index); return }
        if bytes[index] == 123 || bytes[index] == 91 {
            var depth = 0
            repeat {
                guard index < bytes.count else { throw PracticeReplayMigration.Failure.invalidJSON }
                if bytes[index] == 34 { try stringEnd(&index); continue }
                if bytes[index] == 123 || bytes[index] == 91 { depth += 1 }
                if bytes[index] == 125 || bytes[index] == 93 { depth -= 1 }
                index += 1
            } while depth > 0
        } else {
            let start = index
            while index < bytes.count && ![9,10,13,32,44,93,125].contains(bytes[index]) { index += 1 }
            guard index > start else { throw PracticeReplayMigration.Failure.invalidJSON }
        }
    }
    private mutating func visit(_ index: inout Int, path: [String]) throws {
        whitespace(&index)
        guard path.count < 64, index < bytes.count else { throw PracticeReplayMigration.Failure.invalidJSON }
        guard targets.keys.contains(where: { $0.starts(with: path) }) else { try skip(&index); return }
        if bytes[index] == 123 {
            index += 1; whitespace(&index)
            var seen = Set<String>()
            while index < bytes.count && bytes[index] != 125 {
                let start = index; try stringEnd(&index)
                let key = try JSONDecoder().decode(String.self, from: Data(bytes[start..<index]))
                guard seen.insert(key).inserted else { throw PracticeReplayMigration.Failure.invalidJSON }
                whitespace(&index)
                guard index < bytes.count, bytes[index] == 58 else { throw PracticeReplayMigration.Failure.invalidJSON }
                index += 1; whitespace(&index)
                if let replacement = targets[path]?[key] {
                    let start = index; try skip(&index)
                    let value = Array(replacement.utf8)
                    if Array(bytes[start..<index]) != value { edits.append((start..<index, value)) }
                } else { try visit(&index, path: path + [key]) }
                whitespace(&index)
                if index < bytes.count, bytes[index] == 44 { index += 1; whitespace(&index) }
                else { break }
            }
            guard index < bytes.count, bytes[index] == 125 else { throw PracticeReplayMigration.Failure.invalidJSON }
            if targets[path]?["replayDiscarded"] != nil && !seen.contains("replayDiscarded") {
                edits.append((index..<index, Array(((seen.isEmpty ? "" : ",") + "\"replayDiscarded\":true").utf8)))
            }
            index += 1
        } else if bytes[index] == 91 {
            index += 1; whitespace(&index); var count = 0
            while index < bytes.count && bytes[index] != 93 {
                try visit(&index, path: path + [String(count)]); count += 1; whitespace(&index)
                if index < bytes.count, bytes[index] == 44 { index += 1; whitespace(&index) }
                else { break }
            }
            guard index < bytes.count, bytes[index] == 93 else { throw PracticeReplayMigration.Failure.invalidJSON }
            index += 1
        } else { try skip(&index) }
    }
}

extension PracticeReplayMigration {
    /// Only comparable, currently decodable recovery records participate. Bank
    /// and rule versions are separate groups: an incompatible newer bank must
    /// never displace the older compatible fallback used by recovery.
    struct RecoveryHead: Codable, Sendable, Equatable {
        let id: UUID
        let group: String
        let updatedAt: Date
    }
    static func recoveryHead(_ source: TrainingSummarySource) throws -> RecoveryHead? {
        guard source.payloadVersion == 1, let payload = source.payload, payload.count < 1_450_000 else { return nil }
        let magic: String
        switch source.kind {
        case "separationPractice": magic = "SP01"
        case "bankPractice": magic = "BP01"
        case "kickPractice": magic = "KP01"
        case "kBallPractice": magic = "KB01"
        case "defensePractice": magic = "DP01"
        case "twoBallPractice": magic = "TB01"
        case "threeBallPractice": magic = "3B01"
        case "jumpPractice", "massePractice": magic = "SQ01"
        default: return nil
        }
        let raw: Data
        if payload.starts(with: Data(magic.utf8)) {
            guard let value = try decompressReplay(Data(payload.dropFirst(4))) else { return nil }
            raw = value
        } else if source.kind == "separationPractice" { raw = payload }
        else { return nil }
        // Version field types vary between practices; retain the exact scalar
        // JSON representation for grouping rather than coercing their values.
        guard let tree = try JSONSerialization.jsonObject(with: raw) as? [String: Any],
              tree["status"] as? String == "active", tree["version"] as? Int == 1,
              tree["id"] as? String == source.key.id.uuidString,
              tree["ownerKey"] as? String == source.key.ownerKey,
              let bank = tree["bankFingerprint"] as? String,
              let date = tree["updatedAt"] as? Double, date.isFinite else { return nil }
        let decoder = JSONDecoder()
        let compatible: Bool
        var resumable = true
        switch source.kind {
        case "separationPractice":
            let r = try decoder.decode(SeparationPracticeRecord.self, from: raw)
            compatible = r.isCompatible && r.current != nil
        case "bankPractice":
            let r = try decoder.decode(BankPracticeRecord.self, from: raw)
            compatible = r.isCompatible; resumable = r.canResumeCurrentTraining
        case "kickPractice":
            let r = try decoder.decode(KickPracticeRecord.self, from: raw)
            compatible = r.isCompatible; resumable = r.canResumeCurrentTraining
        case "kBallPractice":
            let r = try decoder.decode(KBallPracticeRecord.self, from: raw)
            compatible = r.isCompatible; resumable = r.canResumeCurrentTraining
        case "defensePractice":
            let r = try decoder.decode(DefensePracticeRecord.self, from: raw)
            compatible = r.isCompatible; resumable = r.canResumeCurrentTraining
        case "twoBallPractice":
            let r = try decoder.decode(TwoBallPracticeRecord.self, from: raw)
            compatible = r.isCompatible; resumable = r.canResumeCurrentTraining
        case "threeBallPractice": compatible = try decoder.decode(ThreeBallPracticeRecord.self, from: raw).isCompatible
        default: compatible = try decoder.decode(SpatialQuizRecord.self, from: raw).isCurrentCompatible
        }
        guard compatible, TrainingSummaryBuilder.build(source).state != .unreadable else { return nil }
        var identity: [String: Any] = ["kind": source.kind, "bank": bank, "resumable": resumable]
        for key in ["physicsVersion", "judgementVersion", "geometryVersion", "scoringVersion", "trainingBankPolicyVersion", "mode"] {
            identity[key] = tree[key] ?? NSNull()
        }
        let group = try JSONSerialization.data(withJSONObject: identity, options: [.sortedKeys]).base64EncodedString()
        return .init(id: source.key.id, group: group, updatedAt: Date(timeIntervalSinceReferenceDate: date))
    }
}
