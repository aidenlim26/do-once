import Darwin
import Foundation

/// The program has no endpoint or sync client. Only a typed dictionary reaches disk.
/// Open relative to a validated, locked directory descriptor. Never follow a link.
public struct LocalStore: Sendable {
    private let folder: URL
    private let name = "preferences.json"
    private let maxBytes = 256 * 1024

    public init(folder: URL) { self.folder = folder }

    public static var standard: LocalStore {
        LocalStore(
            folder: URL.applicationSupportDirectory.appending(path: "DoOnce Companion", directoryHint: .isDirectory)
        )
    }

    private func withFolder<T>(_ work: (Int32) throws -> T) throws -> T {
        guard folder.isFileURL else { throw LocalError.unsafe }
        let fm = FileManager.default
        try fm.createDirectory(at: folder.deletingLastPathComponent(), withIntermediateDirectories: true)
        if mkdir(folder.path, 0o700) != 0 && errno != EEXIST { throw LocalError.unsafe }
        let dir = open(folder.path, O_DIRECTORY | O_NOFOLLOW | O_RDONLY | O_CLOEXEC)
        guard dir >= 0 else { throw LocalError.unsafe }
        defer { close(dir) }
        let flags = try? folder.resourceValues(forKeys: [.volumeIsLocalKey, .isUbiquitousItemKey])
        var info = stat()
        guard fstat(dir, &info) == 0, info.st_uid == geteuid(), info.st_mode & 0o777 == 0o700,
            flags?.volumeIsLocal == true, flags?.isUbiquitousItem != true
        else { throw LocalError.unsafe }
        // A directory lock covers atomic renames as well as the initial create.
        guard flock(dir, LOCK_EX | LOCK_NB) == 0 else { throw LocalError.stale }
        excludeBackup(folder)
        return try work(dir)
    }

    private func excludeBackup(_ url: URL) {
        var location = url
        var options = URLResourceValues()
        options.isExcludedFromBackup = true
        try? location.setResourceValues(options)
    }

    private func read(_ dir: Int32) throws -> Library? {
        let fd = openat(dir, name, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)
        if fd < 0, errno == ENOENT { return nil }
        guard fd >= 0 else { throw LocalError.unsafe }
        defer { close(fd) }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_uid == geteuid(), info.st_nlink == 1,
            info.st_mode & S_IFMT == S_IFREG, info.st_mode & 0o777 == 0o600,
            (1...Int64(maxBytes)).contains(info.st_size)
        else { throw LocalError.unsafe }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: false)
        guard let data = try handle.read(upToCount: maxBytes + 1), data.count == info.st_size,
            let library = try? JSONDecoder().decode(Library.self, from: data)
        else { throw LocalError.invalid }
        try library.validate()
        return library
    }

    public func load() throws -> Library { try withFolder { try read($0) ?? Library() } }

    /// A nil version is only valid for an empty, never-saved profile.
    public func save(_ next: Library, replacing prior: Library) throws -> Library {
        try next.validate()
        return try withFolder { dir in
            if let existing = try read(dir) {
                guard existing.revision == prior.revision else { throw LocalError.stale }
            } else if prior.count != 0 {
                throw LocalError.stale
            }
            var result = next
            result.revision = UUID()
            let data = try JSONEncoder().encode(result)
            guard data.count <= maxBytes else { throw LocalError.capacity }
            let tmp = ".save-" + UUID().uuidString
            let fd = openat(dir, tmp, O_WRONLY | O_CLOEXEC | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
            guard fd >= 0 else { throw LocalError.write }
            defer {
                close(fd)
                unlinkat(dir, tmp, 0)
            }
            let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: false)
            try handle.write(contentsOf: data)
            try handle.synchronize()
            guard renameat(dir, tmp, dir, name) == 0 else { throw LocalError.write }
            excludeBackup(folder.appending(path: name))
            return result
        }
    }
}
