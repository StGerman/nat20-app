import Foundation
import Synchronization
import Testing

@testable import SignIn

/// The model list's server in the test: each request's token is recorded and answered by `answer`.
final class FakeModels: URLProtocol, @unchecked Sendable {
    struct Served {
        var answer: @Sendable (_ token: String) -> (Int, String) = { _ in (500, "{}") }
        var heard: [String] = []
    }

    static let served = Mutex(Served())

    override static func canInit(with request: URLRequest) -> Bool { request.url?.host == "models.test" }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let token = request.value(forHTTPHeaderField: "authorization") ?? ""
        let answer = Self.served.withLock { served in
            served.heard.append(token)
            return served.answer
        }
        let (status, json) = answer(token)
        let url = request.url ?? URL(fileURLWithPath: "/")
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: nil)
        if let response { client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed) }
        client?.urlProtocol(self, didLoad: Data(json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

/// Answers a list's requests in the test, and counts them.
private actor Server {
    var asked = 0
    var models: [ChatModel]?

    init(_ models: [ChatModel]?) { self.models = models }

    func offer(_ models: [ChatModel]?) { self.models = models }

    func answer() throws -> [ChatModel] {
        asked += 1
        guard let models else { throw ModelsClient.Failure.unavailable("offline") }
        return models
    }
}

private let sol = ChatModel(id: "gpt-6.2-sol", name: "GPT-6.2 Sol")
private let astra = ChatModel(id: "gpt-6.3-astra", name: "GPT-6.3 Astra")

private func file() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("models-\(UUID().uuidString).json")
}

@Suite struct ModelListTests {
    @Test func theListIsAskedForOnceADayAndKeptAcrossLaunches() async throws {
        let (file, clock, server) = (file(), Clock(), Server([sol]))
        defer { try? FileManager.default.removeItem(at: file) }
        let list = ModelList(file: file, now: { clock.now }, ask: { try await server.answer() })
        #expect(await list.kept.isEmpty)
        #expect(try await list.models() == [sol])
        await server.offer([sol, astra])
        clock.now += ModelList.day - 1
        let relaunched = ModelList(file: file, now: { clock.now }, ask: { try await server.answer() })
        #expect(try await relaunched.models() == [sol])
        #expect(await server.asked == 1)
        clock.now += 1
        #expect(try await relaunched.models() == [sol, astra])
        #expect(await server.asked == 2)
    }

    @Test func anOldListStaysToBeShownWhenANewOneDoesNotCome() async throws {
        let (file, clock, server) = (file(), Clock(), Server([sol]))
        defer { try? FileManager.default.removeItem(at: file) }
        let list = ModelList(file: file, now: { clock.now }, ask: { try await server.answer() })
        _ = try await list.models()
        await server.offer(nil)
        clock.now += ModelList.day
        await #expect(throws: ModelsClient.Failure.unavailable("offline")) { try await list.models() }
        #expect(await list.kept == [sol])
    }

    @Test func anotherAccountsListIsAskedForAnew() async throws {
        let (file, server) = (file(), Server([sol]))
        defer { try? FileManager.default.removeItem(at: file) }
        let list = ModelList(file: file, ask: { try await server.answer() })
        _ = try await list.models()
        await list.forget()
        #expect(await list.kept.isEmpty)
        await server.offer([astra])
        #expect(try await list.models() == [astra])
    }

    /// The first account's answer comes after the second signed in: nobody gets it, and it is not kept.
    @Test func aListAskedForByTheAccountBeforeReachesNobody() async throws {
        let file = file()
        defer { try? FileManager.default.removeItem(at: file) }
        let (asked, askedNow) = AsyncStream<Void>.makeStream()
        let (gate, open) = AsyncStream<Void>.makeStream()
        let server = Server([astra])
        let list = ModelList(file: file) {
            let models = try await server.answer()
            guard await server.asked == 1 else { return models }
            askedNow.yield()
            for await _ in gate { break }
            return [sol]
        }
        async let waiting = list.models()
        for await _ in asked { break }
        await list.forget()
        open.yield()
        #expect(try await waiting == [astra])
        #expect(await list.kept == [astra])
    }

    @Test func onlyModelsMeantToBeShownAndTheWireTakesAreListed() {
        let body = """
            {"models":[
              {"slug":"gpt-6.3-astra","display_name":"GPT-6.3 Astra","visibility":"list","priority":1},
              {"slug":"gpt-6.2-sol","visibility":"list"},
              {"slug":"internal","display_name":"Internal","visibility":"hide"},
              {"slug":"no word","display_name":"No word","visibility":"list"},
              {"display_name":"Nameless","visibility":"list"}]}
            """
        #expect(ModelsClient.shown(Data(body.utf8)) == [astra, ChatModel(id: "gpt-6.2-sol", name: "gpt-6.2-sol")])
        #expect(ModelsClient.shown(Data("[]".utf8)).isEmpty)
    }
}

/// The request itself, with the sign-in's token.
extension SessionTests {
    @Test func theModelsAreAskedForWithTheSignInAndATokenRefusedOnceIsRefreshed() async throws {
        let store = MemoryStore([.refresh: "R1", .clientId: "oaiapp_1"])
        let (first, second) = ("A1", "A2")
        FakeTokenEndpoint.answer = { _ in grant(FakeTokenEndpoint.heard.count == 1 ? first : second) }
        let offer = FakeModels.Served(answer: { token in
            let body = #"{"models":[{"slug":"gpt-6.2-sol","display_name":"GPT-6.2 Sol","visibility":"list"}]}"#
            return token == "Bearer \(second)" ? (200, body) : (401, "{}")
        })
        FakeModels.served.withLock { $0 = offer }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FakeModels.self]
        let client = ModelsClient(
            endpoint: SIWC.https("models.test", "/v1/models"), session: URLSession(configuration: configuration))
        #expect(try await client.models(for: session(store)) == [ChatModel(id: "gpt-6.2-sol", name: "GPT-6.2 Sol")])
        #expect(FakeModels.served.withLock { $0.heard } == ["Bearer A1", "Bearer A2"])
        FakeModels.served.withLock { $0.answer = { _ in (503, "") } }
        await #expect(throws: ModelsClient.Failure.unavailable("HTTP 503, 0 models")) { try await client.models(for: session(store)) }
    }
}
