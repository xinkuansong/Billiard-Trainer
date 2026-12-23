import Foundation
import SwiftData
import SQLite3
import OSLog
/// V3 = 自定义计划改存强度系数后的历史快照（v31 W0，ADR-v31-01）。
/// 嵌套类型禁止再改；V4 起顶层实体增加 ownerKey。
enum QiuJiSchemaV3: VersionedSchema {

    static var versionIdentifier = Schema.Version(3, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            TrainingSession.self,
            DrillEntry.self,
            DrillSet.self,
            AngleTestResult.self,
            UserActivePlan.self,
            DrillFavorite.self,
            SyncPendingItem.self,
            CustomPlan.self,
            CustomPlanDrill.self
        ]
    }

    @Model
    final class TrainingSession {
        var id: UUID
        var date: Date
        var ballType: String
        var totalDurationMinutes: Int
        var note: String
        var planId: String?
        var kind: String = "drill"
        @Relationship(deleteRule: .cascade, inverse: \DrillEntry.session)
        var drillEntries: [DrillEntry]

        init(ballType: String = "chinese8", kind: String = "drill") {
            id = UUID()
            date = Date()
            self.ballType = ballType
            totalDurationMinutes = 0
            note = ""
            self.kind = kind
            drillEntries = []
        }
    }

    @Model
    final class DrillEntry {
        var id: UUID
        var drillId: String
        var drillNameZh: String
        var orderIndex: Int = 0
        var note: String = ""
        var criteriaText: String = ""
        @Relationship(deleteRule: .cascade, inverse: \DrillSet.entry)
        var sets: [DrillSet]
        var session: TrainingSession?

        init(drillId: String, drillNameZh: String) {
            id = UUID()
            self.drillId = drillId
            self.drillNameZh = drillNameZh
            sets = []
        }
    }

    @Model
    final class DrillSet {
        var id: UUID
        var setNumber: Int
        var targetBalls: Int
        var madeBalls: Int
        var formationToken: String?
        var formationName: String?
        var unitLabel: String = "球"
        var passMade: Int = 0
        var passTotal: Int = 0
        var durationSeconds: Int?
        var entry: DrillEntry?

        init(setNumber: Int, targetBalls: Int, madeBalls: Int = 0) {
            id = UUID()
            self.setNumber = setNumber
            self.targetBalls = targetBalls
            self.madeBalls = madeBalls
        }
    }

    @Model
    final class AngleTestResult {
        var id: UUID
        var date: Date
        var actualAngle: Double
        var userAngle: Double
        var pocketType: String
        var quizType: String = "table2D"
        var errorMM: Double = 0
        var sessionId: UUID?

        init(actualAngle: Double, userAngle: Double, pocketType: String) {
            id = UUID()
            date = Date()
            self.actualAngle = actualAngle
            self.userAngle = userAngle
            self.pocketType = pocketType
        }
    }

    @Model
    final class UserActivePlan {
        var id: UUID
        var planId: String
        var isCustom: Bool
        var startDate: Date
        var currentWeek: Int
        var currentDay: Int

        init(planId: String, isCustom: Bool = false) {
            id = UUID()
            self.planId = planId
            self.isCustom = isCustom
            startDate = Date()
            currentWeek = 1
            currentDay = 1
        }
    }

    @Model
    final class DrillFavorite {
        var drillId: String
        var addedAt: Date

        init(drillId: String) {
            self.drillId = drillId
            addedAt = Date()
        }
    }

    @Model
    final class SyncPendingItem {
        var id: UUID
        var entityType: String
        var entityId: UUID
        var operation: String
        var createdAt: Date

        init(entityType: String, entityId: UUID, operation: String) {
            id = UUID()
            self.entityType = entityType
            self.entityId = entityId
            self.operation = operation
            createdAt = Date()
        }
    }

    @Model
    final class CustomPlan {
        var id: UUID
        var name: String
        var sessionsPerWeek: Int
        var createdAt: Date
        @Relationship(deleteRule: .cascade) var drills: [CustomPlanDrill]

        init(name: String, sessionsPerWeek: Int) {
            id = UUID()
            self.name = name
            self.sessionsPerWeek = sessionsPerWeek
            createdAt = Date()
            drills = []
        }
    }

    @Model
    final class CustomPlanDrill {
        var id: UUID
        var drillId: String
        var drillNameZh: String
        @Attribute(originalName: "sets")
        var roundsPerFormation: Int = 1
        var order: Int

        init(drillId: String, drillNameZh: String, roundsPerFormation: Int, order: Int) {
            id = UUID()
            self.drillId = drillId
            self.drillNameZh = drillNameZh
            self.roundsPerFormation = roundsPerFormation
            self.order = order
        }
    }
}

