import Foundation
import CryptoKit

/// Owner-scoped, per-session atomic checkpoints. Two open sessions never overwrite
/// one another; migration/resume chooses the newest compatible active checkpoint.
final class TrainingCheckpointStore<Value: Codable> {
    private struct Envelope: Codable {
        var version = 1
        let owner: String
        let project: TrainingProject
        let id: UUID
        let updatedAt: Date
        let value: Value
    }
    private let owner: String
    private let project: TrainingProject
    private let directory: URL
    private static var testRoot: URL { FileManager.default.temporaryDirectory.appendingPathComponent("training-checkpoints-test-\(ProcessInfo.processInfo.processIdentifier)") }
    init(project: TrainingProject, owner: String, root: URL? = nil) {
        self.owner = owner; self.project = project
        let hash = SHA256.hash(data: Data(owner.utf8)).map { String(format: "%02x", $0) }.joined()
        var base = root ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("CuePhys/TrainingCheckpoints")
        #if DEBUG
        if root == nil, ProcessInfo.processInfo.arguments.contains("-v50.inMemoryStore") { base = Self.testRoot }
        #endif
        directory = base.appendingPathComponent(hash).appendingPathComponent(project.rawValue)
    }
    func save(_ value: Value, id: UUID, now: Date = Date()) throws {
        let data = try JSONEncoder().encode(Envelope(owner: owner, project: project, id: id, updatedAt: now, value: value))
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: directory.appendingPathComponent(id.uuidString + ".json"), options: .atomic)
    }
    /// Only a recognized envelope owned by this store may be retired. Callers
    /// must establish that answers are durable or a replacement was saved first.
    func remove(id: UUID) throws {
        let file = directory.appendingPathComponent(id.uuidString + ".json")
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        let envelope = try JSONDecoder().decode(Envelope.self, from: Data(contentsOf: file))
        guard envelope.version == 1, envelope.owner == owner, envelope.project == project,
              envelope.id == id else { throw TrainingQuotaLedger.Failure.unreadable }
        try FileManager.default.removeItem(at: file)
    }
    func latest(where compatible: (Value) -> Bool, retiringWhere retired: (Value) -> Bool = { _ in false }) throws -> Value? {
        guard FileManager.default.fileExists(atPath: directory.path) else { return nil }
        let files = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        var candidate: Envelope?
        var unreadable = 0
        for file in files where file.pathExtension == "json" {
            do {
                let value = try JSONDecoder().decode(Envelope.self, from: Data(contentsOf: file))
                guard value.version == 1, value.owner == owner, value.project == project,
                      file.deletingPathExtension().lastPathComponent == value.id.uuidString else {
                    throw TrainingQuotaLedger.Failure.unreadable
                }
                if retired(value.value) {
                    do { try FileManager.default.removeItem(at: file) }
                    catch { PracticeRecoveryDiagnostics.record(error, stage: "checkpoint.retire") }
                    continue
                }
                if compatible(value.value), candidate.map({ value.updatedAt > $0.updatedAt }) ?? true {
                    candidate = value
                }
            } catch {
                unreadable += 1
                if unreadable <= 5 { PracticeRecoveryDiagnostics.record(error,stage:"checkpoint.restoreRow") }
            }
        }
        if let candidate {
            return candidate.value
        }
        // A whole unreadable checkpoint set is still a real recovery failure.
        // Never replace it with a fresh session merely because parsing failed.
        if unreadable > 0 { throw TrainingQuotaLedger.Failure.unreadable }
        return nil
    }
}

