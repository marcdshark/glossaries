import Foundation
import Testing
@testable import GlossariesCore

/// Watches a real folder with macOS's own file watching, with short waits.
private final class Watching: @unchecked Sendable {
    let folder: TestFolder
    private let watch: FolderWatch
    private let lock = NSLock()
    private var now: Library
    private var renames: [String: String] = [:]
    private var count = 0

    init(_ folder: TestFolder, at url: URL? = nil) {
        self.folder = folder
        watch = FolderWatch(url ?? folder.url, settle: 0.2, patience: 1)
        now = Library(settle: 0.2, patience: 1)
        watch.start { [weak self] library, renamed in
            self?.lock.withLock {
                self?.now = library
                self?.renames.merge(renamed) { $1 }
                self?.count += 1
            }
        }
    }

    deinit { watch.stop() }

    var library: Library { lock.withLock { now } }
    var renamed: [String: String] { lock.withLock { renames } }
    var changes: Int { lock.withLock { count } }
    func check() { watch.check() }

    /// Waits until it is so. False after five seconds.
    func sees(_ isSo: (Library) -> Bool) async -> Bool {
        for _ in 0..<250 {
            if isSo(library) { return true }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return false
    }

    func sees(_ ids: String...) async -> Bool { await sees { $0.glossaries.map(\.id) == ids } }
}

@Suite struct WatchingTheFolder {
    private func folder(_ paths: String...) throws -> TestFolder {
        let folder = try TestFolder()
        for path in paths { try folder.write(path, glossary(path, path)) }
        return folder
    }

    @Test func addedChangedRenamedAndDeleted() async throws {
        let watching = Watching(try folder("a/one.md"))
        #expect(await watching.sees("a/one"))
        try watching.folder.write("b/two.md", glossary("Two", "x"))
        #expect(await watching.sees("a/one", "b/two"))
        try watching.folder.write("b/two.md", glossary("Two", "x", "y"), whole: true)
        #expect(await watching.sees { $0.glossaries.last?.terms.count == 2 })
        try watching.folder.add("b/two.md", to: "- z: Last.\n")
        #expect(await watching.sees { $0.glossaries.last?.terms.count == 3 })
        try watching.folder.move("b/two.md", to: "b/three.md")
        #expect(await watching.sees("a/one", "b/three"))
        #expect(watching.renamed == ["b/two": "b/three"])
        try watching.folder.delete("a/one.md")
        #expect(await watching.sees("b/three"))
    }

    @Test func aFolderThatIsNotThereYet() async throws {
        let folder = try TestFolder(make: false)
        let watching = Watching(folder, at: folder.url.appending(path: "Deep"))
        #expect(await watching.sees { $0.folder == .missing })
        try folder.write("Deep/a/one.md", glossary("One", "x"))
        #expect(await watching.sees("a/one"))
        #expect(watching.library.folder == .found)
    }

    @Test func aFolderThatMovesAwayAndBack() async throws {
        let watching = Watching(try folder("a/one.md"))
        let away = watching.folder.base.appending(path: "Away")
        #expect(await watching.sees("a/one"))
        try FileManager.default.moveItem(at: watching.folder.url, to: away)
        #expect(await watching.sees { $0.folder == .missing && $0.glossaries.isEmpty })
        try FileManager.default.moveItem(at: away, to: watching.folder.url)
        #expect(await watching.sees("a/one"))
        try watching.folder.write("a/two.md", glossary("Two", "y"))
        #expect(await watching.sees("a/one", "a/two"))
    }

    @Test func aFolderAboveItThatMovesAway() async throws {
        let folder = try folder("a/b/one.md")
        let watching = Watching(folder, at: folder.url.appending(path: "a"))
        #expect(await watching.sees("b/one"))
        try FileManager.default.moveItem(at: folder.url, to: folder.base.appending(path: "Away"))
        #expect(await watching.sees { $0.folder == .missing && $0.glossaries.isEmpty })
    }

    @Test func throughLinks() async throws {
        let outside = try folder("in/one.md", "in/two.md"), files = FileManager.default
        let folder = try TestFolder()
        try files.createDirectory(at: folder.url.appending(path: "b"), withIntermediateDirectories: true)
        try files.createSymbolicLink(at: folder.url.appending(path: "a"), withDestinationURL: outside.url.appending(path: "in"))
        try files.createSymbolicLink(at: folder.url.appending(path: "b/file.md"), withDestinationURL: outside.url.appending(path: "file.md"))
        let link = folder.base.appending(path: "Link")
        try files.createSymbolicLink(at: link, withDestinationURL: folder.url)
        let watching = Watching(folder, at: link)
        #expect(await watching.sees("a/one", "a/two"))
        try outside.delete("in/one.md")
        #expect(await watching.sees("a/two"))
        try outside.write("file.md", glossary("File", "x"))
        #expect(await watching.sees("a/two", "b/file"))
        try outside.write("file.md", glossary("File", "x", "y"), whole: true)
        #expect(await watching.sees { $0.glossaries.last?.terms.count == 2 })
    }

