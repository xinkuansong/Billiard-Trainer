import Foundation
import SwiftData

enum ModelContainerFactory {

    /// 当前（V7）模型集。历史形态见 `QiuJiSchemaV1`–`QiuJiSchemaV5`。
    static let allModels: [any PersistentModel.Type] = QiuJiSchemaV7.models

    static let currentSchema = Schema(versionedSchema: QiuJiSchemaV7.self)

    static func makeContainer() -> ModelContainer {
        #if DEBUG && targetEnvironment(simulator)
        let process = ProcessInfo.processInfo
        let seedV4 = process.arguments.contains("-languagePilot.seedV4Template")
        if seedV4 || process.arguments.contains("-languagePilot.requireV4Store") {
            guard let run = process.environment["CUEPHYS_LANGUAGE_TEST_STORE"],
                  let id = UUID(uuidString: run), run == id.uuidString,
                  process.arguments.contains("-firstRun.fixture=" + run),
                  UserDefaults.standard.string(forKey: DeviceGuestIdentity.defaultsKey) == run else {
                preconditionFailure("Expected isolated V4 UI test store and guest")
            }
            do {
                let root = FileManager.default.temporaryDirectory
                    .appendingPathComponent("cue-language-v4-" + run, isDirectory: true)
                let url = root.appendingPathComponent("legacy.store")
                if seedV4 {
                    // Exclusive creation. A repeated seed must never replace an existing database.
                    precondition(!FileManager.default.fileExists(atPath: root.path), "V4 seed already exists")
                    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
                    try seedLegacyTemplate(at: url, id: id)
                } else if !FileManager.default.fileExists(atPath: url.path) {
                    preconditionFailure("Missing migrated V4 UI test store")
                }
                let migrated = try makeContainer(at: url)
                // Also reject duplicate items hidden by the home screen's day or owner filter.
                let context = ModelContext(migrated)
                let items = try context.fetch(FetchDescriptor<TodayScheduleItem>())
                guard items.count == 1, let item = items.first, item.sourceId == run,
                      item.migrationKey != nil, item.schedule?.ownerKey == OwnerKey.guest(run) else {
                    preconditionFailure("Expected one migrated V4 template for the test guest")
                }
                return migrated
            } catch { preconditionFailure("V4 UI test store init failed: \(error)") }
        }
        // Keep a UI test's store across relaunches without reading a developer's sessions.
        if let run = ProcessInfo.processInfo.environment["CUEPHYS_LANGUAGE_TEST_STORE"] {
            guard let id = UUID(uuidString: run) else { preconditionFailure("Invalid UI test store ID") }
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("cue-language-\(id.uuidString).store")
            do { return try makeContainer(at: url) }
            catch { preconditionFailure("UI test store init failed: \(error)") }
        }
        #endif
        let config = ModelConfiguration(schema: currentSchema, isStoredInMemoryOnly: false)
        do {
            let doseJournal = try CustomPlanDoseMigration.prepare(at: config.url)
            let container = try ModelContainer(
                for: currentSchema,
                migrationPlan: QiuJiMigrationPlan.self,
                configurations: config
            )
            try doseJournal?.finish(in: container, at: config.url)
            try OwnerV4Migration.normalizeUnassigned(
                in: container,
                guestOwnerKey: DeviceGuestIdentity.ownerKey()
            )
            try V54DataMigration.normalize(in: container)
            configureReadModel(container)
            return container
        } catch {
            fatalError("SwiftData ModelContainer init failed: \(error)")
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    // Same unsorted V4 input as CuePlanTextTests. Only the production migration creates today's item.
    private static func seedLegacyTemplate(at url: URL, id: UUID) throws {
        let schema = Schema(versionedSchema: QiuJiSchemaV4.self)
        let old = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
        let context = ModelContext(old)
        let owner = OwnerKey.guest(id.uuidString)
        let template = QiuJiSchemaV4.CustomPlan(
            name: "定杆停点 · 我的小课 Slow ②", sessionsPerWeek: 4, ownerKey: owner)
        template.id = id
        let first = QiuJiSchemaV4.CustomPlanDrill(
            drillId: "drill_c010", drillNameZh: "定杆停点", roundsPerFormation: 2, order: 0)
        let second = QiuJiSchemaV4.CustomPlanDrill(
            drillId: "drill_c001", drillNameZh: "旧版直线 / A", roundsPerFormation: 3, order: 1)
        context.insert(template)
        context.insert(first)
        context.insert(second)
        template.drills = [second, first]
        context.insert(QiuJiSchemaV4.UserActivePlan(planId: id.uuidString, isCustom: true, ownerKey: owner))
        try context.save()
    }
    #endif

    // Used in SwiftUI Previews and XCTests
    static func makeInMemoryContainer() -> ModelContainer {
        let config = ModelConfiguration(schema: currentSchema, isStoredInMemoryOnly: true)
        do {
            let container = try ModelContainer(
                for: currentSchema,
                migrationPlan: QiuJiMigrationPlan.self,
                configurations: config
            )
            try OwnerV4Migration.normalizeUnassigned(
                in: container,
                guestOwnerKey: DeviceGuestIdentity.ownerKey()
            )
            try V54DataMigration.normalize(in: container)
            configureReadModel(container)
            return container
        } catch {
            fatalError("SwiftData in-memory ModelContainer init failed: \(error)")
        }
    }

    /// 指定 store 文件打开当前版本容器（走迁移计划）。迁移测试用此入口打开旧库。
    static func makeContainer(at url: URL) throws -> ModelContainer {
        let doseJournal = try CustomPlanDoseMigration.prepare(at: url)
        let config = ModelConfiguration(schema: currentSchema, url: url)
        let container = try ModelContainer(
            for: currentSchema,
            migrationPlan: QiuJiMigrationPlan.self,
            configurations: config
        )
        try doseJournal?.finish(in: container, at: url)
        try OwnerV4Migration.normalizeUnassigned(
            in: container,
            guestOwnerKey: DeviceGuestIdentity.ownerKey()
        )
        try V54DataMigration.normalize(in: container)
        configureReadModel(container)
        return container
    }

    private static func configureReadModel(_ container: ModelContainer) {
        precondition(container.schema.entities.contains { $0.name == "TrainingReadRecord" })
    }
}
