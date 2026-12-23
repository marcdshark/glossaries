import Foundation

/// `Glossaries`, or `Glossaries 2` and so on when there is anything with that name already.
public enum FreeName {
    /// Goes by what the disk says when you try, so upper and lower case are right, and nothing can come in between.
    /// - Parameter take: puts something there in one step. False when there is something already, whatever it is.
    public static func first(for place: URL, take: (URL) throws -> Bool) throws -> URL {
        for number in 1...999 {
            let free = number == 1 ? place : place.deletingLastPathComponent().appending(path: "\(place.lastPathComponent) \(number)")
            if try take(free) { return free }
        }
        throw CocoaError(.fileWriteFileExists)
    }

    /// Makes a new, empty folder.
    public static func makeFolder(at place: URL) throws -> URL {
        try first(for: place) { place in
            if mkdir(place.path, 0o777) == 0 { return true }
            guard errno == EEXIST else { throw POSIXError(.init(rawValue: errno) ?? .EIO) }
            return false
        }
    }
}
