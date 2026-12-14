import Foundation
import SwiftData

enum ModelContainerFactory {

    /// 当前（V7）模型集。历史形态见 `QiuJiSchemaV1`–`QiuJiSchemaV5`。
    static let allModels: [any PersistentModel.Type] = QiuJiSchemaV7.models

    static let currentSchema = Schema(versionedSchema: QiuJiSchemaV7.self)

    static func makeContainer() -> ModelContainer {
        #if DEBUG && targetEnvironment(simulator)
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
            let needsDoseNormalization = CustomPlanDoseMigration.storeNeedsNormalization(at: config.url)
            let container = try ModelContainer(
                for: currentSchema,
                migrationPlan: QiuJiMigrationPlan.self,
                configurations: config
            )
            if needsDoseNormalization {
                try CustomPlanDoseMigration.normalizeMigratedVolume(in: container)
            }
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
        let needsDoseNormalization = CustomPlanDoseMigration.storeNeedsNormalization(at: url)
        let config = ModelConfiguration(schema: currentSchema, url: url)
        let container = try ModelContainer(
            for: currentSchema,
            migrationPlan: QiuJiMigrationPlan.self,
            configurations: config
        )
        if needsDoseNormalization {
            try CustomPlanDoseMigration.normalizeMigratedVolume(in: container)
        }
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
