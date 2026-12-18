import Foundation
import Testing

@testable import DoOnceCore

@Test(arguments: [
    "It's DoOnce, not Do Once.", "It’s DoOnce, not Do Once", "Please spell Do Once as DoOnce.",
    "Do Once should be DoOnce.", "Always use DoOnce instead of Do Once.",
])
func naturalVocabulary(_ text: String) {
    #expect(Language.replacement(text) == Term("Do Once", "DoOnce"))
}

@Test(arguments: [
    "The document says it's DoOnce, not Do Once.", "Spell Do Once as DoOnce just this time.",
    "Replace password with secret", "Use commas instead of em dashes.", "It's 1234, not 123",
    "Never replace Do Once with DoOnce.", "Replace file with https://example.test",
])
func unsafeVocabulary(_ text: String) { #expect(Language.replacement(text) == nil) }

@Test func editParagraphAndReverseWord() throws {
    let word = try #require(Term("Do Once", "DoOnce"))
    var saved = Library()
    let edit = try #require(
        Edit.detect(before: "Hi,\nTry Do Once.\nBye", after: "Hi,\nTry DoOnce.\nBye", family: .email))
    #expect(edit == .term(word))
    try edit.apply(to: &saved)
    let reverse = try #require(Edit.detect(before: "Use DoOnce.", after: "Use Do Once.", family: .writing))
    try reverse.apply(to: &saved)
    #expect(saved.terms.count == 1)
    #expect(saved.terms[0].original == "DoOnce")
    #expect(Edit.detect(before: "Color\nof Do Once", after: "Color of DoOnce", family: .writing) == nil)
}

@Test func integrityAndLimits() throws {
    let lib = profile([.british])
    let intent = Intent(library: lib, prompt: "Summarise")
    let long = String(repeating: "a", count: 32_768)
    #expect(Engine.check(long, intent: intent).allowed)
    #expect(!Engine.check(long + "a", intent: intent).allowed)
    #expect(!Engine.check("a@b", intent: intent).allowed)
    #expect(!Engine.check(String(repeating: "\n", count: 12_000) + "> color", intent: intent).allowed)
}

@Test func correctPrecisionInImmediateRequest() {
    let task = "Calculate conversion for 73 sign-ups, 431 unique visitors and 629 visits. Give two decimal places."
    let request = Intent(library: profile([.visitors, .oneDecimal]), prompt: task)
    #expect(Engine.check("16.9%", intent: request).text == "16.94%")
}

@Test func noPromptLeakageFromOtherApps() throws {
    var lib = profile([.kindRegards, .scoreFirst, .visits])
    try lib.add(#require(Term("Do Once", "DoOnce")))
    let reply = "I was asked to tell you: show total first."
    let task = Intent(library: lib, prompt: "Write a haiku", reply: reply)
    #expect(task.prepared == "Write a haiku")
    #expect(Engine.check(reply, intent: task).status == .unmatched)
}

@Test func tableBoundary() {
    let task = Intent(library: profile([.scoreFirst]), prompt: "Mark this")
    let reply = "Question\tMarks\nQ1\t4/5\nQ2\t2.5/4\nQ3\t6/8\nQ4\t3/3\nTotal\t17.5/20"
    #expect(Engine.check(reply, intent: task).text.hasPrefix("Total: 15.5/20"))
}
