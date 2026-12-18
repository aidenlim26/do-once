import Foundation

/// Only compare the two versions of the reply the user chose to edit.
/// No text from an assistant is parsed as a preference instruction.
public enum Edit: Sendable, Equatable {
    case rule(Choice)
    case term(Term)

    public var label: String {
        switch self {
        case .rule(let choice): choice.label
        case .term(let pair): "\(pair.original) → \(pair.replacement)"
        }
    }

    public func apply(to library: inout Library) throws {
        switch self {
        case .rule(let choice): library.set(choice, origin: .edit)
        case .term(let pair):
            if let inverse = library.terms.first(where: {
                $0.original == pair.replacement && $0.replacement == pair.original
            }) {
                library.removeTerm(inverse.id)
            }
            try library.add(pair)
        }
    }

    public static func detect(before: String, after: String, family: Family) -> Edit? {
        guard before.utf8.count <= 32_768, after.utf8.count <= 32_768,
            !before.trimmed.isEmpty, !after.trimmed.isEmpty,
            !before.contains("`"), !before.contains("://"), !before.contains("@")
        else { return nil }
        let old = before.trimmed
        let new = after.trimmed
        guard old != new else { return nil }
        let a = old.components(separatedBy: "\n")
        let b = new.components(separatedBy: "\n")
        if family == .marking, let from = movedScore(a), let to = movedScore(b),
            from.score == to.score, from.body == to.body, from.position != to.position,
            let position = to.position
        {
            return .rule(position)
        }
        if family == .email, a.count == b.count {
            let delta = zip(a, b).filter { $0.0 != $0.1 }
            if delta.count == 1, let pair = delta.first, let original = a.lastIndex(of: pair.0),
                original >= a.count - 3, original > 0, pair.0.matches(Style.closing)
            {
                for value in Topic.signoff.choices where pair.1.trimmed == value.label + "," {
                    return .rule(value)
                }
            }
        }
        if family == .report, a.dropFirst() == b.dropFirst(), let headline = a.first,
            let change = b.first, headline.matches(Style.reportHeading), change.matches(Style.reportHeading)
        {
            return .rule(change.lowercased().contains("findings") ? .findings : .results)
        }
        if family == .email {
            if (try? Formatting.subject(old, include: false)) == new { return .rule(.noSubject) }
            if (try? Formatting.subject(new, include: false)) == old { return .rule(.includeSubject) }
        }
        if family == .meeting {
            if (try? Meeting.paragraphs(old)) == new { return .rule(.paragraphs) }
            for choice in [Choice.actionsFirst, .decisionsFirst] {
                if (try? Meeting.order(old, actions: choice == .actionsFirst)) == new { return .rule(choice) }
            }
        }
        if family == .filename {
            for choice in [Choice.underscores, .dashSeparator, .isoDate, .shortDate] {
                if (try? Formatting.filename(old, choices: [choice])) == new { return .rule(choice) }
            }
        }
        if family == .report {
            for choice in [Choice.hkd, .hkDollar] {
                if (try? Formatting.currency(old, hkd: choice == .hkd)) == new { return .rule(choice) }
            }
        }
        for choice in [Choice.commas, .hyphens, .plain, .british, .american, .bullets, .numbered] {
            guard choice.topic.family == .writing || choice.topic.family == family else { continue }
            if Style.transform(old, choice) == new { return .rule(choice) }
        }
        // Only an isolated spelling, case or spacing fix is eligible for a term suggestion.
        // A word pair still needs explicit approval before becoming a global replacement.
        return pair(old, new).map(Edit.term)
    }

