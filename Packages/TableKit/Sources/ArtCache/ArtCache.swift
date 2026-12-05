import Foundation
import ImageIO

/// The table's pictures (picture-book system design §7): `GET /art/<path>` with the seat token in an
/// `Authorization` header, never in the address, so an address is the same across runs and caches.
/// Its own `URLCache` keeps what came, and the table's `ETag` lets an old copy be asked about rather
/// than fetched again. Decoded pictures stay in memory and one load per picture runs at a time however
/// many views ask. A picture the table refused (404) is not asked for again for a few seconds only: the
/// table names a face once its data has shown it, so a refusal at the first frame can turn into the
/// picture a moment later.
public final class ArtCache: Sendable {
    public enum Failure: Error, Equatable {
        /// No such picture for this seat, or no answer: the view falls back to its words (spec E2).
        case missing(status: Int)
        case unreadable
    }

    private let session: URLSession
    private let token: String
    private let address: @Sendable (String) -> URL?
    private let memory: Memory

    /// `address` makes a picture's URL from its path (`TableLink.artURL`); `configuration` is for tests.
    /// `refusalHeld` is how long a refused picture is not asked for again.
    public init(
        token: String, address: @escaping @Sendable (String) -> URL?, configuration: URLSessionConfiguration? = nil,
        refusalHeld: Duration = .seconds(5)
    ) {
        memory = Memory(refusalHeld: refusalHeld)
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
        try await memory.image(path, pixels: pixels) {
            let data = try await self.data(path)
            return try await Task.detached(priority: .userInitiated) { try Self.downsample(data, pixels: pixels) }.value
        }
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

/// The pictures decoded so far, the loads running, and the paths the table refused.
actor Memory {
    private var images: [String: CGImage] = [:]
    private var loading: [String: Task<CGImage, Error>] = [:]
    /// When each refused path may be asked for again.
    private var refused: [String: ContinuousClock.Instant] = [:]
    private let refusalHeld: Duration

    init(refusalHeld: Duration) {
        self.refusalHeld = refusalHeld
    }

    func image(_ path: String, pixels: Int, load: @escaping @Sendable () async throws -> CGImage) async throws -> CGImage {
        let key = "\(path)#\(pixels)"
        if let image = images[key] { return image }
        if let until = refused[path], ContinuousClock.now < until { throw ArtCache.Failure.missing(status: 404) }
        let task = loading[key] ?? Task { try await load() }
        loading[key] = task
        defer { loading[key] = nil }
        do {
            let image = try await task.value
            images[key] = image
            return image
        } catch ArtCache.Failure.missing(status: 404) {
            refused[path] = ContinuousClock.now + refusalHeld
            throw ArtCache.Failure.missing(status: 404)
        }
    }
}
