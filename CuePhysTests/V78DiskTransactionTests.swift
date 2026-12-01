import XCTest
import SwiftData
@testable import CuePhys

/// Run the identical commit/concurrency assertions against real SQLite stores.
/// Persist test stores for evidence; the managed simulator owns their lifecycle.
@MainActor private func v78DiskContainer() throws -> ModelContainer {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("v78-disk-" + UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let schema = Schema(versionedSchema: QiuJiSchemaV7.self)
    let url = folder.appendingPathComponent("training.store")
    print("V78_DISK_STORE", url.path)
    return try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
}

@MainActor final class V78DiskCommitTests: TrainingReadCommitTests {
    override func makeTestContainer() throws -> ModelContainer { try v78DiskContainer() }
}

@MainActor final class V78DiskReadStoreTests: TrainingReadStoreTests {
    override func makeTestContainer() throws -> ModelContainer { try v78DiskContainer() }
}

@MainActor final class V78DiskPagedRestoreTests: V78PagedRestoreTests {
    override func makeTestContainer() throws -> ModelContainer { try v78DiskContainer() }
}

@MainActor final class V78DiskReadAvailabilityTests: V78ReadAvailabilityTests {
    override func makeTestContainer() throws -> ModelContainer { try v78DiskContainer() }
}

@MainActor final class V78DiskTrainingCompletionTests: V54TrainingTransactionTests {
    override func makeTestContainer() throws -> ModelContainer { try v78DiskContainer() }
}

@MainActor final class V78DiskTrainingUtilitiesTests: TrainingUtilitiesTests {
    override func makeTestContainer() throws -> ModelContainer { try v78DiskContainer() }
}
