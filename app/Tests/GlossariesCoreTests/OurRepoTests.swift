import Foundation
import Network
import Testing
@testable import GlossariesCore

@Suite struct ReadingOurRepo {
    private let good = FakeRepo.Entry("glossaries/music/theory.md", "# Theory\n- Chord: Notes together.\n")

    private func ids(_ entries: [FakeRepo.Entry]) throws -> (listed: [String], unpacked: [String]) {
        (try OurRepo.hashes(inList: FakeRepo.list(entries)).keys.sorted(), try OurRepo.files(inArchive: FakeRepo.archive(entries)).keys.sorted())
    }

    @Test func aFingerprintIsTheOneGitUses() {
        #expect(Data("hello\n".utf8).gitHash == "ce013625030ba8dba906f756967f9e9ca394464a")
    }

    @Test func onlyTheGlossariesCount() throws {
        let entries = [good, .init("README.md", "x"), .init("app/Sources/main.swift", "x"), .init("app/a/b.md", "x"), .init("glossaries", kind: "5")]
        let found = try ids(entries)
        #expect(found.listed == ["music/theory"])
        #expect(found.unpacked == ["music/theory"])
        #expect(try OurRepo.files(inArchive: FakeRepo.archive(entries))["music/theory"] == good.data)
        #expect(try OurRepo.hashes(inList: FakeRepo.list(entries))["music/theory"] == good.data.gitHash)
    }

    @Test(arguments: [
        "glossaries/../evil.md", "glossaries/music/../evil.md", "../glossaries/music/evil.md", "/glossaries/music/evil.md",
        "glossaries/music/evil.txt", "glossaries/evil.md", "glossaries/music/deep/evil.md", "glossaries/.git/evil.md",
        "glossaries/music/.evil.md", "glossaries/music/README.md", "glossaries/music/readme.md", "glossaries/Music/theory.md",
        "glossaries/music/ev il.md", "glossaries/music/ev\nil.md", "glossaries/music/évil.md", "glossaries/music/-evil.md",
        "glossaries//evil.md", "glossaries/music/.md", "glossaries/music/\(String(repeating: "x", count: 65)).md",
    ])
    func namesThatCouldDoHarmAreSkipped(path: String) throws {
        let found = try ids([good, .init(path, "# Evil\n- Term: Evil.\n")])
        #expect(found.listed == ["music/theory"])
        #expect(found.unpacked == ["music/theory"])
    }

    @Test func linksAndHugeFilesAreSkipped() throws {
        let found = try ids([
            good, .init("glossaries/music/link.md", kind: "2", target: "/etc/passwd"),
            .init("glossaries/music/huge.md", String(repeating: "x", count: FolderContents.mostBytes + 1)),
        ])
        #expect(found.listed == ["music/theory"])
        #expect(found.unpacked == ["music/theory"])
        #expect(try OurRepo.files(inArchive: FakeRepo.archive([good, .init("glossaries/music/hard.md", kind: "1", target: "/etc/passwd")])).count == 1)
    }

    @Test func anArchiveThatIsNotWholeIsRefused() throws {
        let whole = FakeRepo.archive([good]), tar = FakeRepo.tar([good])
        var changed = whole
        changed[changed.count - 6] ^= 1
        for broken in [Data(), Data("<html>Sorry</html>".utf8), whole.prefix(whole.count / 2), whole.dropLast(3), changed,
                       FakeRepo.zipped(tar.prefix(600)), FakeRepo.zipped(tar.dropLast(1024)), FakeRepo.archive([])] {
            #expect(throws: Trouble.noAnswer) { try OurRepo.files(inArchive: broken) }
        }
        var strange = tar
        strange.replaceSubrange(124..<135, with: "77777777777".utf8)
        #expect(throws: Trouble.noAnswer) { try OurRepo.files(inArchive: FakeRepo.zipped(strange)) }
    }

