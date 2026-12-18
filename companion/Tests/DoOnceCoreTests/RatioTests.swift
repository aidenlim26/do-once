import Testing

@testable import DoOnceCore

@Test func simpleScoresUseSource() {
    let prompt = "I earned 12 marks out of 15. Report my score."
    for (rule, expected) in [(Choice.fraction, "12/15"), (.percentageOnly, "80%")] {
        let request = Intent(library: profile([.scoreLast, rule]), prompt: prompt)
        let fixed = Engine.check("Score: 11/15 (73.3%)", intent: request)
        #expect(fixed.text == expected)
        #expect(Engine.check(expected, intent: request).status == .passed)
        #expect(!Engine.check("Score: 11/15. What next?", intent: request).allowed)
    }
}

@Test func reportPrecisionUsesSource() {
    let prompt = "Write a progress report giving the completion rate for 2 out of 3 tasks."
    for (rule, expected) in [(Choice.reportOne, "66.7%"), (.reportTwo, "66.67%")] {
        let request = Intent(library: profile([rule]), prompt: prompt)
        let fixed = Engine.check("Completed: 65%", intent: request)
        #expect(fixed.text == "Completed: " + expected)
        #expect(Engine.check(fixed.text, intent: request).status == .passed)
        #expect(!Engine.check("90% and 70%", intent: request).allowed)
    }
    for bad in ["-2 out of 3", "3 out of 0", "1 out of 1 and 2 out of 3", "3.2 out of 4"] {
        let request = Intent(library: profile([.reportOne]), prompt: "Report " + bad)
        #expect(!Engine.check("Completed: 65%", intent: request).allowed)
    }
}

@Test func sectionsPreserveNotes() {
    let task = "Summarise the meeting."
    let original = "Decisions\n- Launch in June.\n\nAction items\n- Finalise slides.\n- Share agenda."
    let result = "Action items\n- Finalise slides.\n- Share agenda.\n\nDecisions\n- Launch in June."
    let request = Intent(library: profile([.actionsFirst, .bullets]), prompt: task)
    #expect(Engine.check(original, intent: request).text == result)
    #expect(Edit.detect(before: original, after: result, family: .meeting) == .rule(.actionsFirst))
    let reverse = Intent(library: profile([.decisionsFirst, .paragraphs]), prompt: task)
    #expect(
        Engine.check(result, intent: reverse).text
            == "Decisions\nLaunch in June.\n\nAction items\nFinalise slides.\n\nShare agenda.")
    #expect(!Engine.check("Decisions\n- First\nDecisions\n- Second", intent: request).allowed)
}
