import Fluent

struct AddAppInfoPackageConstraints: AsyncMigration {
    func prepare(on database: Database) async throws {
        try await database.schema(AppInfo.schema)
            .unique(on: "package_name", "main_activity")
            .update()
    }

    func revert(on database: Database) async throws {
        try await database.schema(AppInfo.schema)
            .deleteUnique(on: "package_name", "main_activity")
            .update()
    }
}
