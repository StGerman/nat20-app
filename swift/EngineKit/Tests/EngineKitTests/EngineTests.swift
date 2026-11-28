import Foundation
import XCTest
@testable import EngineKit

final class EngineTests: XCTestCase {
    private func json(_ line: String?) throws -> [String: Any] {
        let line = try XCTUnwrap(line, "the engine gave no line")
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any])
    }

    func testHelloCarriesTheSchemaHash() throws {
        let engine = try XCTUnwrap(Engine())
        let answer = try json(engine.send(#"{"v":1,"id":"h-1","viewer":"dm","cmd":"hello"}"#))
        XCTAssertEqual(answer["ok"] as? Bool, true)
        let result = try XCTUnwrap(answer["result"] as? [String: Any])
        XCTAssertEqual((result["schema_sha256"] as? String)?.count, 64)
    }

    func testAWrongVersionGetsItsErrorLine() throws {
        let engine = try XCTUnwrap(Engine())
        let answer = try json(engine.send(#"{"v":2,"id":"c-2","viewer":"dm","cmd":"hello"}"#))
        XCTAssertEqual(answer["ok"] as? Bool, false)
        XCTAssertEqual((answer["error"] as? [String: Any])?["code"] as? String, "unsupported_version")
    }

    func testASeededSessionStarts() throws {
        let engine = try XCTUnwrap(Engine())
        let answer = try json(engine.send(#"{"v":1,"id":"d-1","viewer":"dm","cmd":"new_session","seed":1}"#))
        XCTAssertEqual(answer["ok"] as? Bool, true)
        XCTAssertEqual((answer["result"] as? [String: Any])?["session_id"] as? String, "s1")
    }
}
