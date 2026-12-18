import Foundation

/// The nat20-table checkout the table is built from, as the small print says it (design §3.2, §4).
public struct CheckoutState: Equatable, Sendable, Codable {
    /// The branch, `main` when all is as usual; `HEAD` when no branch is checked out.
    public var branch: String
    /// The commit, short.
    public var commit: String
    /// Whether nothing is uncommitted.
    public var clean: Bool
    /// How many commits `origin/main` has that this checkout has not.
    public var behind: Int

    public init(branch: String, commit: String, clean: Bool, behind: Int) {
        self.branch = branch
        self.commit = commit
        self.clean = clean
        self.behind = behind
    }

    /// Whether "Switch to main" may show: on another branch, with nothing uncommitted.
    public var canSwitch: Bool { branch != "main" && clean }
}

/// `git` on the checkout, through the [`Shell`].
struct Git: Sendable {
    let shell: any Shell
    let folder: URL

    /// `git fetch origin main`; false when GitHub cannot be reached.
    func fetch() async -> Bool {
        (try? await shell.run(["git", "fetch", "--quiet", "origin", "main"], in: folder) { _ in }) == 0
    }

    func state() async throws -> CheckoutState {
        let branch = try await one(["git", "rev-parse", "--abbrev-ref", "HEAD"])
        let commit = try await one(["git", "rev-parse", "--short", "HEAD"])
        let changes = try await all(["git", "status", "--porcelain"])
        let behind = Int((try? await one(["git", "rev-list", "--count", "HEAD..origin/main"])) ?? "") ?? 0
        return CheckoutState(branch: branch, commit: commit, clean: changes.isEmpty, behind: behind)
    }

    /// Fast-forwards a clean `main` to `origin/main` (rule 1); anything else is built as it stands.
    func fastForward(_ state: CheckoutState) async {
        guard state.branch == "main", state.clean, state.behind > 0 else { return }
        _ = try? await shell.run(["git", "merge", "--ff-only", "--quiet", "origin/main"], in: folder) { _ in }
    }

    /// `git switch main`, then the fast-forward; only on a clean checkout.
    func switchToMain() async throws {
        let now = try await state()
        guard now.canSwitch else { return }
        _ = try await shell.run(["git", "switch", "--quiet", "main"], in: folder) { _ in }
        await fastForward(try await state())
    }

    private func all(_ argv: [String]) async throws -> [String] {
        let lines = Locked<[String]>([])
        let status = try await shell.run(argv, in: folder) { line in lines.write { $0.append(line) } }
        guard status == 0 else { throw LauncherFailure.git(argv.dropFirst().joined(separator: " ")) }
        return lines.read { $0 }.filter { !$0.isEmpty }
    }

    private func one(_ argv: [String]) async throws -> String {
        try await all(argv).first?.trimmingCharacters(in: .whitespaces) ?? ""
    }
}
