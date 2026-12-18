import Testing

@testable import DoOnceCore

@Test func arithmeticBoundToPrompt() {
    let task = "Q1 earned 1.5/3 and Q2 earned 2/4. Report my marks."
    let breakdown = Intent(library: profile([.questions, .scoreFirst]), prompt: task)
    let corrected = Engine.check("Total: 5/7", intent: breakdown)
    #expect(corrected.text == "Total: 3.5/7\nQ1: 1.5/3\nQ2: 2/4")
    #expect(!Engine.check("Q1: 1/3\nQ2: 2/4", intent: breakdown).allowed)
    #expect(!Engine.check("Total: 5/7\nFeedback: Good", intent: breakdown).allowed)
    let check = Intent(
        library: profile([.addition]), prompt: "I got 2.5/5 and 3/4. My total says 7/9. Review my result.")
    #expect(Engine.check("Total: 7/9", intent: check).text == "2.5 + 3 = 5.5\nTotal: 5.5/9")
    let ambiguous = Intent(
        library: profile([.addition]), prompt: "My total says 7/9. I got 2.5/5 and 3/4. Review my result.")
    #expect(!Engine.check("Total: 7/9", intent: ambiguous).allowed)
}

@Test func mathChecksRejectUnclearProblems() {
    for (request, rule, reply, expected) in [
        ("What is the square root of 72?", Choice.exactRoot, "8.49", "6√2"),
        ("What is the square root of 81?", .decimalRoot, "9", "9.00"),
        ("What is the square root of 2?", .exactRoot, "1.41", "√2"),
        ("Solve 3x - 2 = -6.", .solutionOnly, "x = 5", "x = -4/3"),
        ("Solve -2y + 4 = 8.", .rearrange, "y = 0", "-2y = 8 − 4 = 4\ny = -2"),
        (
            "Explain the area of a triangle.", .workedExample, "A = b × h / 2",
            "A = b × h / 2\nExample: 6 × 4 / 2 = 12 square units."
        ),
    ] {
        let intent = Intent(library: profile([rule]), prompt: request)
        let action = Engine.check(reply, intent: intent)
        #expect(action.text == expected)
        #expect(Engine.check(action.text, intent: intent).status == .passed)
    }
    for request in [
        "What is the square root of -4?", "What is the square root of 3.14?",
        "What is the square root of 99999999999999?", "Square root of 36 + 2?",
    ] {
        #expect(!Engine.check("2", intent: Intent(library: profile([.exactRoot]), prompt: request)).allowed)
    }
    for request in ["Solve 0x + 4 = 6", "Solve 2x + 4 = 7 and 3x + 4 = 6", "Solve 2x + 4 = 7.2"] {
        #expect(!Engine.check("x = 2", intent: Intent(library: profile([.solutionOnly]), prompt: request)).allowed)
    }
}

@Test func proposedListsOnly() {
    let lib = profile([.excludeSheets, .byType])
    let task = Intent(library: lib, prompt: "Propose a delivery structure for Deck.pptx, Data.xlsx and Notes.pdf.")
    let action = Engine.check("Deck.pptx\nData.xlsx\nNotes.pdf", intent: task)
    #expect(action.text == "PDF/Notes.pdf\nPPTX/Deck.pptx")
    #expect(Engine.check(action.text, intent: task).status == .passed)
    for raw in [
        "Unknown.pdf", "~/Documents/Notes.pdf", "Deck.pptx\nDeck.pptx", "Notes.pdf\nPlease send it.",
        "/tmp/Deck.pptx", "../Notes.pdf",
    ] {
        #expect(!Engine.check(raw, intent: task).allowed)
    }
    for prompt in [
        "Propose a delivery structure for ../Data.xlsx and Notes.pdf.",
        "Propose a delivery structure for My Notes.pdf and Deck.pptx.",
        "Propose a delivery structure for Notes.pdf and notes.pdf.",
        "Propose a delivery structure for App.exe and Notes.pdf.",
    ] {
        #expect(!Engine.check("Notes.pdf", intent: Intent(library: lib, prompt: prompt)).allowed)
    }
}
