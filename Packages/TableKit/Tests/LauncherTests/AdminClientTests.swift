import Foundation
import Testing

@testable import Launcher

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// A table server's `/admin` that answers every request from `respond`, and remembers what it was asked.
final class StubAdmin: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var asked: [URLRequest] = []
    nonisolated(unsafe) static var respond: (URLRequest) -> (Int, String) = { _ in (404, "") }

    override static func canInit(with request: URLRequest) -> Bool { true }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.asked.append(request)
        let (status, body) = Self.respond(request)
        guard let url = request.url,
            let response = HTTPURLResponse(
                url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "application/json"])
        else { return }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

@Suite(.serialized) struct AdminClientTests {
    private func client() -> AdminClient {
        StubAdmin.asked = []
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubAdmin.self]
        return AdminClient(server: Admin.ServerFile(pid: 1, port: 4100, token: "admin-token"), configuration: config)
    }

    @Test func everyCallCarriesTheAdminToken() async throws {
        let admin = client()
        StubAdmin.respond = { _ in (200, #"{"adventures":[{"id":"the_silent_mill","title":"The Silent Mill","hero":"bren"}]}"#) }
        let list = try await admin.adventures()
        #expect(list.adventures == [Admin.AdventureInfo(hero: "bren", id: "the_silent_mill", title: "The Silent Mill")])
        let asked = try #require(StubAdmin.asked.first)
        #expect(asked.url?.absoluteString == "http://127.0.0.1:4100/admin/adventures")
        #expect(asked.value(forHTTPHeaderField: "Authorization") == "Bearer admin-token")
    }

    @Test func aRefusalComesBackInTheServersWords() async throws {
        let admin = client()
        StubAdmin.respond = { _ in (404, #"{"code":"not_found","message":"No table t9."}"#) }
        await #expect(throws: AdminFailure.refused(Admin.AdminError(code: .notFound, message: "No table t9."))) {
            try await admin.table("t9")
        }
    }

    @Test func aFaceIsBytesOrNothing() async throws {
        let admin = client()
        StubAdmin.respond = { request in
            request.url?.path == "/admin/heroes/bren/face" ? (200, "JPEG") : (404, #"{"code":"not_found","message":"No face."}"#)
        }
        #expect(try await admin.face("bren") == Data("JPEG".utf8))
        #expect(try await admin.face("korney") == nil)
    }

    @Test func aDoodleIsBytesOrNothingAlsoFromAnOlderServer() async throws {
        let admin = client()
        StubAdmin.respond = { request in request.url?.path == "/admin/heroes/bren/doodle" ? (200, "WEBP") : (404, "") }
        #expect(try await admin.doodle("bren") == Data("WEBP".utf8))
        #expect(try await admin.doodle("korney") == nil)
    }

    @Test func anAnswerThisBuildCannotReadIsSaidSo() async throws {
        let admin = client()
        StubAdmin.respond = { _ in (200, "{}") }
        await #expect(throws: AdminFailure.unreadable(status: 200)) { try await admin.heroes() }
    }
}

/// The small pieces: lines out of bytes, and the words of a failure.
struct LauncherPartsTests {
    @Test func linesAreSplitWhereverTheBytesBreak() {
        let lines = Locked<[String]>([])
        let splitter = LineSplitter { line in lines.write { $0.append(line) } }
        splitter.take(Data("Compi".utf8))
        splitter.take(Data("ling a\nFinished\nwarn".utf8))
        splitter.finish()
        #expect(lines.read { $0 } == ["Compiling a", "Finished", "warn"])
    }

    @Test func anOutsideServerNamesItsTablesInPlay() {
        let mill = Admin.TableInfo(id: "t1", kind: .adventure, seated: true, state: .playing, title: "The Silent Mill")
        let book = Admin.TableInfo(id: "t2", kind: .arrivals, seated: false, state: .waiting, title: "The arrivals book")
        #expect(
            LauncherFailure.outsideServer(tables: [mill, book]).words
                == "A server started outside the menu holds 2 tables, 1 in play: The Silent Mill. Stop it and start the new build?")
        #expect(
            LauncherFailure.outsideServer(tables: [book]).words
                == "A server started outside the menu holds 1 table. Stop it and start the new build?")
    }

    @Test func switchToMainShowsOnlyOnACleanOtherBranch() {
        #expect(CheckoutState(branch: "table/x", commit: "a", clean: true, behind: 0).canSwitch)
        #expect(!CheckoutState(branch: "table/x", commit: "a", clean: false, behind: 0).canSwitch)
        #expect(!CheckoutState(branch: "main", commit: "a", clean: true, behind: 3).canSwitch)
    }
}
