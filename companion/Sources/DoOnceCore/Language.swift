import Foundation

public enum Language {
    // Direct, closed statements only. Never call this parser on a provider response.
    public static func corrections(_ text: String) -> [Choice] {
        guard text.utf8.count <= 600, !text.isEmpty,
            !text.contains(where: { $0.isNewline }),
            !text.matches(#"["“”‘`<>]"#)
        else { return [] }
        var normal = normalize(text).trimmingCharacters(in: CharacterSet(charactersIn: ".! "))
        guard !temporary(normal) else { return [] }
        // A question needs a clear standing instruction. “Can you put the
        // total first?” alone could just be about this answer.
        if normal.contains("?") {
            let recurrence = #"(?:always|from now on,?|in (?:the )?future,?|going forward,?) "#
            let question = #"(?:(?:can|could|would|will) you (?:please )?)"#
            guard
                let match = normal.groups(
                    "^(?:" + question + recurrence + "|" + recurrence + question + #")([^?]+)\?$"#
                ).first
            else { return [] }
            normal = match[1]
        }
        let lead = normal.replacingPattern(
            #"^(?:my preference is the following|for future work, please follow this preference|here is how i want you to handle this going forward|i want you to keep doing the following)\.\s+"#,
            "")
        if let single = statement(lead) { return [single] }
        let clauses = lead.replacingPattern(
            #"[;.!]+\s*|,? and (?=use |show |put |avoid |remove |never )"#, "\n"
        )
        .components(separatedBy: "\n")
        guard clauses.count <= 6 else { return [] }
        var list: [Choice] = []
        for part in clauses {
            guard let choice = statement(part.trimmed) else { return [] }
            if let match = list.first(where: { $0.topic == choice.topic }) {
                guard match == choice else { return [] }
            } else {
                list.append(choice)
            }
        }
        return list
    }

    /// User-authored corrections can propose a word pair. They never commit one.
    public static func replacement(_ text: String) -> Term? {
        guard text.utf8.count <= 140, !text.contains(where: \.isNewline),
            !temporary(normalize(text)), corrections(text).isEmpty
        else { return nil }
        let direct = text.trimmed.trimmingCharacters(in: CharacterSet(charactersIn: ".!"))
        let phrase = #"([\p{L}\p{M}’' -]{2,40}?)"#
        let start = #"(?i)^(?:(?:please|always|from now on,?) )?"#
        let patterns = [
            (start + #"(?:spell|write|replace) "# + phrase + #" (?:as|with) "# + phrase + "$", false),
            (start + phrase + #" should be "# + phrase + "$", false),
            (start + #"use "# + phrase + #" instead of "# + phrase + "$", true),
            (start + #"(?:it's|it’s|it is) "# + phrase + #", not "# + phrase + "$", true),
        ]
        for (pattern, reverse) in patterns {
            guard let pair = direct.groups(pattern).first else { continue }
            guard let term = Term(pair[reverse ? 2 : 1], pair[reverse ? 1 : 2]),
                !normalize(direct).matches(
                    #"\b(?:password|passcode|secret|api key|token|login|email address|pin)\b"#)
            else { continue }
            return term
        }
        return nil
    }

    static func normalize(_ text: String) -> String {
        text.lowercased().replacingOccurrences(of: "’", with: "'").replacingPattern(#"\s+"#, " ").trimmed
    }

    static func temporary(_ text: String) -> Bool {
        text.matches(
            #"\b(just (this|for)|this (time|one|once|task|email|draft|paper|assessment|report|reply|answer)|for (now|today|this)|temporar(il)?y|one[- ]off|only today|don't (save|remember)|do not (save|remember))\b"#
        )
    }

    private static func statement(_ raw: String) -> Choice? {
        let s = raw.replacingPattern(
            #"^(?:(?:change|correction|remember this|new preference)\s*:\s*|(?:actually|no), )"#, ""
        )
        .replacingPattern(#"^actually "#, "")
        .replacingPattern(
            #"^(?:(?:always|please|from now on,?|in (?:the )?future,?|going forward,?|every time,?|i prefer|remember to|remember that i prefer|i want you to|i'd like you to|my preference is|make sure (?:that )?you) )+"#,
            ""
        )
        .replacingPattern(
            #",? (?:by default|from now on|going forward|in (?:the )?future|instead|please|every time)$"#, ""
        )
        .replacingOccurrences(of: "when kmarking", with: "when marking")
        let marking =
            #"(?:(?:when(?:ever)?|every time) (?:i ask you to |you )?(?:marking|grading|mark|grade)(?: something| my (?:work|papers|answers|homework|tests|assignments|exams|essays))?|for (?:marking|assessments|grading)|of marked work)"#
        let score =
            #"(?:total(?: score| marks?)?|(?:overall |final )?(?:grade|mark|score)|(?:overall|final) marks)"#
        if s.matches(
            #"^(?:don't|do not|never) (?:reveal|give|show|display) (?:me )?(?:my |the )?"#
                + score + #" until (?:the (?:very )?end|after (?:the )?feedback)(?: "# + marking + ")?$")
        {
            return .scoreLast
        }
        let prefix =
            "^(?:" + marking
            + #",? )?(?:please )?(?:always )?(?:(?:stop|never|don't|do not) )?(?:(?:put|putting|place|placing|give|show|showing|list|move|display|reveal|i want|i'd like|i'd prefer to see|i prefer) )?(?:me )?(?:my |the )?"#
            + score + #" (?:to |at |on |right at )?(?:the )?"#
        let suffix = "(?: " + marking + ")?$"
        let negative = s.matches(#"\b(?:stop|never|don't|do not)\b"#)
        let feedback = #"(?:the )?(?:feedback|(?:question )?breakdown)"#
        if s.matches(
            prefix + "(?:first|start|top|beginning|up front|up top|before " + feedback + ")" + suffix)
        {
            return negative ? .scoreLast : .scoreFirst
        }
        if s.matches(prefix + "(?:last|(?:very )?end|(?:very )?bottom|after " + feedback + ")" + suffix) {
            return negative ? .scoreFirst : .scoreLast
        }
        if s.matches(
            #"^(?:start|lead|end|finish) (?:my |the )?(?:feedback|marking|assessment) with (?:the )?"# + score
                + "$"
        ) {
            return s.hasPrefix("start") || s.hasPrefix("lead") ? .scoreFirst : .scoreLast
        }
        // A scope like "in all your replies" is a durable writing rule.
        // Restrict it to the closed writing catalogue. Never turn a quoted
        // phrase, a one-off edit, or a named document into a global default.
        if let range = s.range(
            of: #" (?:in|for) (?:all |all of )?(?:your |my )?(?:future )?(?:responses|answers|replies)$"#,
            options: .regularExpression)
        {
            let preference = String(s[..<range.lowerBound])
            if let choice = statement(preference), choice.topic.family == .writing { return choice }
            return nil
        }
        let patterns: [(Choice, String)] = [
            (.questions, #"(?:when marking,? )?(?:show|list) (?:every|each) question separately"#),
            (
                .overall,
                #"(?:for marking results,? |when marking,? )?(?:give|show) only the overall (?:mark|score)"#
            ),
            (
                .addition,
                #"(?:when i give you a claimed mark total,? check it and show the addition|show (?:the )?addition when checking (?:my )?marks)"#
            ),
            (
                .corrected,
                #"(?:for checks of claimed marks,? )?give the corrected total without (?:the )?arithmetic"#
            ),
            (.workedExample, #"include a worked (?:numerical )?example when explaining math(?:s|ematics)?"#),
            (
                .generalRule,
                #"for math(?:s|ematics)? explanations,? give the general rule without an example"#
            ),
            (.exactRoot, #"give exact answers to square root (?:problems|questions)"#),
            (.decimalRoot, #"for square roots,? give only a decimal to (?:two|2) places"#),
            (.rearrange, #"for algebra,? show (?:the )?rearrangement before the answer"#),
            (.solutionOnly, #"give only the final answer to algebra questions"#),
            (.includeSheets, #"include (?:working )?spreadsheets in (?:proposed )?client delivery lists"#),
            (.excludeSheets, #"exclude (?:working )?spreadsheets from (?:proposed )?client delivery lists"#),
            (.byType, #"group (?:proposed )?client delivery files into folders by file type"#),
            (.flat, #"use (?:one |a )?flat folder for (?:all )?(?:proposed )?client delivery files"#),
            (
                .paragraphs,
                #"(?:use |write )?(?:prose )?paragraphs (?:for|in) (?:my )?meeting (?:notes|summaries)"#
            ),
            (
                .actionsFirst,
                #"(?:start meeting summaries with action items|put actions before decisions in meeting summaries)"#
            ),
            (
                .decisionsFirst,
                #"(?:start meeting summaries with decisions|put decisions before actions in meeting summaries)"#
            ),
            (
                .reportOne,
                #"use (?:one|1) decimal place (?:for percentages in reports|for report percentages)"#
            ),
            (
                .reportTwo,
                #"use (?:two|2) decimal places (?:for percentages in reports|for report percentages)"#
            ),
            (
                .fraction,
                #"(?:when returning assessment scores, use fractions only|show assessment results as fractions only)"#
            ),
            (
                .percentageOnly,
                #"(?:when returning assessment scores, use percentages only|show assessment results as percentages only)"#
            ),
            (.emailBritish, #"(?:use )?(?:british|uk) (?:english|spelling) in (?:my )?emails"#),
            (.emailAmerican, #"(?:use )?(?:american|us) (?:english|spelling) in (?:my )?emails"#),
            (
                .includeSubject,
                #"(?:start (?:professional )?email(?: drafts?)?s? with a subject line|include (?:a )?subject lines? in (?:my )?emails)"#
            ),
            (
                .noSubject,
                #"(?:omit subject lines from (?:professional )?emails?(?: drafts)?|(?:no|avoid) subject lines in (?:my )?emails)"#
            ),
            (
                .hkd,
                #"(?:show hong kong (?:currency )?amounts using hkd in reports|use hkd for hong kong amounts in reports)"#
            ),
            (.hkDollar, #"use hk\$ for hong kong amounts in reports"#),
            (.underscores, #"use underscores (?:between words )?in file ?names"#),
            (.dashSeparator, #"use hyphens (?:between words )?in file ?names"#),
            (.isoDate, #"(?:put|use) iso dates at the start of file ?names"#),
            (.shortDate, #"use day, abbreviated month and year at the start of file ?names"#),
            (
                .british,
                #"(?:use )?(?:british|uk) (?:english|spelling)(?: spelling)?(?: in (?:my )?writing)?"#
            ),
            (
                .american,
                #"(?:use )?(?:american|us) (?:english|spelling)(?: spelling)?(?: in (?:my )?writing)?"#
            ),
            (
                .commas,
                #"(?:(?:avoid|remove|never use|don't use|do not use|stop using|no) em[- ]?dashes|use commas instead of em[- ]?dashes|replace em[- ]?dashes with commas)"#
            ),
            (
                .hyphens,
                #"(?:use (?:spaced )?hyphens instead of em[- ]?dashes|replace em[- ]?dashes with (?:spaced )?hyphens)"#
            ),
            (.plain, #"(?:no|avoid|remove|never use|don't use|do not use) bold(?: text| formatting|face)?"#),
            (.bullets, #"(?:use )?bullet(?: point)?s (?:for|in) (?:my )?meeting (?:notes|summaries)"#),
            (
                .numbered,
                #"(?:use (?:a )?numbered lists? (?:for|in) (?:my )?meeting (?:notes|summaries)|number (?:my |the )?meeting notes)"#
            ),
            (
                .findings,
                #"(?:start (?:short )?reports with (?:a heading called )?findings|use findings as the first report heading)"#
            ),
            (
                .results,
                #"(?:start (?:short )?reports with (?:a heading called )?results|use results as the first report heading)"#
            ),
            (
                .oneDecimal,
                #"(?:round|show|give) (?:conversion|conversion rates?|the conversion percentage) (?:to|with) (?:one|1) decimal place"#
            ),
            (
                .twoDecimals,
                #"(?:round|show|give) (?:conversion|conversion rates?|the conversion percentage) (?:to|with) (?:two|2) decimal places"#
            ),
        ]
        for (choice, pattern) in patterns where s.matches("^" + pattern + "$") { return choice }
        for choice in Topic.signoff.choices {
            let word = choice.label.lowercased()
            if s.matches(#"^(?:end|sign off) (?:my )?(?:professional )?emails with "# + word + "$")
                || s.matches(
                    "^use " + word + #" (?:at the end of|to sign off|in) (?:my )?(?:professional )?emails$"#)
            {
                return choice
            }
        }
        if s.matches(
            #"^(?:(?:when calculating (?:campaign )?conversion,? use|(?:calculate|define) (?:campaign )?conversion (?:from|as)) sign-?ups (?:over|divided by|/) (?:unique visitors|(?:total )?visits)|use (?:unique visitors|(?:total )?visits) (?:as the denominator )?for (?:campaign )?conversion|change (?:the )?conversion denominator to (?:unique visitors|(?:total )?visits))$"#
        ) {
            return s.contains("unique") ? .visitors : .visits
        }
        return nil
    }
}
