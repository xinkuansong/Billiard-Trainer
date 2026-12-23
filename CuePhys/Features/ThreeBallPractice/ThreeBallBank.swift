import Foundation
import CryptoKit

final class ThreeBallBank {
    enum Failure: LocalizedError {
        case unavailable, invalid, missingPocket
        var errorDescription: String? {
            switch self {
            case .unavailable: "当前条件下没有三球球形，请调整训练条件。"
            case .invalid: "三球题库或记录校验失败，请保留记录并重试。"
            case .missingPocket: "请先选择下一颗球的目标袋口。"
            }
        }
    }
    struct Row: Decodable {
        let id: String
        let board: TwoBallSourceBoard
        let second, third: [Double]
    }
    struct Manifest: Decodable {
        struct Shard: Decodable { let file, sha256: String; let count: Int }
        let version, count: Int
        let source: String
        let shards: [Shard]
    }
    // The sidecar only maps grid IDs to original ordinals. Filters, board
    // reconstruction and the saved-session fingerprint still use the live sources.
    private struct Index: Decodable {
        struct Group: Decodable {
            let id: String
            let target: [Double]
            let pocket: Int
            let rows: [Int]
        }
        let version: Int
        let manifestSHA256: String
        let groups: [Group]
    }
    private struct FilterKey: Hashable {
        let angle: SceneTrainingConfiguration.AngleRange
        let cue, object: SceneTrainingConfiguration.Distance
        let corner: Bool
        let rails: Set<SceneTrainingConfiguration.RailDistance>
    }
    struct Pool {
        let representative: TrainingBankBoard
        var ordinals: [Int]
    }

    private static let loadLock = NSLock()
    private static let cacheLock = NSLock()
    private static var cached: ThreeBallBank?
    private static var generation: UInt = 0
    static var loadedCount: Int { cacheLock.withLock { cached?.manifest.count ?? 0 } }
    static let appearancePolicy = "same-group-two-distinct-black8-v2"
    let fingerprint: String
    private let root: URL
    private let manifest: Manifest
    private let grid: TrainingGridBank
    let pools: [Pool]

    static func purge() {
        // Never wait for I/O on the main thread or publish an in-flight
        // construction after memory pressure. Existing draws keep a local lease.
        cacheLock.withLock { generation &+= 1; cached = nil }
    }

    static func prewarm() async {
        guard !Task.isCancelled, loadedCount == 0,
              !ProcessInfo.processInfo.isLowPowerModeEnabled,
              ProcessInfo.processInfo.thermalState.rawValue < ProcessInfo.ThermalState.serious.rawValue else { return }
        let task = Task.detached(priority: .userInitiated) {
            try Task.checkCancellation()
            _ = try load()
        }
        do {
            try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
        } catch is CancellationError {
            return
        } catch {
            // A failed warmup never becomes an empty bank. Start retries and
            // reports the original preparation error through the settings UI.
            PracticeRecoveryDiagnostics.record(error, stage: "threeBall.prewarm")
        }
    }

    static func load() throws -> ThreeBallBank {
        let (existing, ticket) = cacheLock.withLock { (cached, generation) }
        if let existing { return existing }
        loadLock.lock()
        defer { loadLock.unlock() }
        try Task.checkCancellation()
        if let existing = cacheLock.withLock({ cached }) { return existing }
        let value = try ThreeBallBank()
        try Task.checkCancellation()
        cacheLock.withLock { if generation == ticket { cached = value } }
        return value
    }

    private static func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    static func currentFingerprint() throws -> String {
        guard let root = Bundle.main.resourceURL?.appendingPathComponent("ThreeBallBank") else { throw Failure.unavailable }
        return digest(try Data(contentsOf: root.appendingPathComponent("manifest.json"))) + ":" + appearancePolicy
    }

    private init() throws {
        guard let root = Bundle.main.resourceURL?.appendingPathComponent("ThreeBallBank") else { throw Failure.unavailable }
        self.root = root
        let data = try Data(contentsOf: root.appendingPathComponent("manifest.json"))
        manifest = try JSONDecoder().decode(Manifest.self, from: data)
        let hash = Self.digest(data)
        fingerprint = hash + ":" + Self.appearancePolicy
        guard manifest.version == 1, manifest.count > 0 else { throw Failure.invalid }
        // Keep the original whole-bank integrity check without inflating every shard.
        var total = 0
        for shard in manifest.shards {
            try Task.checkCancellation()
            guard shard.count > 0, shard.count <= manifest.count - total,
                  !shard.file.contains("/"), !shard.file.contains(".."),
                  Self.digest(try Data(contentsOf: root.appendingPathComponent(shard.file))) == shard.sha256
            else { throw Failure.invalid }
            total += shard.count
        }
        guard total == manifest.count else { throw Failure.invalid }
        let bytes = try Data(contentsOf: root.appendingPathComponent("selection-index.json.gz"))
        let index = try JSONDecoder().decode(Index.self, from: TwoBallBankStore.gunzip(bytes))
        guard index.version == 1, index.manifestSHA256 == hash else { throw Failure.invalid }
        grid = try TrainingBankStore.load()
        pools = try Self.makePools(index, grid: grid, count: total)
    }

