import DoOnceCore
// Offline replay of the original handoff. This executable is never bundled with the app.
// Each pair names a supported setting and an independently expected response to a
// canned provider result. The original CSV stays unchanged. No provider is contacted.
import Foundation

struct Row: Decodable {
    let id: String
    let family: String
    let teach: String
    let reverse: String
    let probe: String
    let negativeProbe: String
}

struct Case {
    let choice: Choice
    let reply: String
    let expected: String
    init(_ choice: Choice, _ reply: String, _ expected: String) {
        self.choice = choice
        self.reply = reply
        self.expected = expected
    }
}

@main enum Measure {
    private static let cases: [String: [Case]] = [
        "mark.order": [
            Case(
                .scoreFirst, "Q1 4/5\nQ2 6/8\nQ3 5/7\nFeedback: Good.\nTotal: 17/20",
                "Total: 15/20\nQ1 4/5\nQ2 6/8\nQ3 5/7\nFeedback: Good."),
            Case(
                .scoreLast, "Total: 15/20\nQ1 4/5\nQ2 6/8\nQ3 5/7\nFeedback: Good.",
                "Q1 4/5\nQ2 6/8\nQ3 5/7\nFeedback: Good.\nTotal: 15/20"),
        ],
        "mark.breakdown": [
            Case(.questions, "Total: 6/8", "Q1: 2/3\nQ2: 4/5\nTotal: 6/8"),
            Case(.overall, "Q1: 2/3\nQ2: 4/5\nTotal: 6/8", "Total: 6/8"),
        ],
        "mark.check": [
            Case(.addition, "Total: 8/10", "4 + 3 = 7\nTotal: 7/10"),
            Case(.corrected, "4 + 3 = 7\nTotal: 7/10", "Total: 7/10"),
        ],
        "math.example": [
            Case(
                .workedExample, "I = P × r × t",
                "I = P × r × t\nExample: 200 × 0.05 × 3 = 30 in simple interest."),
            Case(
                .generalRule, "I = P × r × t\nExample: 200 × 0.05 × 3 = 30 in simple interest.",
                "I = P × r × t"),
        ],
        "math.form": [Case(.exactRoot, "7.07", "5√2"), Case(.decimalRoot, "5√2", "7.07")],
        "math.method": [
            Case(.rearrange, "x = 4", "2x = 14 − 4 = 10\nx = 5"),
            Case(.solutionOnly, "2x = 10\nx = 5", "x = 5"),
        ],
        "pack.folder": [
            Case(.byType, "Intro.pdf\nSummary.pptx", "PDF/Intro.pdf\nPPTX/Summary.pptx"),
            Case(.flat, "PDF/Intro.pdf\nPPTX/Summary.pptx", "Intro.pdf\nSummary.pptx"),
        ],
        "pack.working": [
            Case(.excludeSheets, "Results.pdf\nData.xlsx\nCover.pdf", "Results.pdf\nCover.pdf"),
            Case(.includeSheets, "Results.pdf\nCover.pdf", "Results.pdf\nData.xlsx\nCover.pdf"),
        ],
        "mark.format": [Case(.fraction, "80%", "12/15"), Case(.percentageOnly, "12/15", "80%")],
        "email.signoff": [
            Case(.kindRegards, "Hi Alex,\nBest,\nJ", "Hi Alex,\nKind regards,\nJ"),
            Case(.bestWishes, "Hi Alex,\nKind regards,\nJ", "Hi Alex,\nBest wishes,\nJ"),
        ],
        "email.subject": [
            Case(.includeSubject, "Subject: Call\nHi Jo,", "Subject: Call\nHi Jo,"),
            Case(.noSubject, "Subject: Call\nHi Jo,", "Hi Jo,"),
        ],
        "email.spelling": [
            Case(
                .emailBritish, "The center will organize a color survey.",
                "The centre will organise a colour survey."),
            Case(
                .emailAmerican, "The centre will organise a colour survey.",
                "The center will organize a color survey."),
        ],
        "notes.format": [
            Case(.bullets, "1. Kim will test.\n2. Pat will review.", "- Kim will test.\n- Pat will review."),
            Case(.paragraphs, "- Kim will test.\n- Pat will review.", "Kim will test.\n\nPat will review."),
        ],
        "notes.order": [
            Case(
                .actionsFirst, "Decisions\nApproved.\n\nAction items\nBook room.",
                "Action items\nBook room.\n\nDecisions\nApproved."),
            Case(
                .decisionsFirst, "Action items\nBook room.\n\nDecisions\nApproved.",
                "Decisions\nApproved.\n\nAction items\nBook room."),
        ],
        "report.heading": [
            Case(.findings, "# Results\n12 completed.", "# Findings\n12 completed."),
            Case(.results, "# Findings\n12 completed.", "# Results\n12 completed."),
        ],
        "report.precision": [
            Case(.reportOne, "Completed 67%.", "Completed 66.7%."),
            Case(.reportTwo, "Completed 66.7%.", "Completed 66.67%."),
        ],
        "report.definition": [Case(.visitors, "24%", "21.0%"), Case(.visits, "21.0%", "16.8%")],
        "report.currency": [
            Case(.hkd, "Budget HK$400.", "Budget HKD 400."),
            Case(.hkDollar, "Budget HKD 400.", "Budget HK$400."),
        ],
        "file.date": [
            Case(.isoDate, "4 December 2026 Report.pdf", "2026-12-04 Report.pdf"),
            Case(.shortDate, "2026-12-04 Report.pdf", "4 Dec 2026 Report.pdf"),
        ],
        "file.separator": [
            Case(.underscores, "Monthly Sales Report.pdf", "Monthly_Sales_Report.pdf"),
            Case(.dashSeparator, "Monthly_Sales_Report.pdf", "Monthly-Sales-Report.pdf"),
        ],
    ]

