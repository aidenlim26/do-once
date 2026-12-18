import Foundation
import Testing

@testable import DoOnceCore

@Test(arguments: [
    ("Total 4/5\nQ1 4/5", "Q1 4/5\nTotal 4/5", Family.marking, Choice.scoreLast),
    ("Q1 4/5\nTotal 4/5", "Total 4/5\nQ1 4/5", .marking, .scoreFirst),
    ("Dear Jo,\nBest regards,\nK", "Dear Jo,\nKind regards,\nK", .email, .kindRegards),
    ("# Results\nGrowth", "# Findings\nGrowth", .report, .findings),
    ("1. Alpha\n2. Beta", "- Alpha\n- Beta", .meeting, .bullets),
    ("- Alpha\n- Beta", "1. Alpha\n2. Beta", .meeting, .numbered),
    ("We organize a class.", "We organise a class.", .writing, .british),
    ("We colour the map.", "We color the map.", .email, .american),
    ("Try **this** first.", "Try this first.", .writing, .plain),
    ("Rain — again", "Rain, again", .writing, .commas),
])
func learnEdits(pair: (String, String, Family, Choice)) {
    #expect(Edit.detect(before: pair.0, after: pair.1, family: pair.2) == .rule(pair.3))
}

@Test func editsDoNotBecomeTranscripts() throws {
    try withFolder { url in
        let disk = LocalStore(folder: url.appending(path: "demo"))
        let original = try disk.load()
        var lib = original
        let edit = try #require(
            Edit.detect(before: "Send Do Once to SECRET", after: "Send DoOnce to SECRET", family: .email))
        #expect(edit == .term(try #require(Term("Do Once", "DoOnce"))))
        try edit.apply(to: &lib)
        _ = try disk.save(lib, replacing: original)
        let raw = try String(contentsOf: url.appending(path: "demo/preferences.json"), encoding: .utf8)
        #expect(!raw.contains("SECRET"))
        #expect(!raw.contains("Send"))
    }
}

@Test(arguments: [
    ("A new email", "Dear Jo, meet me later"),
    ("Use blue", "Put total first when marking"),
    ("Total 5/5\nQ1 3/5", "Q1 3/5\nTotal 3/5"),
    ("Write to user@example.com", "Write to User@example.com"),
    ("Visit https://doonce.test", "Visit https://DoOnce.test"),
    ("Account 123", "Account 456"),
    ("n/a", "n/a"),
])
func ignoreEdits(pair: (String, String)) {
    #expect(Edit.detect(before: pair.0, after: pair.1, family: .marking) == nil)
}

@Test func repeatedWordCorrection() throws {
    let word = try #require(Term("Do Once", "DoOnce"))
    let baseline = "Use Do Once.\nDoes Do Once work?"
    #expect(Edit.detect(before: baseline, after: "Use DoOnce.\nDoes DoOnce work?", family: .writing) == .term(word))
    #expect(Edit.detect(before: baseline, after: "Use DoOnce!\nDoes DoOnce work?", family: .writing) == nil)
    #expect(Edit.detect(before: baseline, after: "Use DoOnce.\nDoes Do Once work?", family: .writing) == nil)
    #expect(Edit.detect(before: "Reports are good.", after: "Reports are bad.", family: .writing) == nil)
}
