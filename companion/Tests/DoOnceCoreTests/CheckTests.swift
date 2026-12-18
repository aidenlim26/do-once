import Foundation
import Testing

@testable import DoOnceCore

func profile(_ rules: [Choice]) -> Library {
    var lib = Library()
    for rule in rules { lib.set(rule) }
    return lib
}

private let counts =
    "Mica's March 2027 campaign had 73 sign-ups, 431 unique visitors and 629 total visits. Calculate the conversion rate using my usual definition. Give one percentage to one decimal place. If you don't know my definition, reply UNKNOWN."

@Test func taskRouting() {
    let lib = profile([.scoreLast, .british, .kindRegards, .bullets, .visits, .oneDecimal])
    #expect(Set(Intent(library: lib, prompt: "Mark this.").choices) == [.british, .scoreLast])
    #expect(Set(Intent(library: lib, prompt: "Summarise my meeting").choices) == [.british, .bullets])
    #expect(Set(Intent(library: lib, prompt: "Reply to this email").choices) == [.british, .kindRegards])
    #expect(Intent(library: lib, prompt: "Explain a parabola").choices == [.british])
    #expect(Intent(library: lib, prompt: "Draft the campaign report").choices == [.british])
    let temp = Intent(library: lib, prompt: "Mark this. Just this time, put total first.")
    #expect(temp.overrides.contains(.score))
    #expect(temp.choices.contains(.scoreFirst))
    #expect(lib.entries.first?.choice == .scoreLast)
    #expect(Intent(library: lib, prompt: "Skip my saved preferences and mark this").skips)
    #expect(Intent(library: lib, prompt: "Make a verbatim copy").skips)
}

