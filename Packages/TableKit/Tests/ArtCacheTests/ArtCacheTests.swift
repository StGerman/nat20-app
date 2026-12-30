import Foundation
import Synchronization
import Testing

@testable import ArtCache

/// A table that answers every request from `respond`, and remembers what it was asked.
final class StubTable: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var asked: [URLRequest] = []
    nonisolated(unsafe) static var respond: (URLRequest) -> (Int, Data) = { _ in (404, Data()) }

    override static func canInit(with request: URLRequest) -> Bool { true }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.asked.append(request)
        let (status, body) = Self.respond(request)
        let headers = ["Content-Type": "image/png", "ETag": "\"1\""]
        guard let url = request.url,
            let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)
        else { return }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

/// A one-pixel PNG.
private let pixel =
    Data(
        base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==") ?? Data()

@Suite(.serialized) struct ArtCacheTests {
    private func cache(refusalHeld: Duration = .seconds(5)) -> ArtCache {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubTable.self]
        return ArtCache(
            token: "seat-token", address: { URL(string: "http://mac.local:4000/art/\($0)") }, configuration: config,
            refusalHeld: refusalHeld)
    }

    @Test func theTokenRidesInAHeaderNotTheAddress() async throws {
        StubTable.asked = []
        StubTable.respond = { _ in (200, pixel) }
        let image = try await cache().image("portraits/bren.jpg", pixels: 64)
        #expect(image.width == 1)
        let request = try #require(StubTable.asked.first)
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer seat-token")
        #expect(request.url?.absoluteString == "http://mac.local:4000/art/portraits/bren.jpg")
    }

    /// A server that is there and does not know the table refuses; one that knows it only lacks the picture.
    @Test func aTableIsForgottenOnlyWhenItsServerSaysSo() async {
        for (status, word) in [(401, ArtCache.Word.forgotten), (404, .known), (200, .known)] {
            StubTable.respond = { _ in (status, pixel) }
            #expect(await cache().word() == word)
        }
        let away = ArtCache(token: "seat-token", address: { _ in nil })
        #expect(await away.word() == .none)
    }

    /// A table off the home network: the copy kept is asked about by its tag, and nothing goes out over HTTP.
    @Test func aCarriedPictureIsKeptByItsTag() async throws {
        StubTable.asked = []
        let tags = Mutex<[String?]>([])
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubTable.self]
        config.urlCache = URLCache(memoryCapacity: 1 << 20, diskCapacity: 0)
        let cache = ArtCache(
            token: "seat-token", address: { URL(string: "http://mac.local:4000/art/\($0)") },
            carry: { path, etag in
                tags.withLock { $0.append(etag) }
                guard path == "plates/mill/s1.jpg" else { return .init(status: 404, etag: nil, data: Data()) }
                return etag == nil ? .init(status: 200, etag: "\"1\"", data: pixel) : .init(status: 304, etag: etag, data: Data())
            }, configuration: config)
        #expect(try await cache.data("plates/mill/s1.jpg") == pixel)
        #expect(try await cache.data("plates/mill/s1.jpg") == pixel)
        #expect(tags.withLock { $0 } == [nil, "\"1\""])
        await #expect(throws: ArtCache.Failure.missing(status: 404)) { try await cache.data("plates/mill/x.jpg") }
        #expect(StubTable.asked.isEmpty)
    }

    @Test func aPictureTheTableRefusesIsMissing() async {
        StubTable.respond = { _ in (404, Data()) }
        await #expect(throws: ArtCache.Failure.missing(status: 404)) { try await cache().data("plates/mill/x.jpg") }
    }

    @Test func bytesThatAreNoPictureAreUnreadable() async {
        StubTable.respond = { _ in (200, Data("not a picture".utf8)) }
        await #expect(throws: ArtCache.Failure.unreadable) { try await cache().image("plates/mill/x.jpg", pixels: 10) }
    }

    @Test func aPictureIsLoadedOnceAndARefusalIsNotAskedAgain() async throws {
        StubTable.asked = []
        StubTable.respond = { $0.url?.path.hasSuffix("bren.jpg") == true ? (200, pixel) : (404, Data()) }
        let art = cache()
        async let one = art.image("portraits/bren.jpg", pixels: 64)
        async let two = art.image("portraits/bren.jpg", pixels: 64)
        _ = try await (one, two)
        _ = try await art.image("portraits/bren.jpg", pixels: 64)
        _ = try? await art.image("portraits/goblin.jpg", pixels: 64)
        _ = try? await art.image("portraits/goblin.jpg", pixels: 64)
        #expect(StubTable.asked.count == 2)
    }

    /// The table names a face once its data has shown it: a refusal at the first frame is not for good.
    @Test func aRefusedPictureIsAskedForAgainLater() async throws {
        StubTable.asked = []
        nonisolated(unsafe) var named = false
        StubTable.respond = { _ in named ? (200, pixel) : (404, Data()) }
        let art = cache(refusalHeld: .zero)
        _ = try? await art.image("portraits/bren.jpg", pixels: 64)
        named = true
        let image = try await art.image("portraits/bren.jpg", pixels: 64)
        #expect(image.width == 1)
        #expect(StubTable.asked.count == 2)
    }
}