    /// macOS says nothing about a link that leads somewhere else now, so this waits for the next check.
    @Test func aLinkThatLeadsElsewhere() async throws {
        let one = try folder("a/one.md"), two = try folder("a/two.md"), files = FileManager.default
        let link = one.base.appending(path: "Link")
        try files.createSymbolicLink(at: link, withDestinationURL: one.url)
        let watching = Watching(one, at: link)
        #expect(await watching.sees("a/one"))
        try files.removeItem(at: link)
        try files.createSymbolicLink(at: link, withDestinationURL: two.url)
        watching.check()
        #expect(await watching.sees("a/two"))
        try two.write("a/three.md", glossary("Three", "x"))
        #expect(await watching.sees("a/three", "a/two"))
    }

    @Test func aLinkToWhatIsNotThereYet() async throws {
        let folder = try TestFolder(make: false), link = folder.base.appending(path: "Link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: folder.url)
        let watching = Watching(folder, at: link)
        #expect(await watching.sees { $0.folder == .missing })
        try folder.write("a/one.md", glossary("One", "x"))
        #expect(await watching.sees("a/one"))
    }

    /// The disk of a Mac usually ignores upper and lower case.
    @Test func inOtherUpperAndLowerCase() async throws {
        let folder = try folder("a/one.md"), other = folder.base.appending(path: "mINE")
        guard FileManager.default.fileExists(atPath: other.path) else { return }
        let watching = Watching(folder, at: other)
        #expect(await watching.sees("a/one"))
        try folder.write("a/two.md", glossary("Two", "y"))
        #expect(await watching.sees("a/one", "a/two"))
    }

    @Test func aFolderThatAppearsInOtherUpperAndLowerCase() async throws {
        let folder = try TestFolder(make: false), other = folder.base.appending(path: "mINE/dEEP")
        guard FileManager.default.fileExists(atPath: folder.base.path.uppercased()) else { return }
        let watching = Watching(folder, at: other)
        #expect(await watching.sees { $0.folder == .missing })
        try folder.write("Deep/a/one.md", glossary("One", "x"))
        #expect(await watching.sees("a/one"))
        try folder.write("Deep/a/two.md", glossary("Two", "y"))
        #expect(await watching.sees("a/one", "a/two"))
    }

    /// Too deep for a glossary, so it only matters as long as there is none.
    @Test func aFileInTheWrongPlace() async throws {
        let watching = Watching(try TestFolder())
        #expect(await watching.sees { $0.folder == .found })
        try watching.folder.write("food/drinks/tea.md", glossary("Tea", "Steep"))
        #expect(await watching.sees { $0.hasStrays })
        try watching.folder.write("food/tea.md", glossary("Tea", "Steep"))
        #expect(await watching.sees("food/tea"))
        #expect(!watching.library.hasStrays)
    }

    @Test func aHundredAtOnce() async throws {
        let watching = Watching(try folder("a/one.md"))
        for number in 0..<100 { try watching.folder.write("many/\(number).md", glossary("Many \(number)", "x\(number)")) }
        #expect(await watching.sees { $0.glossaries.count == 101 })
    }

    @Test func whatIsNoGlossaryChangesNothing() async throws {
        let watching = Watching(try folder("a/one.md"))
        #expect(await watching.sees("a/one"))
        for path in [".git/index", "a/.hidden.md", "a/notes.txt", "a/deep/er.md", "README.md"] { try watching.folder.write(path, glossary("No", "x")) }
        try await Task.sleep(for: .seconds(1))
        #expect(watching.changes == 1)
    }

    @Test func onlyWhatCanBeAGlossaryIsWorthALook() {
        func matters(_ path: String, isFile: Bool = true) -> Bool { FolderWatch.matters(path, isFile: isFile, in: ["/Mine"]) }
        for path in ["/Mine/a/one.md", "/Mine/a/ONE.MD", "/Mine/one.md"] { #expect(matters(path)) }
        for path in ["/Mine", "/Mine/a", "/Mine/a/folder.md"] { #expect(matters(path, isFile: false)) }
        for path in ["/Mine/notes.txt", "/Mine/a/log.txt", "/Mine/a/b/one.md", "/Mine/.git/one.md", "/Mine/a/.one.md"] { #expect(!matters(path)) }
        for path in ["/Mine/a/build", "/Mine/.git", "/Mine/a/b/c"] { #expect(!matters(path, isFile: false)) }
        // A folder above it, which moved.
        #expect(matters("/", isFile: false))
    }

    @Test func aFolderAroundEverythingIsTooWide() throws {
        let home = URL.homeDirectory
        for folder in [home, home.deletingLastPathComponent(), URL(filePath: "/")] { #expect(FolderWatch.isTooWide(folder)) }
        for folder in [home.appending(path: "Glossaries"), URL(filePath: "/Volumes/Disk")] { #expect(!FolderWatch.isTooWide(folder)) }
        let link = try TestFolder(make: false)
        try FileManager.default.createSymbolicLink(at: link.url, withDestinationURL: home)
        #expect(FolderWatch.isTooWide(link.url))
    }

    @Test func afterStoppingItIsQuiet() async throws {
        let folder = try folder("a/one.md"), watch = FolderWatch(folder.url, settle: 0.1, patience: 1)
        watch.start { library, _ in if library.glossaries.count > 1 { Issue.record("It still watches") } }
        try await Task.sleep(for: .seconds(0.5))
        try folder.write("a/two.md", glossary("Two", "x"))
        watch.stop()
        try await Task.sleep(for: .seconds(1))
    }
}
