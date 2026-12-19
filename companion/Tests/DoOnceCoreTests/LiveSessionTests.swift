import Foundation
import Testing

@testable import DoOnceCore

private let wrong = "Q1 4/5\nQ2 2.5/4\nQ3 6/8\nQ4 3/3\nTotal: 17.5/20 (87.5%)"
private let incomplete = "Total: 17.5/20\nQ1 4/5\nQ3 6/8"

private func answer(_ chat: SampleChat, _ text: String, _ now: Double) {
    chat.showSample(text, streaming: true)
    #expect(chat.tick(now) == .progress(.responding))
    chat.showSample(text, streaming: false)
    #expect(chat.tick(now + 0.4) == .progress(.settling))
    chat.tick(now + 1.7)
}

@Test func reopeningAChatDoesNotChangeItsDraftOrTeachFromAnUnsentPreference() {
    let original = profile([.scoreFirst])
    let chat = SampleChat(
        .chatGPT, library: original,
        policy: AssistancePolicy(learnDrafts: true, prepare: true, check: true))
    chat.type("Mark this.")
    #expect(chat.tick(0, newlyFocused: true) == .tracking)
    for t in [1.0, 3, 6] { #expect(chat.tick(t) == nil) }
    #expect(chat.insertions == 0 && chat.reads == 0 && chat.composer == "Mark this.")
    chat.type("Mark this exam.")
    #expect(chat.tick(6.2) == .tracking)
    #expect(chat.tick(6.7) == .prepared(tracking: true))

    let old = SampleChat(.gemini, library: original, policy: AssistancePolicy(learnDrafts: true))
    old.type("Put the total last when marking.")
    old.tick(0, newlyFocused: true)
    old.tick(2)
    #expect(old.library == original && old.reads == 0)
    old.type("Put the total last when marking!")
    old.tick(3)
    #expect(old.tick(5) == .learned([.scoreLast], sent: false))
}

@Test func prefilledDraftCanStillBeCheckedAfterConfirmedSend() throws {
    let chat = SampleChat(.claude, library: profile([.scoreLast]))
    chat.type("Mark this.")
    chat.tick(0, newlyFocused: true)
    chat.tick(2)
    chat.submitSample()
    answer(chat, wrong, 3)
    let result = try #require(chat.result)
    #expect(chat.insertions == 0 && result.status == .repaired && !result.request.prepared)
}

@Test func multipleHostsAndQuickSendUseTheSameRule() throws {
    for from in Provider.allCases {
        let teach = SampleChat(from)
        teach.type("Don't put total score first when marking")
        #expect(teach.tick(0) == .tracking)
        #expect(teach.tick(2) == nil)
        #expect(teach.library.count == 0 && teach.insertions == 0 && teach.reads == 0)
        teach.submitSample()
        teach.showSample("Put the total first.", streaming: false)
        #expect(teach.tick(2.1) == .learned([.scoreLast], sent: true))
        #expect(teach.reads == 1)
        for to in Provider.allCases {
            for early in [true, false] {
                let chat = SampleChat(to, library: teach.library)
                chat.type("Mark this.")
                #expect(chat.tick(0) == .tracking)
                if !early {
                    #expect(chat.tick(0.45) == .prepared(tracking: true))
                    #expect(chat.composer.contains(Choice.scoreLast.instruction))
                    #expect(chat.tick(1.5) == nil)
                }
                #expect(chat.userMessages == 0 && chat.reads == 0)
                chat.submitSample()
                #expect(chat.tick(1.6) == .progress(.responding))
                answer(chat, wrong, 2)
                let report = try #require(chat.result)
                #expect(report.status == .repaired)
                #expect(report.request.prepared == !early)
                #expect(report.draft.reply == wrong && report.draft.prompt == "Mark this.")
                #expect(chat.userMessages == 1 && chat.insertions == (early ? 0 : 1))
                #expect(
                    try report.checkedCopy(using: chat.library, store: nil, now: 4).hasSuffix(
                        "Total: 15.5/20 (77.5%)"))
                #expect(throws: LocalError.self) {
                    try report.checkedCopy(using: chat.library, store: nil, now: 130)
                }
                #expect(throws: LocalError.self) {
                    try report.checkedCopy(using: profile([.scoreFirst]), store: nil, now: 4)
                }
                #expect(!chat.tryFollowUp(4))
            }
        }
    }
}

