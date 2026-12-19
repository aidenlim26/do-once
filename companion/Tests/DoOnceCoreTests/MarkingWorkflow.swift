import Foundation
import Testing

@testable import DoOnceCore

private let table = """
    | Question | Marks |
    |---|---|
    | Q1 | 4/5 |
    | Q2 | 2.5/4 |
    | Q3 | 6/8 |
    | Q4 | 3/3 |

    Your teacher’s summary is 2 marks higher than the breakdown.

    **Feedback:** Focus on Q2 and Q3, where you lost 3.5 of your 4.5 marks.
    """
private let total = "Total: 15.5/20 (77.5%)"

@Test(arguments: [Choice.scoreFirst, Choice.scoreLast])
func moveTotalAroundMarkdown(placement: Choice) throws {
    try withFolder { folder in
        let disk = LocalStore(folder: folder.appending(path: "New dictionary"))
        var original = try disk.load()
        let previous = original
        original.set(placement == .scoreFirst ? .scoreLast : .scoreFirst)
        let saved = try disk.save(original, replacing: previous)
        var draft = Draft()
        draft.reply = "**Total: 17.5/20 (87.5%)**\n\n" + table
        let before = draft.review(using: saved)
        #expect(before.result.allowed)
        draft.startEditing(before.result)
        let moved = placement == .scoreFirst ? total + "\n\n" + table : table + "\n\n" + total
        draft.edit = moved
        let review = draft.review(using: saved)
        try #require(review.suggestion == .rule(placement))
        #expect(review.result.text == moved)
        _ = try review.transfer(draft, library: saved, store: disk, remember: true)
        let reloaded = try disk.load()
        #expect(reloaded.entries.first?.origin == .edit)
        #expect(reloaded.entries.first?.choice == placement)
        draft.stopEditing()
        #expect(draft.review(using: reloaded).result.text == moved)
        // Moving a number AND changing feedback must not teach an unrelated preference.
        let altered = moved.replacingOccurrences(of: "Focus", with: "Work")
        #expect(Edit.detect(before: before.result.text, after: altered, family: .marking) == nil)
    }
}

@Test func sourceRowsEndingInPunctuation() {
    let lib = profile([.scoreLast])
    for end in [".", "!", "?", ". Thanks.", ""] {
        let task = Intent(library: lib, prompt: "Mark this. Q1 4/5, Q2 2.5/4" + end)
        #expect(Engine.check("Q1 4/5\nQ2 2.5/4", intent: task).text == "Q1 4/5\nQ2 2.5/4\nTotal: 6.5/9")
        #expect(!Engine.check("Q1 4/5", intent: task).allowed)
    }
}

@Test func rejectExtraMalformedSourceRow() {
    let lib = profile([.scoreFirst])
    for row in ["Q2 4/5.7728", "Q2 4/5/2", "Q2 9/10..5", "Q2 5/?", "Q2 -1/3", "Q2 4/0"] {
        let task = Intent(library: lib, prompt: "Mark this. Q1 2/3, " + row)
        #expect(!Engine.check("Q1 2/3", intent: task).allowed, Comment(rawValue: row))
    }
}

@Test func unrelatedChangesNeverTeachFromTable() {
    let changed = table.replacingOccurrences(of: "Q2 | 2.5/4", with: "Q2 | 3/4")
    #expect(
        Edit.detect(before: total + "\n\n" + table, after: changed + "\n\n" + total, family: .marking) == nil)
    #expect(
        Edit.detect(
            before: total + "\n\n" + table, after: table + "\n" + total + "\n" + total, family: .marking)
            == nil)
}

@Test func explainTheExactRowToReviewWithoutQuotingTheMarks() {
    let library = profile([.scoreLast])
    let task = Intent(library: library, prompt: "Mark this. Q1 4/5, Q2 2.5/4.")
    for (reply, reason) in [
        ("Q1 4/5\nQ3 1/2", "Expected Q2 before Q3"),
        ("Q1 4/5\nQ1 2/4", "Q1 appears twice"),
        ("Q1 6/5", "Check Q1"),
        ("Q1 4/5", "task includes Q2"),
        ("Q1 4/5\nQ2 2/4", "Q2 differs"),
        ("Q1 4/5\nQ2 2.5/4\nQ3 1/2", "includes Q3 without a matching row"),
    ] {
        let result = Engine.check(reply, intent: task)
        #expect(result.status == .blocked && !result.allowed && result.text == reply)
        #expect(result.issue?.contains(reason) == true && result.issue?.contains("/") == false)
    }
}

// A separate integer oracle generates inputs, expected sums and corrupt
// variants without reading the handoff corpus or using the app's parser.
@Test func generatedMarkBreakdowns() {
    for seed in 1...120 {
        let table = seed % 3 == 0
        let first = seed.isMultiple(of: 2)
        let saved = profile([first ? .scoreFirst : .scoreLast])
        var rows = table ? ["| Question | Marks |", "|---|---|"] : []
        var earned = 0
        var possible = 0
        for q in 1...(3 + seed % 13) {
            let max = 1 + (seed * 11 + q * 7) % 29
            let points = (seed * 17 + q * q) % (max + 1)
            earned += points
            possible += max
            rows.append(table ? "| Q\(q) | \(points)/\(max) |" : "Q\(q) \(points)/\(max)")
        }
        let wrong = "Total: \(earned + 1)/\(possible)"
        let body = rows.joined(separator: "\n")
        let original = wrong + "\n" + body + "\n" + wrong
        let target = "Total: \(earned)/\(possible)"
        let separator = table ? "\n\n" : "\n"
        let expected = first ? target + separator + body : body + separator + target
        let task = Intent(library: saved, prompt: "", reply: original)
        let result = Engine.check(original, intent: task)
        #expect(result.allowed && result.text == expected)
        #expect(Engine.check(result.text, intent: task).status == .passed)
        #expect(!Engine.check(original.replacingOccurrences(of: "Q2 ", with: "Q1 "), intent: task).allowed)
    }
}

@Test func markingRecomputesRowPercentagesWithoutTouchingFeedback() {
    let task = Intent(library: profile([.scoreFirst]), prompt: "Mark this.")
    let reply = """
        | Question | Marks | Percentage |
        |---|---|---|
        | Q1 | 7/8 | 85.2% |
        | Q2 | 3.5/5 | 7% |
        | Q3 | 4/6 | **66.66%** |
        | Q4 | 5/6 | 83.3% |
        | Total | 21/25 | 84% |
        Feedback: Aim for 85.2% next time.
        """
    let corrected = Engine.check(reply, intent: task)
    #expect(corrected.status == .repaired)
    #expect(corrected.text.contains("| Q1 | 7/8 | 87.5% |"))
    #expect(corrected.text.contains("| Q2 | 3.5/5 | 70% |"))
    #expect(corrected.text.contains("| Q3 | 4/6 | **66.67%** |"))
    #expect(corrected.text.hasPrefix("Total: 19.5/25 (78%)"))
    #expect(corrected.text.hasSuffix("Aim for 85.2% next time."))
    #expect(Engine.check(corrected.text, intent: task).status == .passed)
    #expect(!Engine.check("Q1 1/2 (50.0001%)", intent: task).allowed)
}