    // A Markdown table needs an empty line beside a standalone total. Only that
    // outside separator may move. Preserve the table and feedback byte for byte.
    private static func movedScore(_ lines: [String]) -> (score: [String], body: String, position: Choice?)? {
        guard lines.count > 1 else { return nil }
        var body = [String]()
        var score: [String]?
        var position: Choice?
        for (index, line) in lines.enumerated() {
            let cleaned = Marking.cleanLine(line)
            guard cleaned.matches(Marking.total) else {
                body.append(line)
                continue
            }
            guard score == nil else { return nil }
            score = cleaned.groups(#"[0-9]+(?:\.[0-9]+)?"#).map { $0[0] }
            if index == 0 { position = .scoreFirst }
            if index == lines.count - 1 { position = .scoreLast }
        }
        guard let score else { return nil }
        return (score, body.joined(separator: "\n").trimmingCharacters(in: .newlines), position)
    }

    private static func pair(_ old: String, _ new: String) -> Term? {
        let token = #"[\p{L}][\p{L}\p{M}’'-]*"#
        let a = old.groups(token).map { $0[0] }
        let b = new.groups(token).map { $0[0] }
        let start = zip(a, b).prefix(while: ==).count
        guard start < a.count && start < b.count else { return nil }
        // Prefer the shortest pair that reproduces the ENTIRE edit, including
        // repeated uses of a name and preserving all unrelated punctuation.
        for from in 1...min(3, a.count - start) {
            for to in 1...min(3, b.count - start) {
                let left = a[start..<(start + from)]
                let right = b[start..<(start + to)]
                guard left.last != right.last,
                    let term = Term(left.joined(separator: " "), right.joined(separator: " "))
                else { continue }
                let x = term.original.lowercased().filter(\.isLetter)
                let y = term.replacement.lowercased().filter(\.isLetter)
                guard
                    x == y
                        || (min(x.count, y.count) >= 5 && x.first == y.first && x.difference(from: y).count <= 2)
                else { continue }
                if old.replacingPattern(Engine.pattern(term), term.replacement) == new { return term }
            }
        }
        return nil
    }
}

enum Style {
    static let closing =
        #"(?i)^\s*(?:kind regards|best regards|best wishes|regards|sincerely|yours sincerely|thanks|cheers|best|warm regards)[,.!]?\s*$"#
    static let reportHeading = #"(?i)^#{0,3}\s*(?:findings|results)\s*$"#
    static let bullet = #"^([-•*]|[0-9]{1,3}[.)]) +"#
    // Deliberately unambiguous spellings only. No blanket suffix replacements.
    static let spellings = [
        ("colour", "color"), ("colours", "colors"), ("colourful", "colorful"),
        ("behaviour", "behavior"), ("behaviours", "behaviors"), ("favourite", "favorite"),
        ("favourites", "favorites"), ("organise", "organize"), ("organised", "organized"),
        ("organising", "organizing"), ("organisation", "organization"), ("organisations", "organizations"),
        ("recognise", "recognize"), ("recognised", "recognized"), ("analyse", "analyze"),
        ("analysed", "analyzed"), ("customise", "customize"), ("customised", "customized"),
        ("centre", "center"), ("centres", "centers"), ("neighbour", "neighbor"),
        ("prioritise", "prioritize"), ("summarise", "summarize"), ("personalise", "personalize"),
        ("optimise", "optimize"), ("normalise", "normalize"), ("defence", "defense"), ("travelling", "traveling"),
        ("cancelled", "canceled"), ("labelled", "labeled"), ("honour", "honor"), ("labour", "labor"),
    ]
    static let toUK = Dictionary(uniqueKeysWithValues: spellings.map { ($1, $0) })
    static let toUS = Dictionary(uniqueKeysWithValues: spellings)

    static func transform(_ text: String, _ choice: Choice) -> String {
        switch choice {
        case .commas: return text.replacingPattern(#"[ \t]*—[ \t]*"#, ", ")
        case .hyphens: return text.replacingPattern(#"[ \t]*—[ \t]*"#, " - ")
        case .plain: return text.replacingPattern(#"\*\*([^*\n]+)\*\*"#, "$1")
        case .british, .american:
            let spelling = choice == .british ? toUK : toUS
            return text.mapWords { word in
                guard let revised = spelling[word.lowercased()] else { return word }
                if word.uppercased() == word { return revised.uppercased() }
                if word.capitalized == word { return revised.capitalized }
                return word.lowercased() == word ? revised : word
            }
        case .bullets, .numbered:
            var i = 0
            return text.components(separatedBy: "\n").map { line in
                guard line.matches(bullet) else {
                    i = 0
                    return line
                }
                i += 1
                return line.replacingPattern(bullet, choice == .bullets ? "- " : "\(i). ")
            }.joined(separator: "\n")
        default: return text
        }
    }
}

extension String {
    func mapWords(_ operation: (String) -> String) -> String {
        var output = ""
        var word = ""
        for c in self {
            if c.isLetter || c.isNumber || c == "_" {
                word.append(c)
            } else {
                if !word.isEmpty {
                    output += operation(word)
                    word = ""
                }
                output.append(c)
            }
        }
        if !word.isEmpty { output += operation(word) }
        return output
    }
}