    // Exercise real matching before the checker has seen any answer. Each
    // example gets a normal send, a send before the preparation delay, and
    // an unrelated turn. These are fixtures, never provider success rates.
    static func activation(_ rows: [Row]) -> Bool {
        var taught = 0
        var ordinary = 0
        var inserted = 0
        var completed = 0
        var quick = 0
        var unwanted = 0
        var misses = [String: Int]()
        let providers = Provider.allCases
        for (i, row) in rows.enumerated() {
            guard let fixtures = cases[row.family] else { continue }
            var book = Library()
            for (j, fixture) in fixtures.enumerated() {
                let teach = SampleChat(providers[(i + j) % 3], library: book)
                teach.type(j == 0 ? row.teach : row.reverse)
                teach.tick(0)
                teach.submitSample()
                if teach.tick(0.05) == .learned([fixture.choice], sent: true) { taught += 1 }
                book = teach.library
                let destination = providers[(i + j + 1) % 3]
                let negative = SampleChat(destination, library: book)
                negative.type(row.negativeProbe)
                negative.tick(0)
                negative.tick(2)
                if negative.session.waitingForClear || negative.insertions != 0 || negative.library != book {
                    unwanted += 1
                }
                for fast in [false, true] {
                    let chat = SampleChat(destination, library: book)
                    chat.type(row.probe)
                    let active = chat.tick(0) == .tracking
                    if !fast {
                        if active { ordinary += 1 } else { misses[row.family, default: 0] += 1 }
                        chat.tick(1.9)
                        if chat.insertions == 1 && chat.composer.contains(fixture.choice.instruction) {
                            inserted += 1
                        }
                    }
                    let start = fast ? 0.05 : 2.0
                    chat.submitSample()
                    chat.showSample(fixture.reply, streaming: true)
                    chat.tick(start)
                    chat.showSample(fixture.reply, streaming: false)
                    chat.tick(start + 0.3)
                    chat.tick(start + 1.6)
                    if let result = chat.result, result.review.result.allowed,
                        result.review.result.text == fixture.expected
                    {
                        if fast && chat.insertions == 0 { quick += 1 } else if !fast { completed += 1 }
                    }
                }
            }
        }
        let n = rows.count * 2
        print(
            "Automatic fixture turns per condition: \(n). Taught \(taught), matched \(ordinary), inserted \(inserted), checked \(completed), checked after 50 ms send \(quick), unrelated activations \(unwanted)."
        )
        if !misses.isEmpty {
            print(
                "Missed families: "
                    + misses.keys.sorted().map { "\($0) \(misses[$0]!)" }.joined(separator: ", "))
        }
        return [taught, ordinary, inserted, completed, quick].allSatisfy { $0 == n } && unwanted == 0
    }
    static func main() throws {
        let data = try FileHandle.standardInput.readToEnd() ?? Data()
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let rows = try decoder.decode([Row].self, from: data)
        var passed = 0
        var falseActivations = 0
        var checked = 0
        var failures = [String]()
        var unsupported = Set<String>()
        for row in rows {
            guard let fixtures = cases[row.family] else {
                unsupported.insert(row.family)
                continue
            }
            var lib = Library()
            var ok = true
            for (phrase, fixture) in zip([row.teach, row.reverse], fixtures) {
                let parsed = Language.corrections(phrase)
                if parsed != [fixture.choice] {
                    failures.append("\(row.id) \(row.family) · correction \(fixture.choice.rawValue)")
                    ok = false
                    continue
                }
                lib.set(fixture.choice, origin: .instruction)
                let unrelated = Intent(library: lib, prompt: row.negativeProbe)
                if !unrelated.choices.isEmpty {
                    falseActivations += 1
                    ok = false
                }
                let request = Intent(library: lib, prompt: row.probe, reply: fixture.reply)
                let result = Engine.check(fixture.reply, intent: request)
                let again = Engine.check(result.text, intent: request)
                if request.choices != [fixture.choice] || !result.allowed || result.text != fixture.expected
                    || again.status != .passed
                {
                    failures.append("\(row.id) \(row.family) · response \(fixture.choice.rawValue)")
                    ok = false
                } else {
                    checked += 1
                }
            }
            if ok { passed += 1 }
        }
        print("Local fixture replay only. No AI clients, network calls or desktop trials.")
        print(
            "\(passed)/\(rows.count) rows verified across \(cases.count) covered families, \(checked) checked outputs, \(falseActivations) incorrect matches on unrelated tasks."
        )
        if !unsupported.isEmpty {
            print("Outside this check: " + unsupported.sorted().joined(separator: ", "))
        }
        for error in failures.prefix(12) { print(error) }
        let activated = activation(rows)
        let precision = ActivationCases.run()
        if passed != rows.filter({ cases[$0.family] != nil }).count || rows.count != 100
            || falseActivations != 0 || !activated || !precision
        {
            exit(EXIT_FAILURE)
        }
    }
}
