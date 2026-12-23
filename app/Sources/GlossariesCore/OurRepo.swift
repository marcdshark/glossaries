import CryptoKit
import Foundation

/// Our glossaries on GitHub. Nothing in there is trusted: only plain files called `glossaries/<area>/<domain>.md` count.
public struct OurRepo: Sendable {
    /// Gives what is at an address.
    typealias Get = @Sendable (URL) async throws -> Data
    let get: Get

    /// Every file in the repo with its fingerprint. Small, but GitHub answers this only 60 times an hour for everyone on the same network.
    static let list = URL(string: "https://api.github.com/repos/marcdshark/glossaries/git/trees/main?recursive=1")!
    /// The whole repo in one file. Has no such limit, so a click never runs into it.
    static let archive = URL(string: "https://github.com/marcdshark/glossaries/archive/refs/heads/main.tar.gz")!

    /// The most bytes it accepts, as they come in and unpacked.
    private static let most = (arriving: 50_000_000, unpacked: 200_000_000)

    /// - Parameters:
    ///   - quiet: how long nothing may arrive before it gives up, in seconds.
    ///   - whole: how long all of it may take.
    public init(quiet: Double, whole: Double) { get = Self.web(quiet: quiet, whole: whole) }

    init(get: @escaping Get) { self.get = get }

    /// The fingerprint of each glossary, by its id.
    func hashes() async throws -> [String: String] { try Self.hashes(inList: await get(Self.list)) }

    /// Every glossary, by its id.
    func files() async throws -> [String: Data] { try Self.files(inArchive: await get(Self.archive)) }

    static func hashes(inList data: Data) throws -> [String: String] {
        struct List: Decodable {
            struct Item: Decodable { let path: String, mode: String, sha: String, size: Int? }
            let tree: [Item]
            let truncated: Bool
        }
        guard let list = try? JSONDecoder().decode(List.self, from: data), !list.truncated else { throw Trouble.noAnswer }
        return try some(list.tree.reduce(into: [:]) { hashes, item in
            // 100 is a plain file. A link is 120.
            if item.mode.hasPrefix("100"), let size = item.size, let id = id(of: item.path, size: size) { hashes[id] = item.sha }
        })
    }

    static func files(inArchive data: Data) throws -> [String: Data] {
        try some(Archive.files(in: Archive.unzipped(data, most: most.unpacked)).reduce(into: [:]) { files, file in
            // Everything is in one folder, named after the repo.
            guard let top = file.key.firstIndex(of: "/") else { return }
            if let id = id(of: String(file.key[top...].dropFirst()), size: file.value.count) { files[id] = file.value }
        })
    }

    /// A repo without glossaries is a mistake, not news.
    private static func some<Value>(_ found: [String: Value]) throws -> [String: Value] {
        if found.isEmpty { throw Trouble.noAnswer }
        return found
    }

    /// Only small letters, digits and hyphens. So a name can never lead out of the folder, hide, or be the same as another one.
    private static func id(of path: String, size: Int) -> String? {
        guard let match = path.wholeMatch(of: /glossaries\/([a-z0-9][a-z0-9-]{0,63}\/[a-z0-9][a-z0-9-]{0,63})\.md/),
              !match.1.hasSuffix("/readme"), size <= FolderContents.mostBytes else { return nil }
        return String(match.1)
    }

    /// Asks without cookies, a login or anything about you or this Mac. Otherwise macOS adds your languages and its own version.
    static func web(quiet: Double, whole: Double) -> Get {
        let settings = URLSessionConfiguration.ephemeral
        settings.httpAdditionalHeaders = ["User-Agent": "Glossaries", "Accept-Language": "en"]
        settings.httpShouldSetCookies = false
        settings.httpCookieStorage = nil
        settings.urlCredentialStorage = nil
        settings.urlCache = nil
        settings.timeoutIntervalForRequest = quiet
        settings.timeoutIntervalForResource = whole
        let session = URLSession(configuration: settings)
        return { url in
            do {
                let (bytes, answer) = try await session.bytes(from: url)
                guard (answer as? HTTPURLResponse)?.statusCode == 200 else { throw Trouble.noAnswer }
                var data = Data()
                for try await byte in bytes {
                    data.append(byte)
                    if data.count > most.arriving { throw Trouble.noAnswer }
                }
                return data
            } catch { throw Trouble(error) }
        }
    }
}

extension Data {
    /// The fingerprint git gives a file with this in it. So the list from GitHub says what changed without downloading anything.
    var gitHash: String {
        Insecure.SHA1.hash(data: Data("blob \(count)\0".utf8) + self).map { String(format: "%02x", $0) }.joined()
    }
}