    private static func makePools(_ index: Index, grid: TrainingGridBank, count: Int) throws -> [Pool] {
        typealias Rail = SceneTrainingConfiguration.RailDistance
        var railCache = [SIMD2<Float>: Set<Rail>]()
        var seen = Array(repeating: false, count: count)
        var groups = [FilterKey: Pool]()
        for group in index.groups {
            try Task.checkCancellation()
            guard let board = grid.board(id: group.id), group.pocket == board.pocketIndex,
                  group.target.count == 2, Float(group.target[0]) == board.target.x, Float(group.target[1]) == board.target.z,
                  let angle = SceneTrainingConfiguration.AngleRange.allCases.first(where: {
                      $0 != .mixed && $0.degrees.contains(Int((board.generationAngle ?? board.angle).rounded()))
                  }) else { throw Failure.invalid }
            // All boards of a grid target share the same physical rail clearance.
            let target = SIMD2(board.target.x, board.target.z)
            if railCache[target] == nil {
                railCache[target] = Set(Rail.allCases.filter {
                    SceneTrainingRailGeometry.matches(board.target.vector, selection: [$0])
                })
            }
            guard let rails = railCache[target], !group.rows.isEmpty else { throw Failure.invalid }
            let key = FilterKey(angle: angle, cue: board.cueBand, object: board.pocketBand,
                                corner: board.pocketIndex < 4, rails: rails)
            for ordinal in group.rows {
                guard seen.indices.contains(ordinal), !seen[ordinal] else { throw Failure.invalid }
                seen[ordinal] = true
            }
            groups[key, default: Pool(representative: board, ordinals: [])].ordinals.append(contentsOf: group.rows)
        }
        guard seen.allSatisfy({ $0 }) else { throw Failure.invalid }
        return groups.values.map { Pool(representative: $0.representative, ordinals: $0.ordinals.sorted()) }
    }

    private func read(_ shard: Manifest.Shard) throws -> [Row] {
        let compressed = try Data(contentsOf: root.appendingPathComponent(shard.file))
        let rows = try JSONDecoder().decode([Row].self, from: TwoBallBankStore.gunzip(compressed))
        guard rows.count == shard.count else { throw Failure.invalid }
        return rows
    }

    private func question(_ row: Row) throws -> ThreeBallQuestion {
        guard let classification = grid.board(id: row.board.id),
              [row.board.cue, row.board.object, row.board.aim, row.second, row.third].allSatisfy({ $0.count == 2 && $0.allSatisfy(\.isFinite) }),
              (0..<6).contains(row.board.pocket) else { throw Failure.invalid }
        func point(_ a: [Double]) -> TrainingBankPoint { .init(.init(Float(a[0]), 0, Float(a[1]))) }
        let board = TrainingBankBoard(gridID: row.board.id, seed: classification.seed,
            cue: point(row.board.cue).vector, target: point(row.board.object).vector, aim: point(row.board.aim).vector,
            pocket: row.board.pocket, angle: classification.angle, side: classification.side,
            cueBand: classification.cueBand, pocketBand: classification.pocketBand,
            combinationID: classification.combinationID ?? "", qualification: "three-ball-static-v1",
            generationAngle: classification.generationAngle ?? classification.angle)
        return .init(id: UUID(), contentID: row.id, board: board, second: point(row.second), third: point(row.third))
    }

    func draw(_ configuration: SceneTrainingConfiguration, excluding: Set<String>) throws -> ThreeBallQuestion {
        var matches = pools.filter { $0.representative.matches(configuration) }
        while !matches.isEmpty {
            try Task.checkCancellation()
            let ordinal = try Self.pick(matches)
            var start = 0
            guard let shard = manifest.shards.first(where: { shard in
                if ordinal < start + shard.count { return true }
                start += shard.count
                return false
            }) else { throw Failure.invalid }
            let rows = try read(shard)
            let selected = rows[ordinal - start]
            if !excluding.contains(selected.id) {
                let result = try question(selected)
                guard result.board.matches(configuration) else { throw Failure.invalid }
                return result
            }
            // An excluded hit removes only excluded ordinals in that shard.
            // Each retry is uniform over the remaining rows, and a fully
            // exhausted inventory terminates after at most one read per shard.
            let blocked = Set(rows.indices.filter { excluding.contains(rows[$0].id) }.map { start + $0 })
            for i in matches.indices { matches[i].ordinals.removeAll(where: blocked.contains) }
            matches.removeAll { $0.ordinals.isEmpty }
        }
        throw Failure.unavailable
    }

    private static func pick(_ matches: [Pool]) throws -> Int {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-threeBall.fixedSeed"),
           let first = matches.compactMap({ $0.ordinals.first }).min() { return first }
        #endif
        var rank = Int.random(in: 0..<matches.reduce(0) { $0 + $1.ordinals.count })
        for pool in matches {
            if rank < pool.ordinals.count { return pool.ordinals[rank] }
            rank -= pool.ordinals.count
        }
        throw Failure.invalid
    }

    // For offline verification only. The app never calls this path during a draw.
    func auditQuestions(limit: Int = .max) throws -> [ThreeBallQuestion] {
        var values: [ThreeBallQuestion] = []
        for shard in manifest.shards where values.count < limit {
            values += try read(shard).prefix(limit - values.count).map(question)
        }
        return values
    }
}
