import Foundation
@testable import GlossariesCore

/// A real folder of its own for one test, gone when the test is done.
final class TestFolder {
    let base = FileManager.default.temporaryDirectory.appending(path: "glossaries-test-" + UUID().uuidString)
    let url: URL
    private let files = FileManager.default

    init(make: Bool = true) throws {
        url = base.appending(path: "Mine")
        try files.createDirectory(at: make ? url : base, withIntermediateDirectories: true)
    }

    deinit { try? files.removeItem(at: base) }

    var contents: FolderContents { FolderContents(of: url) }

    /// - Parameter whole: like most editors, writes next to the file and then swaps the two.
    func write(_ path: String, _ text: String, whole: Bool = false) throws {
        let file = url.appending(path: path)
        try files.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file, options: whole ? .atomic : [])
    }

    func add(_ path: String, to text: String) throws {
        let file = try FileHandle(forWritingTo: url.appending(path: path))
        try file.seekToEnd()
        try file.write(contentsOf: Data(text.utf8))
        try file.close()
    }

    func delete(_ path: String) throws { try files.removeItem(at: url.appending(path: path)) }
    func move(_ path: String, to new: String) throws { try files.moveItem(at: url.appending(path: path), to: url.appending(path: new)) }
}

/// The text of a glossary with these terms.
func glossary(_ name: String, _ terms: String...) -> String {
    (["# " + name] + terms.map { "- \($0): What \($0) means." }).joined(separator: "\n") + "\n"
}
