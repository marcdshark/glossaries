import Foundation
import zlib
@testable import GlossariesCore

/// Our repo as GitHub shows it: a list of files and an archive with all of them.
final class FakeRepo: @unchecked Sendable {
    /// What is in `glossaries/`, by `<area>/<domain>`.
    var glossaries: [String: String]
    /// Anything else in the repo.
    var others = [Entry("README.md", "# Read me\n- Not: A glossary."), Entry("app/Sources/main.swift", "print()")]
    /// What happens instead of an answer.
    var trouble: Error?
    var delay: Duration?
    /// Only the first so many bytes arrive.
    var cutOff: Int?
    private(set) var requests: [URL] = []
    private let lock = NSLock()

    init(_ glossaries: [String: String]) { self.glossaries = glossaries }

    struct Entry {
        let path: String
        let data: Data
        /// 0 is a file, 1 a hard link, 2 a link, 5 a folder.
        var kind: Character = "0"
        var target = ""

        init(_ path: String, _ text: String = "", kind: Character = "0", target: String = "") {
            (self.path, data, self.kind, self.target) = (path, Data(text.utf8), kind, target)
        }
    }

    var repo: OurRepo { OurRepo { try await self.answer(to: $0) } }

    private var entries: [Entry] { others + glossaries.sorted { $0.key < $1.key }.map { Entry("glossaries/\($0.key).md", $0.value) } }

    private func answer(to url: URL) async throws -> Data {
        lock.withLock { requests.append(url) }
        if let delay { try await Task.sleep(for: delay) }
        if let trouble { throw trouble }
        let data = url == OurRepo.list ? try Self.list(entries) : Self.archive(entries)
        return data.prefix(cutOff ?? data.count)
    }

    static func list(_ entries: [Entry], truncated: Bool = false) throws -> Data {
        let tree = entries.map { entry -> [String: Any] in
            ["path": entry.path, "type": entry.kind == "5" ? "tree" : "blob", "mode": entry.kind == "2" ? "120000" : "100644",
             "sha": entry.data.gitHash, "size": entry.data.count, "url": "https://example.com"]
        }
        return try JSONSerialization.data(withJSONObject: ["sha": "x", "tree": tree, "truncated": truncated])
    }

    static func archive(_ entries: [Entry]) -> Data { zipped(tar(entries)) }

    static func tar(_ entries: [Entry], in top: String = "glossaries-main/") -> Data {
        var tar = Data()
        for entry in entries {
            var header = Data(count: 512)
            func put(_ text: String, at place: Int) { header.replaceSubrange(place..<place + text.utf8.count, with: text.utf8) }
            put(top + entry.path, at: 0)
            put("0000644", at: 100)
            put(String(repeating: "0", count: 11 - String(entry.data.count, radix: 8).count) + String(entry.data.count, radix: 8), at: 124)
            put(String(entry.kind), at: 156)
            put(entry.target, at: 157)
            put("ustar", at: 257)
            tar += header + entry.data + Data(count: (512 - entry.data.count % 512) % 512)
        }
        return tar + Data(count: 1024)
    }

    static func zipped(_ data: Data) -> Data {
        let check = data.withUnsafeBytes { crc32(0, $0.bindMemory(to: Bytef.self).baseAddress, uInt($0.count)) }
        func bytes(_ number: UInt32) -> Data { withUnsafeBytes(of: number.littleEndian) { Data($0) } }
        let body = try! (data as NSData).compressed(using: .zlib) as Data
        return Data([0x1F, 0x8B, 8, 0, 0, 0, 0, 0, 0, 3]) + body + bytes(UInt32(check)) + bytes(UInt32(data.count))
    }
}
