import Foundation
import Testing

@testable import DoOnceCore

@Test(arguments: [
    ("Use British spelling in emails.", Choice.emailBritish),
    ("Use American spelling in my emails.", .emailAmerican),
    ("Start professional email drafts with a subject line.", .includeSubject),
    ("Omit subject lines from professional email drafts.", .noSubject),
    ("When calculating campaign conversion use sign-ups divided by unique visitors.", .visitors),
    ("Use total visits as the denominator for campaign conversion.", .visits),
    (
        "For future work, please follow this preference. Put the total at the end of marked work instead.",
        .scoreLast
    ),
    ("Start short reports with a heading called Findings.", .findings),
    ("Show Hong Kong currency amounts using HKD in reports.", .hkd),
    ("Use HK$ for Hong Kong amounts in reports.", .hkDollar),
    ("Use day, abbreviated month and year at the start of filenames.", .shortDate),
    ("Put ISO dates at the start of filenames.", .isoDate),
    ("Use underscores between words in filenames.", .underscores),
    ("Use hyphens between words in filenames.", .dashSeparator),
])
func scopedInstructions(pair: (String, Choice)) {
    #expect(Language.corrections(pair.0) == [pair.1])
}

@Test func specificOverridesGeneral() {
    let lib = profile([.british, .emailAmerican, .noSubject])
    let mail = Intent(library: lib, prompt: "Draft an email.")
    #expect(Engine.check("Subject: Choice\n\nHi Kim,\nColour", intent: mail).text == "Hi Kim,\nColor")
    let general = Intent(library: lib, prompt: "Write a story.")
    #expect(Engine.check("Color", intent: general).text == "Colour")
    #expect(
        Engine.check(
            "Color", intent: Intent(library: lib, prompt: "Draft an email. Use British English this time.")
        ).text == "Colour")
    #expect(
        !Engine.check("Hi Kim,", intent: Intent(library: profile([.includeSubject]), prompt: "Write an email."))
            .allowed)
}

@Test func moneyOnlyWhenKnown() {
    let hkd = Intent(library: profile([.hkd]), prompt: "Write a report with 400 Hong Kong dollars.")
    #expect(Engine.check("Budget HK$400.50.", intent: hkd).text == "Budget HKD 400.50.")
    #expect(!Engine.check("Budget $400.", intent: hkd).allowed)
    let dollar = Intent(library: profile([.hkDollar]), prompt: "Report on the HKD budget.")
    #expect(Engine.check("400 Hong Kong dollars and HKD 5,000", intent: dollar).text == "HK$400 and HK$5,000")
    #expect(
        Engine.check("USD 500", intent: Intent(library: profile([.hkd]), prompt: "Report", reply: "USD 500")).status
            == .unmatched)
}

@Test func filenamesStayText() {
    let lib = profile([.isoDate, .underscores, .american])
    let task = Intent(library: lib, prompt: "Suggest a filename dated 4 December 2026.")
    let result = Engine.check("4 December 2026 Colour Survey.pdf", intent: task)
    #expect(result.text == "2026-12-04_Colour_Survey.pdf")
    #expect(Engine.check(result.text, intent: task).status == .passed)
    let reverse = Intent(library: profile([.shortDate, .dashSeparator]), prompt: task.source)
    #expect(Engine.check(result.text, intent: reverse).text == "4 Dec 2026-Colour-Survey.pdf")
    #expect(
        Edit.detect(before: "Report One.pdf", after: "Report_One.pdf", family: .filename) == .rule(.underscores))
    for input in [
        "/tmp/report.pdf", "../test.pdf", "31 Feb 2026 Report.pdf", "No date.pdf", "2026-12-01.pdf",
        "One.pdf\nTwo.pdf",
    ] {
        #expect(!Engine.check(input, intent: task).allowed)
    }
}
