import Foundation
import ImageIO

/// The table's pictures (picture-book system design §7): `GET /art/<path>` with the seat token in an
/// `Authorization` header, never in the address, so an address is the same across runs and caches.
/// Its own `URLCache` keeps what came, and the table's `ETag` lets an old copy be asked about rather
/// than fetched again. A load that failed is tried once more the next time a view asks, never in a loop.
public final class ArtCache: Sendable {
    public enum Failure: Error, Equatable {
        /// No such picture for this seat, or no answer: the view falls back to its words (spec E2).
        case missing(status: Int)
        case unreadable
    }

    private let session: URLSession
    private let token: String
    private let address: @Sendable (String) -> URL?

    /// `address` makes a picture's URL from its path (`TableLink.artURL`); `configuration` is for tests.
    public init(token: String, address: @escaping @Sendable (String) -> URL?, configuration: URLSessionConfiguration? = nil) {
        let config = configuration ?? .default
        if configuration == nil {
            config.urlCache = URLCache(memoryCapacity: 32 << 20, diskCapacity: 300 << 20, directory: Self.folder)
            config.requestCachePolicy = .useProtocolCachePolicy
        }
        session = URLSession(configuration: config)
        self.token = token
        self.address = address
    }

    /// The picture's bytes, from the cache when the table says they still hold.
    public func data(_ path: String) async throws -> Data {
        guard let url = address(path) else { throw Failure.missing(status: 0) }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200, !data.isEmpty else { throw Failure.missing(status: status) }
        return data
    }

    /// The picture decoded off the main thread and cut down to `pixels` on its long side: the plates
    /// are up to 8 MB on disk, and a phone draws them a screen wide.
    public func image(_ path: String, pixels: Int) async throws -> CGImage {
        let data = try await data(path)
        return try await Task.detached(priority: .userInitiated) { try Self.downsample(data, pixels: pixels) }.value
    }

    static func downsample(_ data: Data, pixels: Int) throws -> CGImage {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: max(pixels, 1),
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
            let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { throw Failure.unreadable }
        return image
    }

    private static var folder: URL? {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("art", isDirectory: true)
    }
}
