import Foundation
import Vapor

public struct AppIconDTO: Content, Equatable, Hashable, Sendable {
    public let id: UUID?
    public let objectKey: String
    public let url: String
    public let contentType: String?
    public let fileSize: Int?
    public let createdAt: Date?
    public let updatedAt: Date?

    public init(
        id: UUID?,
        objectKey: String,
        url: String,
        contentType: String?,
        fileSize: Int?,
        createdAt: Date?,
        updatedAt: Date?
    ) {
        self.id = id
        self.objectKey = objectKey
        self.url = url
        self.contentType = contentType
        self.fileSize = fileSize
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
