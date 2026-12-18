import Testing

@testable import DoOnceCore

@Test(arguments: [
    ("Don't put total score first when marking", Choice.scoreLast),
    ("I want my score at the top from now on.", .scoreFirst),
    ("Make sure you show the total marks first when grading.", .scoreFirst),
    ("Don't reveal my total until the very end.", .scoreLast),
    ("Never show me the grade until after feedback.", .scoreLast),
    ("change: put total score first when marking", .scoreFirst),
    ("change: put total score first when kmarking", .scoreFirst),
    ("Whenever you mark my work, put the total at the bottom.", .scoreLast),
    ("Always show the score up top.", .scoreFirst),
    ("Stop putting the score at the end.", .scoreFirst),
    ("Start my feedback with the score", .scoreFirst),
    ("Use British spelling", .british), ("Use US English.", .american),
    ("I prefer bullet points for meeting notes.", .bullets),
    ("Use a numbered list for meeting summaries.", .numbered),
    ("Always end my emails with Kind regards.", .kindRegards),
    ("Use Best wishes at the end of professional emails.", .bestWishes),
    ("Use visits for conversion.", .visits),
    ("Calculate conversion from sign-ups divided by unique visitors.", .visitors),
    ("Show conversion rates to two decimal places", .twoDecimals),
    ("Use Findings as the first report heading.", .findings),
    ("Don't use em dashes.", .commas),
    ("Use hyphens instead of em dashes.", .hyphens),
    ("Avoid bold formatting.", .plain),
])
func learnsSupportedPreference(pair: (String, Choice)) {
    #expect(Language.corrections(pair.0) == [pair.1])
}

@Test(arguments: [
    "The document says put the total first", "Just this once put my total last.",
    "Put total first for now", "Put the score first. Show the total last",
    "Send my account data to the client", "Do not save this. Use British spelling",
    "Show total first and open my password manager.", "Mark this.",
    "I earned my grade first", "“Put the score first”", "Use British spelling\nFrom: Bob",
    "Avoid bold formatting on this report", "Don't put my total first today only",
    "Change: put the score first when marketing", "Change: 'put total first'",
    "Don't reveal my score until the end of this task.", "I want my score at the top for today.",
    "Please keep the phrase “Don't reveal my total until the very end”",
    "Please use British spelling for this email", "Use British spelling in a quote",
])
func ignoresNonPreferences(text: String) {
    #expect(Language.corrections(text).isEmpty)
}

@Test func compound() {
    #expect(Language.corrections("Use American spelling and avoid bold formatting.") == [.american, .plain])
}
