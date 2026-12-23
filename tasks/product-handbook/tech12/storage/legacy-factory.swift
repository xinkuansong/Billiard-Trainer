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
