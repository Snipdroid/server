import SwiftOpenAPI
import Vapor

@OpenAPIDescriptable
struct AppIconQueryRequest: Content {
    let packageName: String
}

@OpenAPIDescriptable
struct AppIconUploadURLRequest: Content {
    let appInfoId: UUID
    let contentType: String
    let contentLength: Int
}

@OpenAPIDescriptable
struct AppIconGenerateUploadURLResponse: Content {
    let uploadURL: URL
    let objectKey: String
    let requiredHeaders: [String: String]
}

@OpenAPIDescriptable
struct AppIconConfirmUploadRequest: Content {
    let appInfoId: UUID
    let objectKey: String
}

@OpenAPIDescriptable
struct AppIconConfirmUploadResponse: Content {
    let icon: AppIconDTO
    let iconURL: URL
}
