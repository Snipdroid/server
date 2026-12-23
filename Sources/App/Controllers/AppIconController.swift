import Fluent
import SotoS3
import Vapor
import VaporToOpenAPI

struct AppIconController: RouteCollection {
    private static let maxIconSize = 512 * 1024
    private static let allowedContentTypes: [String: (mediaType: HTTPMediaType, ext: String)] = [
        HTTPMediaType.png.serialize(): (.png, "png"),
        HTTPMediaType.webp.serialize(): (.webp, "webp"),
        HTTPMediaType.jpeg.serialize(): (.jpeg, "jpg"),
    ]

    func boot(routes: RoutesBuilder) throws {
        let appIcon = routes.grouped("app-icon")

        appIcon
            .get(use: listByPackage)
            .openAPI(
                summary: "List app icons by package name",
                query: .type(AppIconQueryRequest.self),
                response: .type([AppIconDTO].self)
            )

        let protected = appIcon.grouped(
            IconPackVersionAuthenticator(),
            IconPackVersion.guardMiddleware()
        )

        protected
            .post("upload-url", use: generateUploadURL)
            .openAPI(
                summary: "Generate icon upload URL",
                body: .type(AppIconUploadURLRequest.self),
                response: .type(AppIconGenerateUploadURLResponse.self)
            )

        protected
            .post("confirm", use: confirmUpload)
            .openAPI(
                summary: "Confirm icon upload",
                body: .type(AppIconConfirmUploadRequest.self),
                response: .type(AppIconConfirmUploadResponse.self)
            )
    }

    @Sendable
    func listByPackage(req: Request) async throws -> [AppIconDTO] {
        let query = try req.query.decode(AppIconQueryRequest.self)

        return try await AppIcon.query(on: req.db)
            .join(AppInfo.self, on: \AppIcon.$appInfo.$id == \AppInfo.$id)
            .filter(AppInfo.self, \.$packageName == query.packageName)
            .all()
            .map { $0.toDTO() }
    }

    @Sendable
    func generateUploadURL(req: Request) async throws -> AppIconGenerateUploadURLResponse {
        let input = try req.content.decode(AppIconUploadURLRequest.self)

        guard let matched = Self.allowedContentTypes[input.contentType.lowercased()] else {
            throw Abort(.badRequest, reason: "Unsupported contentType")
        }
        guard (1...Self.maxIconSize).contains(input.contentLength) else {
            throw Abort(.badRequest, reason: "Invalid contentLength")
        }
        guard let appInfo = try await AppInfo.find(input.appInfoId, on: req.db) else {
            throw Abort(.notFound)
        }

        let objectKey =
            "icons/\(appInfo.packageName)/\(input.appInfoId.uuidString.lowercased())/\(UUID().uuidString.lowercased()).\(matched.ext)"
        let uploadURL = try s3URL(
            base: req.aws.s3.endpoint, path: "/\(req.aws.s3Bucket)/\(objectKey)")

        var signHeaders = HTTPHeaders()
        signHeaders.contentType = matched.mediaType
        signHeaders.replaceOrAdd(name: .contentLength, value: String(input.contentLength))
        signHeaders.cacheControl = .init(
            isPublic: true,
            immutable: true,
            maxAge: 31_536_000
        )

        let requiredHeaders = Dictionary(
            uniqueKeysWithValues: signHeaders.map { ($0.name, $0.value) })

        let signedURL = try await req.aws.s3.signURL(
            url: uploadURL,
            httpMethod: .PUT,
            headers: signHeaders,
            expires: .minutes(5)
        )

        return .init(uploadURL: signedURL, objectKey: objectKey, requiredHeaders: requiredHeaders)
    }

    @Sendable
    func confirmUpload(req: Request) async throws -> AppIconConfirmUploadResponse {
        let input = try req.content.decode(AppIconConfirmUploadRequest.self)

        guard let appInfo = try await AppInfo.find(input.appInfoId, on: req.db) else {
            throw Abort(.notFound)
        }

        let expectedPrefix =
            "icons/\(appInfo.packageName)/\(input.appInfoId.uuidString.lowercased())/"
        guard input.objectKey.hasPrefix(expectedPrefix) else {
            throw Abort(.badRequest, reason: "Invalid objectKey")
        }

        let head = try await req.aws.s3.headObject(
            .init(bucket: req.aws.s3Bucket, key: input.objectKey)
        )

        let icon =
            try await AppIcon.query(on: req.db)
            .filter(\.$appInfo.$id == input.appInfoId)
            .first()
            ?? AppIcon(appInfoId: input.appInfoId, objectKey: input.objectKey)

        let oldObjectKey = icon.objectKey != input.objectKey ? icon.objectKey : nil

        icon.objectKey = input.objectKey
        icon.contentType = head.contentType
        icon.fileSize = head.contentLength.map(Int.init)
        try await icon.save(on: req.db)

        if let oldObjectKey {
            do {
                _ = try await req.aws.s3.deleteObject(
                    .init(bucket: req.aws.s3Bucket, key: oldObjectKey),
                    logger: req.logger
                )
            } catch {
                req.logger.warning(
                    "Failed to delete old icon object '\(oldObjectKey)': \(error)"
                )
            }
        }

        let publicBase = req.aws.s3PublicEndpoint ?? req.aws.s3.endpoint
        let iconURL = try s3URL(base: publicBase, path: "/\(input.objectKey)")

        return .init(icon: icon.toDTO(), iconURL: iconURL)
    }

    private func s3URL(base: String, path: String) throws -> URL {
        guard var components = URLComponents(string: base) else {
            throw InternalError.invalidUrl(URLComponents.self, base)
        }
        components.path = path
        guard let url = components.url else {
            throw InternalError.invalidUrl(URLComponents.self)
        }
        return url
    }
}
