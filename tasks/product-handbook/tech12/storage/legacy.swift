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

    /// 必须在打开当前容器前调用；V2 有 ZSETS 而 V3 已重命名为 ZROUNDSPERFORMATION。
    static func storeNeedsNormalization(at storeURL: URL) -> Bool {
        guard FileManager.default.fileExists(atPath: storeURL.path) else { return false }
        var database: OpaquePointer?
        guard sqlite3_open_v2(storeURL.path, &database, SQLITE_OPEN_READONLY, nil) == SQLITE_OK else {
            sqlite3_close(database)
            return false
        }
        defer { sqlite3_close(database) }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database, "PRAGMA table_info(ZCUSTOMPLANDRILL)", -1, &statement, nil) == SQLITE_OK else {
            return false
        }
        defer { sqlite3_finalize(statement) }
        var columns: Set<String> = []
        while sqlite3_step(statement) == SQLITE_ROW {
            if let rawName = sqlite3_column_text(statement, 1) {
                columns.insert(String(cString: rawName).uppercased())
            }
        }
        return columns.contains("ZSETS") && !columns.contains("ZROUNDSPERFORMATION")
    }

    static func normalizeMigratedVolume(in container: ModelContainer) throws {
        let context = ModelContext(container)
        let migratedDrills = try context.fetch(FetchDescriptor<CustomPlanDrill>())
        for drill in migratedDrills {
            let formationCount = legacyFormationCount(forDrillId: drill.drillId)
            drill.roundsPerFormation = max(1, drill.roundsPerFormation / formationCount)
        }
        try context.saveTrainingChanges()
    }
}