enum QiuJiMigrationPlan: SchemaMigrationPlan {

    static var schemas: [any VersionedSchema.Type] {
        [QiuJiSchemaV1.self, QiuJiSchemaV2.self, QiuJiSchemaV3.self,
         QiuJiSchemaV4.self, QiuJiSchemaV5.self, QiuJiSchemaV6.self, QiuJiSchemaV7.self]
    }

    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: QiuJiSchemaV1.self, toVersion: QiuJiSchemaV2.self),
            .lightweight(fromVersion: QiuJiSchemaV2.self, toVersion: QiuJiSchemaV3.self),
            .lightweight(fromVersion: QiuJiSchemaV3.self, toVersion: QiuJiSchemaV4.self),
            .lightweight(fromVersion: QiuJiSchemaV4.self, toVersion: QiuJiSchemaV5.self),
            .lightweight(fromVersion: QiuJiSchemaV5.self, toVersion: QiuJiSchemaV6.self),
            .lightweight(fromVersion: QiuJiSchemaV6.self, toVersion: QiuJiSchemaV7.self)
        ]
    }
}

/// V2 → V3 的值折算（ADR-v31-01）。
///
/// 不能只靠轻量迁移完成值折算：`roundsPerFormation` 要由旧 `sets` 与该 drill 的
/// 历史球形数算出。V3 的 `roundsPerFormation` 先通过轻量迁移中的
/// `@Attribute(originalName: "sets")` 继承旧值。iOS 17 的 custom migration 回调中
/// 目标对象写入不会可靠落盘，因此 `ModelContainerFactory` 在开库前原子记录旧值，
/// 开库后据此折算。中断重试以同一库、原始标识和旧值为准。规则见契约 §6.6：
/// `rounds = max(1, sets / 球形数)`，
/// 无球形声明按 1 球形算（即 rounds = sets）。
enum CustomPlanDoseMigration {

    /// V2 → V3 发布时的球形数快照。迁移必须能在 App Bundle 尚不可访问的 iOS 17
    /// migration process 中完成，也不能随以后动作上下架或球形调整而改变历史折算。
    /// 只列多球形动作；其余（含未知/已退役但当时为单球形的动作）均按 1。
    private static let multipleFormationCounts: [String: Int] = [
        "drill_c003": 2, "drill_c004": 2, "drill_c006": 2,
        "drill_c013": 2, "drill_c022": 2, "drill_c024": 2,
        "drill_c025": 2, "drill_c026": 3, "drill_c042": 2,
        "drill_c053": 2, "drill_c056": 3, "drill_c057": 3,
        "drill_c058": 2, "drill_c069": 2, "drill_c071": 2,
        "drill_c073": 2, "drill_c074": 2, "drill_c075": 3,
        "drill_c076": 2
    ]

    static func legacyFormationCount(forDrillId id: String) -> Int {
        multipleFormationCounts[id] ?? 1
    }

    enum MigrationError: Error {
        case unreadableStore(Int32), invalidLegacyRow
    }

    /// An invalid recovery file cannot be used to infer a dose. Preserve the
    /// evidence separately, without writing any values or retrying it on every launch.
    private static func quarantine(_ pending: URL) throws {
        let unresolved = pending.appendingPathExtension("unresolved-\(UUID().uuidString)")
        try FileManager.default.moveItem(at: pending, to: unresolved)
        Logger(subsystem: "com.youbilliards.cuephys", category: "Migration")
            .error("Inconsistent legacy dose journal retained for review. No amounts changed.")
    }

    struct Journal: Codable {
        struct Source: Codable {
            let drillID: String
            let sets: Int

            var rounds: Int {
                max(1, sets / CustomPlanDoseMigration.legacyFormationCount(forDrillId: drillID))
            }
        }

        let storeID: String
        let rows: [String: Source]

