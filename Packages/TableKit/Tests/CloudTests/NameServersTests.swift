import Foundation
import Synchronization
import Testing

@testable import Cloud

/// The public name server in the test: it answers with a status, or nothing comes.
final class FakeNameServer: URLProtocol, @unchecked Sendable {
    static let status = Mutex<Int?>(nil)

    override static func canInit(with request: URLRequest) -> Bool { true }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let status = Self.status.withLock({ $0 }), let url = request.url,
            let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: nil)
        else {
            client?.urlProtocol(self, didFailWithError: URLError(.timedOut))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

/// A network whose own name server is silent about our hosts must not keep the app from them, and one that closes the
/// public name server must not either.
@Suite(.serialized) struct NameServersTests {
    /// What the app was turned to, in order: `true` is the public one.
    private final class Turns: Sendable {
        let taken = Mutex<[Bool]>([])
    }

    private func turns(whenThePublicOneSays status: Int?) async -> [Bool] {
        FakeNameServer.status.withLock { $0 = status }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FakeNameServer.self]
        let turns = Turns()
        await NameServers(configuration: configuration) { on in turns.taken.withLock { $0.append(on) } }.choose()
        return turns.taken.withLock { $0 }
    }

    @Test func theAppStaysWithThePublicOneThatAnswers() async {
        #expect(await turns(whenThePublicOneSays: 200) == [true])
    }

    @Test(arguments: [nil, 403]) func theAppGoesBackToTheNetworksOwnWhereThePublicOneIsClosed(status: Int?) async {
        #expect(await turns(whenThePublicOneSays: status) == [true, false])
    }
}
