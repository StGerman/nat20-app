import Foundation

/// The stories on the phone's disk: one list, and each story's few pictures beside it, so they are there
/// while the table is not. The links are not here: they are in the Keychain (spec Y2).
public struct StoryFolder: Sendable {
    /// A picture kept for a story.
    public enum Picture: String, Sendable {
        case light, dark, face
    }

    private let folder: URL

    public init(_ folder: URL) {
        self.folder = folder
    }

    /// What was kept: an empty list when nothing was, nil when there is one that can't be read.
    public func list() -> StoryList? {
        guard FileManager.default.fileExists(atPath: file.path) else { return StoryList() }
        return (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(StoryList.self, from: $0) }
    }

    public func keep(_ list: StoryList) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(list).write(to: file, options: .atomic)
    }

    public func picture(_ picture: Picture, of id: Story.ID) -> Data? {
        try? Data(contentsOf: home(of: id).appendingPathComponent(picture.rawValue))
    }

    /// Whether the picture was kept, without reading it: asked on every screen a table sends.
    public func has(_ picture: Picture, of id: Story.ID) -> Bool {
        FileManager.default.fileExists(atPath: home(of: id).appendingPathComponent(picture.rawValue).path)
    }

    public func keep(_ data: Data, as picture: Picture, of id: Story.ID) throws {
        try FileManager.default.createDirectory(at: home(of: id), withIntermediateDirectories: true)
        try data.write(to: home(of: id).appendingPathComponent(picture.rawValue), options: .atomic)
    }

    /// Lets go of a story's pictures, all of them or one.
    public func drop(_ picture: Picture? = nil, of id: Story.ID) {
        let home = home(of: id)
        try? FileManager.default.removeItem(at: picture.map { home.appendingPathComponent($0.rawValue) } ?? home)
    }

    private var file: URL { folder.appendingPathComponent("stories.json") }

    /// A run's id comes from the table: all but its letters, digits, `-` and `_` is written as `%2E`, so no
    /// id leaves the folder and no two share one.
    private func home(of id: Story.ID) -> URL {
        let plain = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_")
        let name = id.addingPercentEncoding(withAllowedCharacters: plain) ?? ""
        return folder.appendingPathComponent("story-" + name, isDirectory: true)
    }
}
