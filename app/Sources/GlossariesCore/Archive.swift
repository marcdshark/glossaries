import Foundation
import zlib

/// Reads a .tar.gz in memory, so nothing in it can land on the disk by itself.
enum Archive {
    /// - Parameter most: with more bytes than this it is refused, because a small archive can grow without end.
    static func unzipped(_ data: Data, most: Int) throws -> Data {
        var stream = z_stream()
        // 31 is for gzip, with its check that everything arrived.
        guard inflateInit2_(&stream, 31, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK else { throw Trouble.noAnswer }
        defer { inflateEnd(&stream) }
        var result = Data(), piece = [UInt8](repeating: 0, count: 1 << 16)
        return try data.withUnsafeBytes { input in
            stream.next_in = UnsafeMutablePointer(mutating: input.bindMemory(to: Bytef.self).baseAddress)
            stream.avail_in = uInt(input.count)
            while true {
                let status = piece.withUnsafeMutableBufferPointer { output in
                    stream.next_out = output.baseAddress
                    stream.avail_out = uInt(output.count)
                    return inflate(&stream, Z_NO_FLUSH)
                }
                result.append(contentsOf: piece.dropLast(Int(stream.avail_out)))
                if status == Z_STREAM_END { return result }
                guard status == Z_OK, result.count <= most else { throw Trouble.noAnswer }
            }
        }
    }

    /// The plain files, by their path. No links, folders or anything else.
    static func files(in tar: Data) throws -> [String: Data] {
        var files: [String: Data] = [:], rest = tar[...]
        while rest.count >= 512 {
            let header = Data(rest.prefix(512))
            // Two empty blocks are the end.
            if header.allSatisfy({ $0 == 0 }) { return files }
            func text(_ place: Range<Int>) -> String { String(decoding: header[place].prefix { $0 != 0 }, as: UTF8.self) }
            rest = rest.dropFirst(512)
            guard let size = Int(text(124..<136).trimmingCharacters(in: .whitespaces), radix: 8), 0...rest.count ~= size else { break }
            if [0, UInt8(ascii: "0")].contains(header[156]) {
                let folder = text(345..<500)
                files[(folder.isEmpty ? "" : folder + "/") + text(0..<100)] = Data(rest.prefix(size))
            }
            rest = rest.dropFirst((size + 511) / 512 * 512)
        }
        throw Trouble.noAnswer
    }
}
