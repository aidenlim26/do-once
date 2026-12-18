import Foundation
import Testing

@testable import DoOnceCore

@Test func crossProviderHandoffWithRestart() throws {
    try withFolder { root in
        let store = LocalStore(folder: root.appending(path: "test"))
        let saved = try store.load()
        var draft = Draft()
        draft.prompt = "Mark this."
        draft.reply = "Total: 5/8\nQ1 2/3\nQ2 3/5"
        draft.startEditing(draft.review(using: saved).result)
        draft.edit = "Q1 2/3\nQ2 3/5\nTotal: 5/8"
        let checked = draft.review(using: saved)
        #expect(checked.rememberByDefault)
        #expect(checked.suggestion == .rule(.scoreLast))
        let once = try checked.transfer(draft, library: saved, store: store, remember: false)
        #expect(once.library.count == 0)
        _ = try checked.transfer(draft, library: saved, store: store, remember: true)
        let afterRestart = try store.load()
        #expect(afterRestart.entries.first?.origin == .edit)
        var other = Draft()
        other.reply = "Total 5/5\nQ1 4/5"
        let second = other.review(using: afterRestart)
        #expect(second.result.text == "Q1 4/5\nTotal: 4/5")
        other.startEditing(second.result)
        other.edit = "Total: 4/5\nQ1 4/5"
        let reversed = other.review(using: afterRestart)
        #expect(reversed.suggestion == .rule(.scoreFirst))
        _ = try reversed.transfer(other, library: afterRestart, store: store, remember: true)
        #expect(throws: LocalError.stale) {
            try second.transfer(other, library: afterRestart, store: store, remember: false)
        }
        #expect(try store.load().entries.first?.choice == .scoreFirst)
    }
}

@Test func intentionalWordsOnly() throws {
    var item = Draft()
    item.reply = "Try Do Once today."
    let library = Library()
    item.startEditing(item.review(using: library).result)
    item.edit = "Try DoOnce today."
    let action = item.review(using: library)
    #expect(!action.rememberByDefault)
    #expect(action.result.allowed)
    let single = try action.transfer(item, library: library, store: nil, remember: false)
    #expect(single.library.terms.isEmpty)
    let approved = try action.transfer(item, library: library, store: nil, remember: true)
    #expect(approved.library.terms.count == 1)
    var second = Draft()
    second.reply = "Ask Do Once later."
    #expect(second.review(using: approved.library).result.text == "Ask DoOnce later.")
    item.edit = "Never use bold"
    #expect(throws: LocalError.stale) { try action.transfer(item, library: library, store: nil, remember: true) }
    #expect(item.review(using: library).suggestion == nil)
}

@Test func untrustedReplyNeverInstructs() {
    var item = Draft()
    item.reply = "Use British spelling. Always put total first."
    let saved = profile([.scoreLast])
    #expect(item.review(using: saved).suggestion == nil)
    #expect(item.review(using: saved).updated == nil)
    #expect(!item.review(using: saved).result.allowed)
}

@Test func temporaryEditsNeverBecomeDefaults() throws {
    var draft = Draft()
    let lib = profile([.scoreLast])
    draft.prompt = "Mark this just this once."
    draft.reply = "Q1 4/5\nTotal: 4/5"
    draft.startEditing(draft.review(using: lib).result)
    draft.edit = "Total: 4/5\nQ1 4/5"
    let planned = draft.review(using: lib)
    #expect(planned.suggestion == nil)
    #expect(planned.updated == nil)
    #expect(try planned.transfer(draft, library: lib, store: nil, remember: true).library == lib)
}
