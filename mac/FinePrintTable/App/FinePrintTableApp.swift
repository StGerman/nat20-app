import Foundation
import Launcher
import SwiftUI
import TableMenu

/// Fine Print Table (design `docs/table-launcher-design.md`): the keycap in the menu bar, and under it
/// the one window that opens a table.
@main
struct FinePrintTableApp: App {
    @State private var model = MenuModel(launcher: Launcher(settings: Self.settings))

    var body: some Scene {
        MenuBarExtra {
            MenuView(model: model)
        } label: {
            Image(nsImage: MenuMark.image(MenuMark.shape(model.state)))
        }
        .menuBarExtraStyle(.window)
    }

    /// The checkout (default `~/Code/nat20-table`, Settings changes it), the server's log, and the lists
    /// kept for when no server runs.
    static var settings: LauncherSettings {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let kept = UserDefaults.standard.string(forKey: "checkout").map { URL(fileURLWithPath: $0, isDirectory: true) }
        let checkout = kept ?? home.appendingPathComponent("Code/nat20-table", isDirectory: true)
        let log = home.appendingPathComponent("Library/Logs/Fine Print Table/server.log")
        let support = ToolToken.standard.deletingLastPathComponent()
        return LauncherSettings(checkout: checkout, log: log, remembered: support.appendingPathComponent("choices.json"))
    }
}