    @Test func anArchiveThatGrowsWithoutEndIsRefused() {
        let bomb = FakeRepo.zipped(Data(count: 3_000_000))
        #expect(bomb.count < 10_000)
        #expect(throws: Trouble.noAnswer) { try Archive.unzipped(bomb, most: 1_000_000) }
    }

    @Test func aListThatIsNotWholeIsRefused() throws {
        for broken in [Data(), Data("{}".utf8), try FakeRepo.list([good]).dropLast(9), try FakeRepo.list([good], truncated: true), try FakeRepo.list([])] {
            #expect(throws: Trouble.noAnswer) { try OurRepo.hashes(inList: broken) }
        }
    }

    @Test func aRealArchiveReadsTheSame() throws {
        let folder = try TestFolder()
        try folder.write("glossaries/music/theory.md", "# Theory\n- Chord: Notes together.\n")
        try folder.write("app/main.swift", "print()")
        let archive = folder.base.appending(path: "a.tar.gz")
        let tar = Process()
        tar.executableURL = URL(filePath: "/usr/bin/tar")
        tar.arguments = ["-czf", archive.path, "-C", folder.base.path, "Mine"]
        try tar.run()
        tar.waitUntilExit()
        #expect(try OurRepo.files(inArchive: Data(contentsOf: archive)) == ["music/theory": good.data])
    }
}

/// Answers every request on this Mac in the same way, and keeps what was asked.
private final class LocalServer: @unchecked Sendable {
    private let listener: NWListener
    private(set) var asked = ""

    init(_ answer: String?) throws {
        let options = NWParameters.tcp
        options.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        listener = try NWListener(using: options)
        listener.newConnectionHandler = { [weak self] connection in
            connection.start(queue: .global())
            connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, _, _ in
                self?.asked = String(decoding: data ?? Data(), as: UTF8.self)
                guard let answer else { return }
                connection.send(content: Data(answer.utf8), completion: .contentProcessed { _ in connection.cancel() })
            }
        }
        listener.start(queue: .global())
    }

    deinit { listener.cancel() }

    var url: URL {
        get async throws {
            while (listener.port?.rawValue ?? 0) == 0 { try await Task.sleep(for: .milliseconds(5)) }
            return URL(string: "http://127.0.0.1:\(listener.port!.rawValue)/x")!
        }
    }
}

@Suite struct AskingTheInternet {
    private let get = OurRepo.web(quiet: 0.5, whole: 2)

    @Test func aRequestSaysNothingAboutYou() async throws {
        let server = try LocalServer("HTTP/1.1 200 OK\r\nContent-Length: 2\r\nSet-Cookie: a=b\r\n\r\nhi")
        let url = try await server.url
        #expect(try await get(url) == Data("hi".utf8))
        _ = try await get(url)
        let headers = server.asked.split(separator: "\r\n").dropFirst().map(String.init).filter { !$0.hasPrefix("Host:") }.sorted()
        #expect(headers == ["Accept-Encoding: gzip, deflate", "Accept-Language: en", "Accept: */*", "Connection: keep-alive", "User-Agent: Glossaries"])
    }

    @Test(arguments: ["403 Forbidden", "404 Not Found", "429 Too Many Requests", "500 Oops"])
    func anythingButYesIsNoAnswer(status: String) async throws {
        let server = try LocalServer("HTTP/1.1 \(status)\r\nContent-Length: 2\r\n\r\nno")
        await #expect(throws: Trouble.noAnswer) { try await get(try await server.url) }
    }

    @Test func anAnswerThatStopsHalfwayIsNoAnswer() async throws {
        let server = try LocalServer("HTTP/1.1 200 OK\r\nContent-Length: 200\r\n\r\nhalf")
        await #expect(throws: Trouble.self) { try await get(try await server.url) }
    }

    @Test func silenceDoesNotLastForever() async throws {
        let server = try LocalServer(nil)
        await #expect(throws: Trouble.noAnswer) { try await get(try await server.url) }
    }
}
