import Foundation
import Testing

@testable import TableLink

private let seat = "0123456789abcdef0123456789abcdef"
private let relay = "fedcba9876543210fedcba9876543210"

@Test func readsTheTablesLink() throws {
    let link = try #require(TableLink("fineprint://table?host=192.168.1.5&port=51234&token=\(seat)"))
    #expect(link == TableLink(host: "192.168.1.5", port: 51_234, seatToken: seat))
    #expect(link.relayURL == nil)
}

@Test func theSeatGetsTheSeatTokenOnly() throws {
    let link = try #require(TableLink(" fineprint://table?host=10.0.0.2&port=8080&token=\(seat)&relay=\(relay)\n"))
    #expect(link.seatURL.absoluteString == "ws://10.0.0.2:8080/?token=\(seat)")
    #expect(!link.seatURL.absoluteString.contains(relay))
    #expect(link.relayURL?.absoluteString == "ws://10.0.0.2:8080/relay?relay=\(relay)")
}

@Test func artHasNoTokenInItsAddress() throws {
    let link = TableLink(host: "stas-air.local", port: 4000, seatToken: seat)
    #expect(link.artURL("plates/mill/s1-green.jpg")?.absoluteString == "http://stas-air.local:4000/art/plates/mill/s1-green.jpg")
    #expect(link.artURL("../secret") == nil)
    #expect(link.artURL("portraits//x.jpg") == nil)
    #expect(link.name == "stas-air")
    #expect(TableLink(host: "10.0.0.2", port: 1, seatToken: seat).name == "10.0.0.2")
}

/// The QR code on the Mac holds the same link the table copies (spec L3): the scanner's text is read the same way.
@Test func aScannedCodeIsTheSameLink() throws {
    let text = "fineprint://table?host=stas-air.local&port=51234&token=\(seat)&relay=\(relay)"
    #expect(TableLink(text) == TableLink(host: "stas-air.local", port: 51_234, seatToken: seat, relayToken: relay))
    #expect(TableLink("https://example.com/\(seat)") == nil)
}

@Test func theLinkSurvivesBeingKept() throws {
    let link = TableLink(host: "mac.local", port: 4000, seatToken: seat, relayToken: relay)
    #expect(TableLink(link.text) == link)
}

/// The table's own link when phones reach it from any network (nat20-table `link.rs`): `via` and `pass` are escaped.
@Test func aLinkSaysHowToReachTheTableFromAway() throws {
    let peer = String(repeating: "ea4a6c63", count: 8)
    let home = "fineprint://table?host=192.168.1.5&port=51234&token=\(seat)&relay=\(relay)&table=t1"
    let link = try #require(TableLink("\(home)&peer=\(peer)&via=https%3A%2F%2Frelay.example%2F&pass=a%2Bb%26c"))
    #expect(link.away == .init(peer: peer, via: "https://relay.example/", pass: "a+b&c"))
    #expect(TableLink(link.text) == link)
    // Half a way is none, and the table is still there at home.
    for broken in ["&peer=\(peer)", "&peer=mac&via=https%3A%2F%2Frelay.example%2F&pass=x", "&peer=\(peer)&via=nowhere&pass=x"] {
        #expect(TableLink(home + broken) == TableLink(home))
    }
}

/// The Mac draws the short form and the phone reads it as the same link (nat20-table CON-102).
@Test func theCodeIsTheLinkInFewerLetters() throws {
    let peer = String(repeating: "ea4a6c63", count: 8)
    let pass = String(repeating: "0f1e2d3c", count: 6)
    func link(via: String = TableLink.ourRelay, pass: String = pass, table: String = "t1") -> TableLink {
        TableLink(
            host: "192.168.100.180", port: 61_299, seatToken: seat, relayToken: relay, table: table,
            away: .init(peer: peer, via: via, pass: pass))
    }
    let code = link().code
    #expect(code.hasPrefix("FINEPRINT://T/192.168.100.180:61299/T1/"))
    #expect(code.count <= 200, "61 squares at the code's error correction")
    #expect(code.allSatisfy { "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%*+-./:".contains($0) })
    #expect(TableLink(code) == link())
    #expect(TableLink(code.replacing("FINEPRINT", with: "fineprint")) == link())
    let home = TableLink(host: "mac.local", port: 4000, seatToken: seat, table: "t1")
    #expect(home.code.hasPrefix("FINEPRINT://T/MAC.LOCAL:4000/T1/"))
    #expect(TableLink(home.code) == home)
    // What the short letters can't say stays the long link.
    for long in [link(via: "https://relay.example/"), link(pass: "a+b&c"), TableLink(host: "10.0.0.2", port: 1, seatToken: seat)] {
        #expect(long.code == long.text)
    }
    #expect(TableLink(link(table: "t_1").code) == link(table: "t_1"))
}

@Test(arguments: ["", "T1", "10.0.0.2:80/T1/AEBAG", "10.0.0.2:80/T1/!/-", "10.0.0.2/T1/AEBAGBAFAYDQQCIK/-", "10.0.0.2:80/T1/AEBAG/-"])
func aBrokenCodeIsNoLink(_ rest: String) {
    #expect(TableLink("FINEPRINT://T/" + rest) == nil)
}

@Test(arguments: [
    "",
    "ws://192.168.1.5:51234/?token=\(seat)",
    "fineprint://other?host=1.2.3.4&port=1&token=\(seat)",
    "fineprint://table?host=1.2.3.4&port=0&token=\(seat)",
    "fineprint://table?host=1.2.3.4&port=70000&token=\(seat)",
    "fineprint://table?host=1.2.3.4&port=80",
    "fineprint://table?host=1.2.3.4&port=80&token=short",
    "fineprint://table?host=1.2.3.4&port=80&token=\(seat)zz",
    "fineprint://table?host=evil.com/x&port=80&token=\(seat)",
    "fineprint://table?port=80&token=\(seat)",
    "fineprint://table?host=..&port=80&token=\(seat)",
    "fineprint://table?host=-a-&port=80&token=\(seat)",
])
func refusesWhatIsNotATablesLink(_ text: String) {
    #expect(TableLink(text) == nil)
}

@Test func aBadRelayTokenIsDroppedNotTheLink() throws {
    let link = try #require(TableLink("fineprint://table?host=1.2.3.4&port=80&token=\(seat)&relay=nothex!"))
    #expect(link.relayToken == nil)
}

/// A server of many tables (nat20-table CON-49) names the table; each wire is under its path.
@Test func aTableIDPutsEveryWireUnderTheTable() throws {
    let link = try #require(TableLink("fineprint://table?host=10.0.0.2&port=8080&token=\(seat)&relay=\(relay)&table=t3"))
    #expect(link.table == "t3")
    #expect(link.seatURL.absoluteString == "ws://10.0.0.2:8080/table/t3/seat?token=\(seat)")
    #expect(link.relayURL?.absoluteString == "ws://10.0.0.2:8080/table/t3/relay?relay=\(relay)")
    #expect(link.artURL("portraits/x.jpg")?.absoluteString == "http://10.0.0.2:8080/table/t3/art/portraits/x.jpg")
    #expect(TableLink(link.text) == link)
}

@Test(arguments: ["", "T1", "t/1", "../t1", "t 1", String(repeating: "t", count: 33)])
func aBadTableIDRefusesTheLink(_ id: String) throws {
    var parts = try #require(URLComponents(string: "fineprint://table?host=1.2.3.4&port=80&token=\(seat)"))
    parts.queryItems?.append(URLQueryItem(name: "table", value: id))
    #expect(TableLink(parts.string ?? "") == nil)
}