struct SavedTrainingAnswer: Codable {
    let id: UUID
    let owner: String
    let date: Date
    let actual, answer, errorMM: Double
    let pocket, quiz: String
    let metadata: String?
    let sessionID: UUID?
    var trainingMetadata: SceneTrainingMetadata? {
        metadata?.data(using: .utf8).flatMap { try? JSONDecoder().decode(SceneTrainingMetadata.self, from: $0) }
    }
    var question: AngleQuestion? {
        guard let m = trainingMetadata, m.cue.count == 2, m.target.count == 2,
              AngleCalculator.pockets.indices.contains(m.pocketIndex) else { return nil }
        return .init(targetBall: .init(x: m.target[0], y: m.target[1]), cueBall: .init(x: m.cue[0], y: m.cue[1]),
            pocket: AngleCalculator.pockets[m.pocketIndex], actualAngle: m.angle,
            pocketType: m.pocketIndex < 4 ? .corner : .side, pocketIndex: m.pocketIndex)
    }
    @MainActor init(_ result: AngleTestResult) {
        id = result.id; owner = result.ownerKey; date = result.date
        actual = result.actualAngle; answer = result.userAngle; errorMM = result.errorMM
        pocket = result.pocketType; quiz = result.quizType; metadata = result.trainingMetadataJSON; sessionID = result.sessionId
    }
    @MainActor var result: AngleTestResult {
        let result = AngleTestResult(actualAngle: actual, userAngle: answer, pocketType: pocket,
            quizType: quiz, errorMM: errorMM, sessionId: sessionID, ownerKey: owner)
        result.id = id; result.date = date; result.trainingMetadataJSON = metadata
        return result
    }
}

struct AimPracticeCheckpoint: Codable {
    var isRetrying: Bool
    var showingResult: Bool
    var score: SceneAimScore?
}

struct SceneTrainingCheckpoint: Codable {
    var run: SceneTrainingRun
    var presentation: TrainingPresentation
    var targetNumber: Int
    var input = ""
    var inputPhase: String?
    var hintVisible: Bool?
    var aimPractice: AimPracticeCheckpoint?
    var direction: TrainingBankPoint?
    var finished = false
    var lastAnswer: SavedTrainingAnswer?
    var pending: [SavedTrainingAnswer] = []
    var answers: [SavedTrainingAnswer] = []
}

@MainActor
final class SceneTrainingPersistence {
    let owner: String
    private let store: TrainingCheckpointStore<SceneTrainingCheckpoint>
    private(set) var current: SceneTrainingCheckpoint?
    init(project: TrainingProject, owner: String, root: URL? = nil, resume: Bool = true) throws {
        self.owner = owner; store = .init(project: project, owner: owner, root: root)
        current = resume ? try store.latest(where: { !$0.finished || !$0.pending.isEmpty },
                                            retiringWhere: { $0.finished && $0.pending.isEmpty }) : nil
    }
    func save(run: SceneTrainingRun, presentation: TrainingPresentation, targetNumber: Int,
              input: String = "", direction: TrainingBankPoint? = nil, finished: Bool = false,
              inputPhase: String? = nil, hintVisible: Bool? = nil,
              aimPractice: AimPracticeCheckpoint? = nil, accepting answer: SavedTrainingAnswer? = nil) throws {
        guard owner == CurrentOwnerContext.shared.ownerKey else { throw TrainingQuotaLedger.Failure.unreadable }
        let previous = current?.run.id == run.id ? current : nil
        var next = SceneTrainingCheckpoint(run: run, presentation: presentation, targetNumber: targetNumber,
            input: input, direction: direction, finished: finished,
            lastAnswer: previous?.lastAnswer, pending: previous?.pending ?? [], answers: previous?.answers ?? [])
        next.aimPractice = aimPractice ?? (previous?.run.current?.id == run.current?.id ? previous?.aimPractice : nil)
        next.inputPhase = inputPhase ?? previous?.inputPhase
        next.hintVisible = hintVisible ?? previous?.hintVisible
        if let answer, !next.answers.contains(where: { $0.id == answer.id }) {
            next.lastAnswer = answer; next.answers.append(answer); next.pending.append(answer)
        }
        try persist(next)
        // An explicit replacement in this controller no longer restores the old
        // run. Retire it only after the replacement is durable and every answer
        // from the old run was acknowledged. Other controllers' files stay intact.
        if let replaced = current, replaced.run.id != next.run.id, replaced.pending.isEmpty {
            do { try store.remove(id: replaced.run.id) }
            catch { PracticeRecoveryDiagnostics.record(error, stage: "checkpoint.replace") }
        }
        current = next
    }
    func acknowledge(_ id: UUID) throws {
        guard var next = current else { return }
        next.pending.removeAll { $0.id == id }
        try persist(next); current = next
    }
    private func persist(_ next: SceneTrainingCheckpoint) throws {
        if next.finished && next.pending.isEmpty { try store.remove(id: next.run.id) }
        else { try store.save(next, id: next.run.id) }
    }
}