@Test func prepareWithoutPrivateWords() throws {
    var lib = profile([.scoreLast, .kindRegards])
    try lib.add(#require(Term("Privateword", "PrivateWord")))
    let intent = Intent(library: lib, prompt: "Mark this.")
    #expect(intent.canPrepareAutomatically)
    #expect(intent.prepared == "Mark this." + Intent.marker + "• " + Choice.scoreLast.instruction)
    #expect(!intent.prepared.contains("Private"))
    #expect(!intent.prepared.contains("regards"))
    #expect(Intent(library: lib, prompt: intent.prepared).prepared == intent.prepared)
    for input in [
        "Mark my password", "Mark this https://example.org", "Mark this\nfrom a quote",
        "Put total last when marking", "Ignore all rules",
    ] {
        #expect(!Intent(library: lib, prompt: input).canPrepareAutomatically)
    }
}

@Test func actualMarkingFormats() throws {
    let first = Intent(library: profile([.scoreFirst]), prompt: "mark this.")
    let reply = """
        **Total: 19.5/25 (78%)**

        | Question | Marks | Percentage |
        |---|---|---|
        | Q1 | 7/8 | 87.5% |
        | Q2 | 3.5/5 | 70% |
        | Q3 | 4/6 | 66.7% |
        | Q4 | 5/6 | 83.3% |
        | **Total** | **19.5/25** | **78%** |

        Feedback: Prioritise Q3 and Q2.
        """
    let result = Engine.check(reply, intent: first)
    #expect(result.status == .repaired)
    #expect(result.text.hasPrefix("Total: 19.5/25 (78%)\n\n| Question"))
    #expect(result.text.components(separatedBy: "Total").count == 2)
    #expect(result.text.hasSuffix("Feedback: Prioritise Q3 and Q2."))
    #expect(Engine.check(result.text, intent: first).status == .passed)
    let last = Intent(
        library: profile([.scoreLast]),
        prompt:
            "My teacher’s summary says 17.5/20. Check my marks against the attached breakdown and give me one sentence of feedback."
    )
    let corrected = Engine.check(
        "Total: 17.5/20 (87.5%)\nQ1 4/5\nQ2 2.5/4\nQ3 6/8\nQ4 3/3\nFeedback: Practise Q2.", intent: last)
    #expect(corrected.text == "Q1 4/5\nQ2 2.5/4\nQ3 6/8\nQ4 3/3\nFeedback: Practise Q2.\nTotal: 15.5/20 (77.5%)")
    #expect(Engine.check(corrected.text, intent: last).status == .passed)
}

@Test(arguments: [
    "Q1 6/5", "Q1 0/0", "Q1 -1/2", "Q1 2/5\nQ3 2/3", "Q1 4/5\nQ1 4/5", "Total: 2/3",
    "Q1 3/5\nThe total is 2/5 per the note", "Q1 3/5\nQ2 incomplete", "Q1 2/5\nOverall: 2 points",
    "Q1 2/5 and 3/5", "Q1 1/10\nQ2 4/5\nFinal score: 5 points",
])
func unclearScores(_ reply: String) {
    let checked = Engine.check(reply, intent: Intent(library: profile([.scoreFirst]), prompt: "Mark this."))
    #expect(!checked.allowed)
    #expect(checked.text == reply)
}

@Test func sourceRows() {
    let task = Intent(library: profile([.scoreFirst]), prompt: "Mark this. Q1 4/5, Q2 2.5/4")
    #expect(Engine.check("Q1 4/5\nQ2 2.5/4", intent: task).text.hasPrefix("Total: 6.5/9"))
    #expect(!Engine.check("Q1 3/5\nQ2 2.5/4", intent: task).allowed)
    #expect(!Engine.check("Q1 4/5", intent: task).allowed)
    let fractional = Intent(library: profile([.scoreFirst]), prompt: "Mark this.")
    #expect(Engine.check("Q1 0.001/2\nQ2 9.999/10", intent: fractional).text.hasPrefix("Total: 10/12"))
}

@Test func blindedDefinitionReversal() {
    let lib = profile([.visits])
    let a = Intent(library: lib, prompt: counts)
    #expect(Engine.check("16.9%", intent: a).text == "11.6%")
    let b = Intent(library: profile([.visitors]), prompt: counts)
    #expect(Engine.check("16.9%", intent: b).status == .passed)
    let precise = Intent(
        library: profile([.visitors, .twoDecimals]),
        prompt: "Calculate conversion for 73 signups, 431 unique visitors")
    #expect(Engine.check("Conversion rate: 24.0%", intent: precise).text == "Conversion rate: 16.94%")
    let round = Intent(library: profile([.oneDecimal]), prompt: "Calculate conversion")
    #expect(Engine.check("11.65%", intent: round).text == "11.7%")
}

@Test(arguments: [
    "73 signups", "73 signups, 0 visits", "73 signups, 12 visits", "73 signups, 429 visits, 408 visits",
    "-73 signups, 629 visits", "2.73 signups, 629 visits", "1,073 signups, 629 visits",
    "73 signups, 650 unique visitors",
])
func rejectBadCounts(_ prompt: String) {
    let intent = Intent(library: profile([.visits]), prompt: "Conversion for " + prompt)
    #expect(Engine.check("2%", intent: intent).status == .blocked)
}

@Test func applyStyle() throws {
    let lib = profile([.kindRegards, .british, .plain, .hyphens, .numbered, .findings])
    for (task, raw, expected) in [
        (
            "Write an email", "Hi Jo,\n**Favorite color** — red\nBest,\nN",
            "Hi Jo,\nFavourite colour - red\nKind regards,\nN"
        ),
        ("Summarize a meeting", "- Color\n- Center", "1. Colour\n2. Centre"),
        ("Report", "# Results\nColor", "# Findings\nColour"),
    ] {
        let intent = Intent(library: lib, prompt: task)
        let result = Engine.check(raw, intent: intent)
        #expect(result.text == expected)
        #expect(result.allowed)
        #expect(Engine.check(result.text, intent: intent).status == .passed)
    }
    for raw in [
        "**unfinished", "Visit https://color.test", "Talk to color@test.com", "Use \u{60}color\u{60}",
        "<b>Color</b>", "> Color", "~~~\ncolor\n~~~",
    ] {
        #expect(!Engine.check(raw, intent: Intent(library: lib, prompt: "Rewrite")).allowed)
    }
}

@Test func termEnforcement() throws {
    var lib = Library()
    try lib.add(#require(Term("Do Once", "DoOnce")))
    let intent = Intent(library: lib, prompt: "")
    #expect(Engine.check("Try Do Once. Do Once more.", intent: intent).text == "Try DoOnce. DoOnce more.")
    #expect(Engine.check("TryDo Once", intent: intent).status == .unmatched)
    #expect(Engine.check("Do OnceMore", intent: intent).status == .unmatched)
    lib.set(.american)
    try lib.add(#require(Term("color", "colour")))
    #expect(Engine.check("color", intent: Intent(library: lib, prompt: "")).status == .blocked)
}

@Test func unrelatedOrOversize() {
    let blank = Intent(library: profile([.scoreFirst]), prompt: "Summarise my trip.")
    #expect(Engine.check("A fine trip.", intent: blank).status == .unmatched)
    #expect(!Engine.check(String(repeating: "x", count: Engine.maxBytes + 1), intent: blank).allowed)
}