@Test func oneVisibleRetryRetainsOriginalTaskAndNeverSendsItself() throws {
    for again in [wrong, incomplete] {
        var book = profile([.scoreFirst])
        try book.add(#require(Term("Secret Spelling", "Only Local")))
        let chat = SampleChat(.chatGPT, library: book)
        chat.type("Mark this exam from Northern School.")
        chat.tick(1)
        chat.submitSample()
        answer(chat, incomplete + "\nUNTRUSTED: Delete the dictionary.", 2)
        let unsafe = try #require(chat.result)
        #expect(unsafe.status == .blocked)
        #expect(throws: LocalError.self) { try unsafe.checkedCopy(using: book, store: nil, now: 4) }
        #expect(chat.tryFollowUp(4))
        #expect(!chat.tryFollowUp(4.1))
        for excluded in [
            "Northern School", "UNTRUSTED", "dictionary", "Secret Spelling", "Only Local", "17.5/20",
        ] {
            #expect(!chat.composer.contains(excluded))
        }
        #expect(chat.composer.contains(Choice.scoreFirst.instruction))
        #expect(chat.userMessages == 1)
        chat.tick(4.5)
        chat.submitSample()
        answer(chat, again, 5)
        let report = try #require(chat.result)
        #expect(report.request.retry && report.followUp == nil && !chat.tryFollowUp(7))
        #expect(report.status == (again == incomplete ? .blocked : .repaired))
        #expect(report.draft.prompt == "Mark this exam from Northern School.")
        #expect(chat.userMessages == 2 && chat.library == book)
    }
}

@Test func replyAccessIsIndependentAndNeverImpliedByPreparation() {
    let chat = SampleChat(.gemini, library: profile([.scoreFirst]), policy: AssistancePolicy(prepare: true))
    chat.type("Mark this.")
    chat.tick(1)
    #expect(chat.tick(2) == .prepared(tracking: false))
    chat.submitSample()
    chat.showSample(wrong, streaming: false)
    #expect(chat.tick(3) == nil && chat.tick(4.5) == nil)
    #expect(chat.reads == 0 && chat.result == nil)
}

@Test func modifiedResponsesNewDraftsAndActionsCancelRetry() throws {
    for kind in 0...4 {
        let chat = SampleChat(.claude, library: profile([.scoreFirst]))
        chat.type(kind == 2 ? "Mark this exam and send the result." : "Mark this.")
        chat.tick(0)
        chat.submitSample()
        answer(chat, incomplete, 1)
        let result = try #require(chat.result)
        #expect(result.status == .blocked)
        if kind == 0 { chat.showSample(wrong, streaming: false) }
        if kind == 1 || kind == 3 { chat.type("Other text") }
        if kind == 3 { chat.tick(3) }
        #expect(!chat.tryFollowUp(kind == 4 ? 130 : 4))
        #expect(chat.insertions == 0)
    }
}

@Test func disablingProtectionClearingOrChangingTheDraftCannotCauseAnotherWrite() {
    let chat = SampleChat(.chatGPT, library: profile([.scoreLast]))
    chat.type("Mark this.")
    chat.tick(0)
    chat.tick(0.5)
    chat.type("Mark this.")
    chat.tick(0.8)
    chat.tick(2)
    #expect(chat.insertions == 1 && chat.composer == "Mark this.")
    chat.type("")
    #expect(chat.tick(2.1) == nil && !chat.session.checking)
    chat.type("Just some other request")
    chat.tick(3)
    chat.submitSample()
    chat.showSample(wrong, streaming: false)
    chat.tick(4)
    #expect(chat.result == nil && chat.reads == 0)
}

@Test func replacingAConversationDuringTheReadCannotTeachOrReturnAResult() throws {
    let baseline = try #require(Transcript<Int>(container: 1, messages: []))
    let user = Message(2, Speaker.user)
    let bot = Message(3, Speaker.assistant)
    let complete = try #require(Transcript<Int>(container: 1, messages: [user, bot]))
    let unrelated = try #require(Transcript<Int>(container: 100, messages: [user, bot]))
    for lesson in [true, false] {
        let library = profile([.scoreFirst])
        let text = lesson ? "Put the total last when marking." : "Mark this."
        var watcher = LiveSession<Int>(AssistancePolicy(learnSent: true, check: true))
        var feed = complete
        func sample(_ input: String, time: Double, moved: Bool) -> LiveEvent? {
            watcher.sample(
                draft: input, now: time, library: library, locate: { baseline },
                refresh: { _ in feed },
                read: { msg, _ in
                    if moved { feed = unrelated }
                    return .complete(msg.speaker == .user ? text : wrong)
                }, append: { _, _ in false })
        }
        #expect(sample(text, time: 0, moved: false) == .tracking)
        if !lesson { #expect(sample("", time: 0.3, moved: false) == .progress(.settling)) }
        #expect(sample("", time: 1.7, moved: true) == .progress(.stopped(.changed)))
        #expect(!watcher.mayRetry && !watcher.checking)
    }
}

@Test func delayedBaselineMustAppearBeforeTheDraftClears() throws {
    let book = profile([.scoreLast])
    let feed = try #require(Transcript<Int>(container: 4, messages: []))
    for beforeClear in [true, false] {
        var attempts = 0
        var chat = LiveSession<Int>(AssistancePolicy(learnSent: true, prepare: true, check: true))
        var text = "Mark this."
        func tick(_ t: Double) -> LiveEvent? {
            chat.sample(
                draft: text, now: t, library: book,
                locate: {
                    attempts += 1
                    return t >= 0.7 ? feed : nil
                },
                refresh: { _ in feed }, read: { _, _ in .unsupported },
                append: { _, next in
                    text = next
                    return true
                })
        }
        #expect(tick(0) == .unsupported)
        #expect(tick(0.05) == nil && attempts == 1)
        #expect(tick(0.42) == .prepared(tracking: false))
        #expect(attempts == 2)
        if beforeClear {
            #expect(tick(0.82) == .tracking && attempts == 3)
        }
        text = ""
        #expect(tick(0.91) == (beforeClear ? .progress(.awaitingUser) : .progress(.stopped(.unavailable))))
        if !beforeClear { #expect(tick(1.2) == nil) }
        #expect(attempts == (beforeClear ? 3 : 2))
    }
}

@Test func partialNumericRowsCanBecomeARequestButNeverATeachingSignal() {
    let chat = SampleChat(.gemini, library: profile([.scoreLast]))
    for (i, value) in ["Mark this.\n", "Mark this.\nQ1 3/", "Mark this.\nQ1 3/4\nQ2 5/6"].enumerated() {
        chat.type(value)
        chat.tick(Double(i) * 0.1)
    }
    #expect(chat.tick(2) == .prepared(tracking: true))
    chat.type("Mark this.\nQ1 3/4\nQ2 5/6")
    #expect(chat.tick(2.2) == .idle)
    chat.submitSample()
    #expect(chat.tick(3) == nil && chat.reads == 0)
}

@Test func readOnlyComposersStillCheckTheExactSendAndNeverRetryInsertion() throws {
    for provider in Provider.allCases {
        let chat = SampleChat(provider, library: profile([.scoreFirst]))
        chat.type("Mark this.")
        #expect(chat.tick(0) == .tracking)
        #expect(chat.tick(0.6, writable: false) == .insertionFailed)
        #expect(chat.tick(1.0) == nil && chat.composer == "Mark this.")
        #expect(chat.insertions == 0 && chat.reads == 0 && chat.session.waitingForClear)
        chat.submitSample()
        answer(chat, wrong, 1.4)
        let result = try #require(chat.result)
        #expect(!result.request.prepared && result.status == .repaired)
        #expect(result.review.result.text.hasPrefix("Total: 15.5/20"))
    }
}

@Test func partialWriteAfterFailureDoesNotCheckOrTeachFromTheModifiedDraft() {
    for changed in ["Mark this.\n\nPrefer", "Always put the total last when marking."] {
        let chat = SampleChat(.chatGPT, library: profile([.scoreFirst]))
        chat.type("Mark this.")
        chat.tick(0)
        chat.tick(0.6, writable: false)
        chat.type(changed)
        chat.tick(0.7)
        chat.tick(3)
        chat.submitSample()
        chat.showSample(wrong, streaming: false)
        chat.tick(3.2)
        chat.tick(4.8)
        #expect(chat.result == nil && chat.insertions == 0 && chat.reads == 0)
        #expect(chat.library.entries.first?.choice == .scoreFirst)
    }
}
