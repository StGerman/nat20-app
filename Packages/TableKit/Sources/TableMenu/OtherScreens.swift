#if os(macOS)
    import AppKit
    import Launcher
    import SwiftUI
    import TableUI

    /// When it goes wrong (design §3.7): what happened, the log's last lines, what can be pressed next.
    struct FailedScreen: View {
        let model: MenuModel
        let failure: LauncherFailure

        var body: some View {
            Heading(text: heading)
            Told(text: failure.words)
            if !failure.log.isEmpty { LogCard(lines: failure.log) }
            if waits { SmallPrint(text: "Kept: the new build waits until that server stops.") }
            if !failure.log.isEmpty {
                ActionLine(title: "Copy the log", systemImage: "doc.on.doc") { model.copy(failure.log.joined(separator: "\n")) }
                ActionLine(title: "Show the whole log", systemImage: "doc.text", action: model.showLog)
            }
            ActionLine(title: "Back", systemImage: "chevron.left", action: model.backToList)
        }

        private var heading: String {
            switch failure {
            case .build: "The build failed"
            case .serverDidNotStart, .unreachable, .serverWillNotStop: "The table did not start"
            case .cancelled: "Cancelled"
            case .outsideServer, .otherTables: "A server is already running"
            default: "The table was not opened"
            }
        }

        private var waits: Bool {
            switch failure {
            case .outsideServer, .otherTables: true
            default: false
            }
        }
    }

    /// The first run (design §3.7): no checkout at the folder, or no `cargo`.
    struct FirstRunScreen: View {
        let model: MenuModel

        var body: some View {
            Heading(text: "Where is the table?")
            if let found = model.preflight {
                fact("The nat20-table checkout", found.checkout)
                fact("cargo, to build it", found.cargo)
            }
            FolderLine(model: model, title: "Choose another folder")
        }

        private func fact(_ what: String, _ found: Bool) -> some View {
            HStack {
                Text(what)
                Spacer()
                Text(found ? "Found" : "Not found").foregroundStyle(found ? Theme.ink2 : Theme.harm)
            }
        }
    }

    /// Picks the checkout's folder.
    struct FolderLine: View {
        let model: MenuModel
        let title: String

        var body: some View {
            ActionLine(title: title, systemImage: "folder") {
                let panel = NSOpenPanel()
                panel.canChooseDirectories = true
                panel.canChooseFiles = false
                panel.message = "The nat20-table checkout the table is built from."
                NSApplication.shared.activate()
                if panel.runModal() == .OK, let folder = panel.url { model.moveCheckout(to: folder) }
            }
        }
    }

    /// Settings (design §3.8): the table, this Mac, Claude, about.
    struct SettingsScreen: View {
        @Bindable var model: MenuModel
        @State private var login = LoginItem.on
        @State private var loginRefusal: String?
        @State private var server: Admin.ServerFile?

        var body: some View {
            Heading(text: "Settings")
            group("The table") {
                SmallPrint(text: model.folder)
                FolderLine(model: model, title: "Choose the checkout")
                if let refusal = model.checkoutRefusal { SmallPrint(text: refusal) }
                ActionLine(title: "The server's log", systemImage: "doc.text", action: model.showLog)
                ActionLine(title: "Runs", systemImage: "folder") { model.openRuns() }
            }
            group("This Mac") {
                Toggle("Open at login", isOn: $login).onChange(of: login) { _, on in loginRefusal = LoginItem.set(on) }
                if let loginRefusal { SmallPrint(text: loginRefusal) }
            }
            group("Claude") {
                Toggle("Tools for Claude", isOn: $model.toolsOn)
                if let refusal = model.toolsRefusal { SmallPrint(text: refusal) }
                if let command = model.setupCommand {
                    ActionLine(title: "Copy the setup command", systemImage: "terminal") { model.copy(command) }
                }
            }
            group("About") {
                SmallPrint(text: "Fine Print Table \(MenuApp.version) (\(MenuApp.commit))")
                SmallPrint(text: server.map { "The server: 127.0.0.1:\($0.port), process \($0.pid)" } ?? "No table server runs.")
                ActionLine(title: "Quit, and stop the table", systemImage: "power", action: model.quit)
            }
            ActionLine(title: "Done", systemImage: "chevron.left") { model.showsSettings = false }
                .task { server = await model.launcher.server }
        }

        private func group(_ title: String, @ViewBuilder content: () -> some View) -> some View {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.caption.weight(.semibold)).foregroundStyle(Theme.ink3)
                content()
            }
        }
    }

    extension MenuModel {
        /// `runs/` in the checkout, in Finder.
        func openRuns() {
            Task {
                let runs = await launcher.checkoutFolder.appendingPathComponent("runs")
                NSWorkspace.shared.open(runs)
            }
        }
    }

    /// The app's own version and commit, stamped into its Info.plist at build.
    public enum MenuApp {
        public static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }
        public static var commit: String { Bundle.main.object(forInfoDictionaryKey: "FinePrintCommit") as? String ?? "none" }
    }
#endif
