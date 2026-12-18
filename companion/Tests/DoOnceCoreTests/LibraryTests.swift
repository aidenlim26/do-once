import Foundation
import Testing

@testable import DoOnceCore

@Test func reversalAndPause() {
    var lib = Library()
    lib.set(.scoreFirst)
    lib.toggle(.score)
    lib.set(.scoreLast, origin: .edit)
    #expect(lib.count == 1)
    #expect(lib.entries.first?.enabled == false)
    #expect(lib.entries.first?.choice == .scoreLast)
    lib.remove(.score)
    #expect(lib.count == 0)
}

func withFolder(_ work: (URL) throws -> Void) throws {
    let url = FileManager.default.temporaryDirectory.appending(path: "DoOnce test " + UUID().uuidString)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: url) }
    try work(url)
}

@Test func isolatedRelaunchAndStaleWriter() throws {
    try withFolder { root in
        let url = root.appending(path: "private")
        let disk = LocalStore(folder: url)
        let empty = try disk.load()
        var first = empty
        first.set(.scoreFirst)
        try first.add(#require(Term("Do Once", "DoOnce")))
        let saved = try disk.save(first, replacing: empty)
        #expect(try LocalStore(folder: url).load() == saved)
        #expect(try LocalStore(folder: root.appending(path: "other")).load().count == 0)
        #expect(throws: LocalError.stale) { try disk.save(first, replacing: empty) }
        let file = url.appending(path: "preferences.json")
        #expect(try FileManager.default.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int == 0o600)
        _ = try disk.save(Library(), replacing: saved)
        #expect(try !String(contentsOf: file, encoding: .utf8).contains("DoOnce"))
    }
}

@Test func rejectUnsafeStorage() throws {
    try withFolder { root in
        let dir = root.appending(path: "profile")
        let file = dir.appending(path: "preferences.json")
        let disk = LocalStore(folder: dir)
        let empty = try disk.load()
        let target = root.appending(path: "private")
        try Data("private".utf8).write(to: target)
        try FileManager.default.createSymbolicLink(at: file, withDestinationURL: target)
        #expect(throws: LocalError.unsafe) { try disk.save(empty, replacing: empty) }
        #expect(try String(contentsOf: target, encoding: .utf8) == "private")
        try FileManager.default.removeItem(at: file)
        try FileManager.default.createSymbolicLink(at: root.appending(path: "link"), withDestinationURL: dir)
        #expect(throws: LocalError.unsafe) { try LocalStore(folder: root.appending(path: "link")).load() }
        try Data("broken".utf8).write(to: file)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        #expect(throws: LocalError.invalid) { try disk.save(empty, replacing: empty) }
    }
}

@Test func termsAreSmallAndNonRecursive() throws {
    var lib = Library()
    try lib.add(#require(Term("Do Once", "DoOnce")))
    let reverse = try #require(Term("DoOnce", "Do Once"))
    #expect(throws: LocalError.conflict) { try lib.add(reverse) }
    for value in [
        "a@example.org", "password=sample", "API_12345", "hello\nthere", "more than three words", "http://test",
    ] {
        #expect(Term("draft", value) == nil)
    }
}

@Test func fullDictionaryRoundTrip() throws {
    try withFolder { root in
        let disk = LocalStore(folder: root.appending(path: "full"))
        let initial = try disk.load()
        var book = initial
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        for index in 0..<500 {
            let suffix = String([letters[index / 26], letters[index % 26]])
            try book.add(#require(Term("Old" + suffix, "New" + suffix)))
        }
        #expect(throws: LocalError.capacity) { try book.add(#require(Term("One", "Two"))) }
        let stored = try disk.save(book, replacing: initial)
        let read = try disk.load()
        #expect(stored == read)
        let intent = Intent(library: read, prompt: "Write one sentence.")
        #expect(Engine.check("Oldaa and Oldab", intent: intent).text == "Newaa and Newab")
    }
}

@Test func invalidCombinationsOnDisk() throws {
    var a = Library()
    try a.add(#require(Term("First Word", "Second Word")))
    try a.add(#require(Term("Third", "Final")))
    let json = String(decoding: try JSONEncoder().encode(a), as: UTF8.self)
    for replacement in ["First Word", "Word", "Second", "First", "Third"] {
        let altered = json.replacingOccurrences(of: "Third", with: replacement)
        let lib = try JSONDecoder().decode(Library.self, from: Data(altered.utf8))
        if replacement == "Third" {
            try lib.validate()
        } else {
            #expect(throws: (any Error).self) { try lib.validate() }
        }
    }
}
