import Foundation

public struct CheckedReply: Sendable, Equatable {
    public enum Status: Sendable { case unmatched, blocked, passed, repaired }
    public let text: String
    public let status: Status
    public let checks: [String]
    public let issue: String?
    public var allowed: Bool { status == .passed || status == .repaired }
}

public enum Engine {
    public static let maxBytes = 32_768
    public static func check(_ reply: String, intent: Intent) -> CheckedReply {
        func reject(_ reason: String) -> CheckedReply {
            CheckedReply(text: reply, status: .blocked, checks: [], issue: reason)
        }
        guard !intent.skips else {
            return reject("Checks skipped. Review the task’s instructions or shorten the task.")
        }
        guard reply.utf8.count <= maxBytes else {
            return reject("Check up to 32 KB of plain text at a time.")
        }
        let original = reply.replacingOccurrences(of: "\r\n", with: "\n")
        guard !original.trimmed.isEmpty else {
            return CheckedReply(text: reply, status: .unmatched, checks: [], issue: nil)
        }
        let matched = intent.terms.filter { original.contains($0.original) && original.matches(pattern($0)) }
        guard !intent.choices.isEmpty || !matched.isEmpty else {
            return CheckedReply(text: reply, status: .unmatched, checks: [], issue: nil)
        }
        guard
            !original.matches(
                #"[\x00-\x08\x0b-\x1f\x60]|(?m:^[ \t]*(?:>|~~~|diff --git|#!|(?:import|func|const|class) \w))|://|(?i:\bwww\.)|@|</?[a-zA-Z][^>]*>|\]\("#
            )
        else {
            return reject("Check plain text separately from code, quoted blocks, addresses or links.")
        }
        do {
            let edits = try apply(original, intent: intent, terms: matched)
            guard edits.utf8.count <= maxBytes, !edits.trimmed.isEmpty else {
                return reject("The result is empty or exceeds 32 KB.")
            }
            // Every active rule must hold individually on the final output. A second
            // composite pass alone could let two conflicting rewrites cancel out.
            for choice in intent.choices where try render(edits, choice, intent) != edits {
                return reject(
                    "Rules conflict. Review \(choice.topic.title.lowercased()) and matching dictionary terms."
                )
            }
            guard !intent.terms.contains(where: { edits.contains($0.original) && edits.matches(pattern($0)) })
            else { return reject("A word replacement conflicts with another rule. Review the dictionary.") }
            var checks = intent.choices.map(\.label)
            if intent.choices.contains(where: { $0.topic == .score }) {
                checks.append("Sum of question scores")
            }
            if intent.choices.contains(.visits) || intent.choices.contains(.visitors) {
                checks.append("Recomputed from task")
            }
            if !matched.isEmpty {
                checks.append("\(matched.count) dictionary " + (matched.count == 1 ? "term" : "terms"))
            }
            return CheckedReply(
                text: edits, status: edits == original ? .passed : .repaired, checks: checks, issue: nil)
        } catch let blocked as Blocked {
            return reject(blocked.reason)
        } catch {
            return reject("Could not verify this format. Review it before use.")
        }
    }

    static func pattern(_ term: Term) -> String {
        #"(?<![\p{L}\p{M}\p{N}_])"# + NSRegularExpression.escapedPattern(for: term.original)
            + #"(?![\p{L}\p{M}\p{N}_])"#
    }

    private static func apply(_ input: String, intent: Intent, terms: [Term]) throws -> String {
        var result = input
        for choice in intent.choices { result = try render(result, choice, intent) }
        for term in terms {
            result = result.replacingPattern(
                pattern(term), NSRegularExpression.escapedTemplate(for: term.replacement))
            guard result.utf8.count <= maxBytes else { throw Blocked("The result exceeds 32 KB.") }
        }
        return result
    }

    private static func render(_ text: String, _ choice: Choice, _ intent: Intent) throws -> String {
        switch choice {
        case .questions, .overall, .addition, .corrected:
            return try Marking.sourced(text, intent)
        case .exactRoot, .decimalRoot, .rearrange, .solutionOnly, .workedExample, .generalRule:
            return try Mathematics.apply(text, intent, choice)
        case .includeSheets, .excludeSheets, .byType, .flat:
            return try Delivery.render(text, intent)
        case .reportOne, .reportTwo:
            return try Ratio.report(text, prompt: intent.source, digits: choice == .reportOne ? 1 : 2)
        case .fraction, .percentageOnly:
            return try Ratio.singleScore(text, prompt: intent.source, asPercent: choice == .percentageOnly)
        case .paragraphs:
            return try Meeting.paragraphs(text)
        case .actionsFirst, .decisionsFirst:
            return try Meeting.order(text, actions: choice == .actionsFirst)
        case .emailAmerican, .emailBritish:
            return Style.transform(text, choice == .emailAmerican ? .american : .british)
        case .includeSubject, .noSubject:
            return try Formatting.subject(text, include: choice == .includeSubject)
        case .hkDollar, .hkd:
            return try Formatting.currency(text, hkd: choice == .hkd)
        case .isoDate, .shortDate, .underscores, .dashSeparator:
            return try Formatting.filename(text, choices: intent.choices)
        case .scoreFirst, .scoreLast:
            if intent.choices.contains(.addition) || intent.choices.contains(.questions) {
                return try Marking.sourced(text, intent)
            }
            return try Marking.apply(text, first: choice == .scoreFirst, prompt: intent.source)
        case .oneDecimal, .twoDecimals, .visits, .visitors:
            return try Conversion.apply(text, choices: intent.choices, prompt: intent.source)
        case .kindRegards, .bestRegards, .bestWishes:
            var lines = text.components(separatedBy: "\n")
            let found = lines.indices.filter { lines[$0].matches(Style.closing) }
            guard found.count == 1, let last = found.first, last > 0,
                lines.suffix(from: last + 1).filter({ !$0.trimmed.isEmpty }).count <= 2
            else {
                throw Blocked(
                    "Include one recognisable closing on its own line, such as “Best,” followed by your name."
                )
            }
            lines[last] = choice.label + ","
            return lines.joined(separator: "\n")
        case .bullets, .numbered:
            let lines = text.components(separatedBy: "\n")
            guard lines.contains(where: { $0.matches(Style.bullet) }),
                !lines.contains(where: { $0.matches(#"^\s+(?:[-•*]|[0-9]+[.)]) |^\d{4,}[.)] "#) })
            else {
                throw Blocked("Use a simple, single-level list with a marker on each item.")
            }
            return Style.transform(text, choice)
        case .findings, .results:
            var lines = text.components(separatedBy: "\n")
            guard let i = lines.firstIndex(where: { !$0.trimmed.isEmpty }),
                lines[i].matches(Style.reportHeading)
            else { throw Blocked("Start the report with a standalone Findings or Results heading.") }
            lines[i] = lines[i].replacingPattern("(?i)findings|results", choice.label)
            return lines.joined(separator: "\n")
        case .plain:
            let output = Style.transform(text, choice)
            guard !output.contains("**"), !output.contains("__") else {
                throw Blocked("Review mixed or incomplete bold formatting.")
            }
            return output
        case .american, .british, .hyphens, .commas:
            return Style.transform(text, choice)
        }
    }
}
