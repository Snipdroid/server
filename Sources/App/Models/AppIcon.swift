import Fluent
import FluentDTOMacro
import Vapor

import struct Foundation.Date
import struct Foundation.UUID

@FluentDTO(includeRelations: .none)
final class AppIcon: Model, Content, @unchecked Sendable {
    static let schema = "app_icons"

    @ID(key: .id)
    var id: UUID?

    @Parent(key: "app_info_id")
    var appInfo: AppInfo

    @Field(key: "object_key")
    var objectKey: String

    @OptionalField(key: "content_type")
    var contentType: String?

    @OptionalField(key: "file_size")
    var fileSize: Int?

    @Timestamp(key: "created_at", on: .create)
    var createdAt: Date?

    @Timestamp(key: "updated_at", on: .update)
    var updatedAt: Date?

    init() {}

    init(
        id: UUID? = nil,
        appInfoId: UUID,
        objectKey: String,
        contentType: String? = nil,
        fileSize: Int? = nil
    ) {
        self.id = id
        self.$appInfo.id = appInfoId
        self.objectKey = objectKey
        self.contentType = contentType
        self.fileSize = fileSize
    }
}

extension AppIconDTO: Content {}

struct CreateAppIcon: AsyncMigration {
    func prepare(on database: Database) async throws {
        try await database.schema(AppIcon.schema)
            .id()
            .field("app_info_id", .uuid, .required, .references(AppInfo.schema, "id", onDelete: .cascade))
            .field("object_key", .string, .required)
            .field("content_type", .string)
            .field("file_size", .int)
            .field("created_at", .datetime)
            .field("updated_at", .datetime)
            .unique(on: "app_info_id")
            .create()
    }

    func revert(on database: Database) async throws {
        try await database.schema(AppIcon.schema).delete()
    }
}
