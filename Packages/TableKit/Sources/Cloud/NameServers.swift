import Foundation
import Network

/// Who tells the app the address of a host (nat20-table CON-102). A network's own name server can be silent about our
/// hosts while the hosts themselves answer: on 2027-01-02 a mobile network's was, for every `fly.dev` name. So the app
/// asks a public one, over HTTPS, and the network's own only where the public one is out of reach. This holds for every
/// lookup of the process, the phone library's too. A name server the player set for the whole phone still comes first.
public struct NameServers: Sendable {
    private let session: URLSession
    /// Turns the app to the public one, or back to the network's own.
    private let askPublic: @Sendable (Bool) -> Void

    /// For tests; the app calls `start()`.
    init(configuration: URLSessionConfiguration = .ephemeral, askPublic: @escaping @Sendable (Bool) -> Void = Self.askPublic) {
        configuration.timeoutIntervalForRequest = 5
        session = URLSession(configuration: configuration)
        self.askPublic = askPublic
    }

    /// Asks the public one from now on, and chooses anew on each network the phone joins.
    public static func start() {
        askPublic(true)
        Task {
            let servers = NameServers()
            for await path in NWPathMonitor() where path.status == .satisfied { await servers.choose() }
        }
    }

    func choose() async {
        askPublic(true)
        if await !publicAnswers() { askPublic(false) }
    }

    /// Asked by number, so this needs no name server itself.
    private func publicAnswers() async -> Bool {
        guard let url = URL(string: "https://1.1.1.1/dns-query?name=nat20-lobby.fly.dev") else { return false }
        var request = URLRequest(url: url)
        request.setValue("application/dns-json", forHTTPHeaderField: "accept")
        let answer = try? await session.data(for: request)
        return (answer?.1 as? HTTPURLResponse)?.statusCode == 200
    }

    private static func askPublic(_ on: Bool) {
        let addresses: [NWEndpoint] = [
            .hostPort(host: "1.1.1.1", port: 443), .hostPort(host: "2606:4700:4700::1111", port: 443),
        ]
        guard let url = URL(string: "https://cloudflare-dns.com/dns-query") else { return }
        NWParameters.PrivacyContext.default.requireEncryptedNameResolution(
            on, fallbackResolver: on ? .https(url, serverAddresses: addresses) : nil)
    }
}
