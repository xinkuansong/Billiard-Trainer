import SwiftData

/// V6's eleven model definitions remain unchanged; only a derived entity is added.
enum QiuJiSchemaV7: VersionedSchema {
    static var versionIdentifier = Schema.Version(7, 0, 0)
    static var models: [any PersistentModel.Type] {
        QiuJiSchemaV6.models + [TrainingReadRecord.self]
    }
}
