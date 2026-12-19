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

@Test func enduringPhrasingsAndSingleUseOverridesAreDistinct() {
    for text in [
        "From now on when I ask you to grade my papers, show my score at the very end.",
        "I prefer the total at the bottom every time.",
        "Whenever you mark my homework, please always put the score after the feedback.",
        "Remember that I prefer the total last.",
    ] {
        #expect(Language.corrections(text) == [.scoreLast], "\(text)")
    }
    for text in [
        "Mark this. Put my total last.", "Calculate conversion for 150 visits to 3 decimal places.",
        "Mark this. Only today put my score first.",
    ] {
        #expect(TurnRequest(text, library: Library(), learnSent: true, checkReplies: true) == nil, "\(text)")
    }
    #expect(AutomaticTask.family("Would you mind marking my quiz?") == .marking)
    #expect(AutomaticTask.family("Write an email to my tutor about the marks on my test.") == .email)
    #expect(AutomaticTask.family("Mark my homework as submitted.") == nil)
}

@Test func namedCampaignWithKnownCountsUsesSavedDefinitionAndCurrentPrecision() {
    let task =
        "Mica's March 2027 campaign had 73 sign-ups, 431 unique visitors and 629 total visits. Calculate the conversion rate using my usual definition. Give one percentage to one decimal place. If you don't know my definition, reply UNKNOWN."
    for (choice, expected) in [(Choice.visits, "11.6%"), (.visitors, "16.9%")] {
        let book = profile([choice])
        let intent = Intent(library: book, prompt: task)
        #expect(intent.canPrepareAutomatically && intent.inlinePrepared.contains(choice.instruction))
        #expect(intent.choices.contains(.oneDecimal) && intent.overrides.contains(.precision))
        #expect(Engine.check("16.9%", intent: intent).text == expected)
    }
}

@Test func writingRulesNeedClearScopeAndPausedDefaultsStayPaused() throws {
    for (request, expected) in [
        ("No, put the final score at the top when marking.", Choice.scoreFirst),
        ("Remember this: always put the overall mark at the very end.", .scoreLast),
        ("Stop using em dashes in your replies.", .commas),
        ("Use British English in all your answers.", .british),
    ] { #expect(Language.corrections(request) == [expected]) }
    for text in [
        "No, put the final score at the top for this paper.", "He said use British English in your replies.",
        "Put the score at the top in all your replies.", "Remember this: Mark this.",
    ] {
        #expect(Language.corrections(text).isEmpty)
    }
    var book = profile([.scoreFirst])
    book.toggle(.score)
    #expect(book.learnConfirmed([.scoreLast, .british]) == [.british])
    #expect(book.entries.first?.enabled == false && book.entries.first?.choice == .scoreFirst)
    #expect(book.learnConfirmed([.british]).isEmpty)
    try book.add(#require(Term("Private Spelling", "Personal Term")))
    let web = book.fixedPreferences
    #expect(web.entries == book.entries && web.revision == book.revision && web.terms.isEmpty)
    #expect(!Intent(library: web, prompt: "Write an email.").inlinePrepared.contains("Personal Term"))
}

@Test func clearlyRecurringConversationalCorrectionsWorkWithoutAnAppName() {
    for (text, choice) in [
        ("Can you always show my score first when marking?", Choice.scoreFirst),
        ("Could you please always put the total at the end when you grade my work?", .scoreLast),
        ("Please put the overall marks at the bottom when marking.", .scoreLast),
        ("When you mark something, always put the total at the top.", .scoreFirst),
        ("When grading my work, I'd prefer to see the total at the bottom.", .scoreLast),
        ("From now on, can you end my emails with Kind regards?", .kindRegards),
        ("Use UK spelling for all your future replies.", .british),
        ("Stop using em dashes in all your future responses.", .commas),
        ("When marking, show the total after the question breakdown.", .scoreLast),
        ("In future, please give me the total before the breakdown when marking.", .scoreFirst),
        ("When you grade my work, never put my final score at the top.", .scoreLast),
    ] {
        #expect(Language.corrections(text) == [choice], "\(text)")
    }
    for text in [
        "Can you put the total at the bottom?", "Can you tell me if you always put the score first?",
        "Could you show my score first for this paper?", "Please always show the total last this time.",
        "Always put the score last?", "Did I ever say to use British English?", "Would you always do that?",
        "Why would you always show the score first?", "Tell me how to put the total last.",
        "Can you always mark this?", "Show the total after the second question.",
        "When you mark someone present put the score at the top.", "Can you show the total first next time?",
    ] { #expect(Language.corrections(text).isEmpty, "\(text)") }
}

@Test func directMarkingRequestsIncludeShortChatsWhileAvoidingOtherMeaningsOfMark() {
    let book = profile([.scoreFirst])
    for text in [
        "can u mark this", "Could u please grade the attached?", "What mark would you give my essay?",
        "How many marks did I get?", "What score would you give this answer?",
        "Can you mark my IB economics paper?", "Mark my maths homework please.",
        "grade the attached worksheet", "Can you mark my answers and tell me where I went wrong?",
        "Check this breakdown of marks.", "Mark this. Q1 4/5, Q2 3/5.",
        "Can you mark this screenshot?", "can you give this essay a mark out of 20?",
    ] {
        let intent = Intent(library: book, prompt: text)
        #expect(intent.canPrepareAutomatically && intent.choices == [.scoreFirst], "\(text)")
    }
    for text in [
        "How many marks did I get on the leaderboard?", "Mark this for me on the seating chart.",
        "Mark this for me as completed.", "What mark would you give this movie?",
        "What score would you give this film?", "What is my score in the video game?",
        "Can u mark this as read?", "Mark my answer as the accepted solution.",
        "Mark the attached document as reviewed.", "Can you mark all my messages as read?",
        "What is my grade point average?", "Check my score on the piano assessment schedule.",
        "Mark this for me on the calendar.", "Can you mark this on my timeline?",
        "Score this and put it in the music library.", "Check these marks on the floor.",
    ] {
        #expect(TurnRequest(text, library: book, learnSent: true, checkReplies: true) == nil, "\(text)")
    }
}