        /// The rename and the value conversion are separate transactions. A retry must
        /// use the original sets, never divide the current value a second time.
        func finish(in container: ModelContainer, at url: URL) throws {
            let pending = url.appendingPathExtension("dose-v3-pending")
            let context = ModelContext(container)
            context.autosaveEnabled = false
            let drills = try context.fetch(FetchDescriptor<CustomPlanDrill>())
            var unmatched = rows
            var updates: [(CustomPlanDrill, Int)] = []
            var hasConvertedRows = false
            for drill in drills {
                let key = drill.id.uuidString.replacingOccurrences(of: "-", with: "")
                guard let source = unmatched.removeValue(forKey: key), source.drillID == drill.drillId,
                      drill.roundsPerFormation == source.sets || drill.roundsPerFormation == source.rounds
                else { return try CustomPlanDoseMigration.quarantine(pending) }
                if drill.roundsPerFormation != source.rounds {
                    updates.append((drill, source.rounds))
                } else if source.sets != source.rounds {
                    hasConvertedRows = true
                }
            }
            // A single save converts the entire store. Mixed values can indicate later edits.
            guard unmatched.isEmpty, updates.isEmpty || !hasConvertedRows else {
                return try CustomPlanDoseMigration.quarantine(pending)
            }
            for (drill, rounds) in updates { drill.roundsPerFormation = rounds }
            if context.hasChanges { try context.saveTrainingChanges() }
            try FileManager.default.removeItem(at: pending)
        }
    }

    /// Before opening SwiftData, capture only old row identifiers and amounts.
    /// An existing V3+ store without a matching journal is never inferred to need conversion.
    static func prepare(at storeURL: URL) throws -> Journal? {
        let files = FileManager.default
        guard files.fileExists(atPath: storeURL.path) else { return nil }
        let pending = storeURL.appendingPathExtension("dose-v3-pending")
        var database: OpaquePointer?
        defer { sqlite3_close(database) }
        let result = sqlite3_open_v2(storeURL.path, &database, SQLITE_OPEN_READONLY, nil)
        guard result == SQLITE_OK else { throw MigrationError.unreadableStore(result) }
        // Tolerate a brief store lock, but keep the startup wait bounded to one second.
        sqlite3_busy_timeout(database, 1_000)

        func read(_ sql: String, _ row: (OpaquePointer) throws -> Void) throws {
            var handle: OpaquePointer?
            guard sqlite3_prepare_v2(database, sql, -1, &handle, nil) == SQLITE_OK, let handle
            else { throw MigrationError.unreadableStore(sqlite3_errcode(database)) }
            defer { sqlite3_finalize(handle) }
            while true {
                switch sqlite3_step(handle) {
                case SQLITE_DONE: return
                case SQLITE_ROW: try row(handle)
                default: throw MigrationError.unreadableStore(sqlite3_errcode(database))
                }
            }
        }
        var columns = Set<String>()
        try read("PRAGMA table_info(ZCUSTOMPLANDRILL)") { statement in
            if let name = sqlite3_column_text(statement, 1) {
                columns.insert(String(cString: name).uppercased())
            }
        }
        let legacy = columns.contains("ZSETS") && !columns.contains("ZROUNDSPERFORMATION")
        guard legacy || (columns.contains("ZROUNDSPERFORMATION") && files.fileExists(atPath: pending.path))
        else { return nil }

        var identifier: String?
        try read("SELECT Z_UUID FROM Z_METADATA") { statement in
            guard identifier == nil, let value = sqlite3_column_text(statement, 0)
            else { throw MigrationError.invalidLegacyRow }
            identifier = String(cString: value)
        }
        guard let identifier, !identifier.isEmpty else { throw MigrationError.invalidLegacyRow }
        if !legacy {
            let data = try Data(contentsOf: pending)
            do {
                let journal = try JSONDecoder().decode(Journal.self, from: data)
                return journal.storeID == identifier ? journal : nil
            } catch is DecodingError {
                try quarantine(pending)
                return nil
            }
        }

        var rows: [String: Journal.Source] = [:]
        try read("SELECT hex(ZID), ZDRILLID, ZSETS FROM ZCUSTOMPLANDRILL") { statement in
            guard let id = sqlite3_column_text(statement, 0), let drillID = sqlite3_column_text(statement, 1),
                  sqlite3_column_type(statement, 2) == SQLITE_INTEGER else { throw MigrationError.invalidLegacyRow }
            let key = String(cString: id)
            guard key.count == 32, rows[key] == nil else { throw MigrationError.invalidLegacyRow }
            rows[key] = .init(drillID: String(cString: drillID), sets: Int(sqlite3_column_int64(statement, 2)))
        }
        let journal = Journal(storeID: identifier, rows: rows)
        try JSONEncoder().encode(journal).write(to: pending, options: .atomic)
        return journal
    }
}
