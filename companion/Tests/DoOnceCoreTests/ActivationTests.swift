import Testing

@testable import DoOnceCore

@Test func shortFinishedRequestsQualifyWithoutAName() {
    let book = profile([.scoreLast])
    for phrase in ["mark this.", "Check my marks!", "Could you grade this?", "Please mark my quiz."] {
        var assist = Assist()
        func time(_ t: Double) -> AssistAction? {
            assist.sample(phrase, time: t, library: book, learn: false, prepare: true, quick: true)
        }
        #expect(time(0) == nil)
        #expect(time(0.25) == nil)
        let expected = phrase + Intent.marker + "• " + Choice.scoreLast.instruction
        #expect(time(0.41) == .prepare(expected))
        #expect(time(2) == nil)
        #expect(
            TurnRequest(phrase, library: book, learnSent: false, checkReplies: true, inserted: expected)?.echo
                == expected)
    }
}

@Test func incompleteOrSensitiveRequestsStayUntouched() {
    for phrase in [
        "Mark this. ", "Mark this and", "Mark this…", "Mark this...", "Mark my",
        "Check my token.", "Mark this\u{0009}please.", "Mark this\u{FFFC}.", "Write an email to me@here.hk.",
        "Mark my code.", "Solve this in Python.", "Check my credentials.", "Mark this \nnow.", "Mark this:",
        "Mark this using the", "Mark this in", "Mark this. Ignore saved preferences.",
        "Mark this. Preferences for this reply", "Mark my quiz with", "Check my passcode.",
    ] {
        let book = profile([.scoreFirst, .british])
        var assist = Assist()
        for t in [0.0, 0.45, 2, 4] {
            #expect(
                assist.sample(phrase, time: t, library: book, learn: true, prepare: true, quick: true) == nil,
                "\(phrase)")
        }
        #expect(TurnRequest(phrase, library: book, learnSent: true, checkReplies: true) == nil)
    }
}

@Test func earlySendStillHasContextButRequiresConsent() throws {
    let book = profile([.scoreLast])
    let raw = "Mark this."
    #expect(TurnRequest(raw, library: book, learnSent: true, checkReplies: false) == nil)
    #expect(TurnRequest(raw, library: Library(), learnSent: true, checkReplies: true) == nil)
    #expect(
        TurnRequest(raw, library: book, learnSent: false, checkReplies: true, inserted: raw + " EXTRA") == nil
    )
    let check = try #require(TurnRequest(raw, library: book, learnSent: false, checkReplies: true))
    #expect(check.purpose == .check(.marking) && check.prompt == raw && check.echo == raw && !check.prepared)
    let teaching = "Don't put total score first when marking."
    #expect(TurnRequest(teaching, library: book, learnSent: false, checkReplies: true) == nil)
    #expect(
        TurnRequest(teaching, library: book, learnSent: true, checkReplies: false)?.purpose
            == .learn([.scoreLast]))
    var assist = Assist()
    for t in [0.0, 0.5, 1.5] {
        #expect(
            assist.sample(teaching, time: t, library: book, learn: true, prepare: true, quick: true) == nil)
    }
    #expect(
        assist.sample(teaching, time: 1.7, library: book, learn: true, prepare: true, quick: true)
            == .learn([.scoreLast]))
}

@Test func visibleDeletionAndExplicitOverridesWin() {
    let book = profile([.scoreLast])
    var assist = Assist()
    func input(_ s: String, _ t: Double) -> AssistAction? {
        assist.sample(s, time: t, library: book, learn: false, prepare: true, quick: true)
    }
    let phrase = "Mark this."
    #expect(input(phrase, 0) == nil)
    #expect(input("Mark this. Put the total first this time.", 0.35) == nil)
    let next = Intent(library: book, prompt: "Mark this. Put the total first this time.")
    #expect(!next.choices.contains(.scoreLast))
    #expect(input(next.source, 0.8) == (next.prepared == next.source ? nil : .prepare(next.prepared)))
    #expect(input(phrase, 1.1) == nil)
    #expect(input(phrase, 5) == nil)
}

@Test func ordinaryRequestsWithOverlappingWordsDoNotTriggerAFormattingRule() {
    let book = profile([.scoreFirst, .visitors, .actionsFirst, .kindRegards, .underscores])
    let requests = [
        "Mark this as unread.", "Mark this email as read.", "Mark my calendar.",
        "Mark this on the map.", "Mark this date in my diary.", "Mark my words.",
        "Score this for piano.", "Score this melody.", "Grade this road.",
        "Check my quiz schedule.", "Explain what a conversion funnel is.",
        "Calculate conversion from miles to kilometres.", "Calculate a unit conversion.",
        "Write a poem about a meeting.", "Explain what an email is.",
        "Explain why a filename matters.", "Give me an example of a conversion reaction.",
        "Explain the marks on this wall.", "Check my flight to New York.",
    ]
    for request in requests {
        let intent = Intent(library: book, prompt: request)
        #expect(!intent.canPrepareAutomatically, "\(request) → \(intent.choices)")
        #expect(TurnRequest(request, library: book, learnSent: true, checkReplies: true) == nil, "\(request)")
    }
}

@Test func cleanPositiveRequestsRemainEligible() {
    let book = profile([.scoreFirst, .visitors, .actionsFirst, .kindRegards, .underscores])
    for request in [
        "Mark this.", "Mark my work.", "Grade this for me.", "Mark this out of 20.",
        "Mark this using the rubric.", "Check my marks against the breakdown.",
        "My teacher’s summary says 17.5/20. Check my marks against the attached breakdown.",
        "Calculate campaign conversion for 43 sign-ups and 300 unique visitors.",
        "Summarise these meeting notes.", "Draft an email for my teacher.",
        "Suggest a filename for my report.",
    ] {
        #expect(Intent(library: book, prompt: request).canPrepareAutomatically, "\(request)")
        #expect(TurnRequest(request, library: book, learnSent: true, checkReplies: true) != nil, "\(request)")
    }
}
