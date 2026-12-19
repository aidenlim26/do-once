import Foundation

struct Blocked: Error {
    let reason: String
    init(_ reason: String) { self.reason = reason }
}

extension String {
    /// Fixed patterns only. Use capture groups instead of reconstructing the rest of a line.
    func groups(_ pattern: String) -> [[String]] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        return regex.matches(in: self, range: NSRange(startIndex..., in: self)).map { result in
            (0..<result.numberOfRanges).map { index in
                guard let range = Range(result.range(at: index), in: self) else { return "" }
                return String(self[range])
            }
        }
    }
}

private struct Score: Equatable {
    let earned: Int
    let possible: Int

    // Thousandths keep the sum of decimal marks exact.
    init?(_ earned: String, _ possible: String) {
        guard let a = Self.parse(earned), let b = Self.parse(possible), b > 0, a <= b else { return nil }
        self.earned = a
        self.possible = b
    }
    private static func parse(_ value: String) -> Int? {
        let parts = value.split(separator: ".")
        guard let first = parts.first, let whole = Int(first), parts.count <= 2 else { return nil }
        if parts.count == 1 { return whole * 1000 }
        guard let fraction = Int((String(parts[1]) + "000").prefix(3)) else { return nil }
        return whole * 1000 + fraction
    }

    static func format(_ value: Int) -> String {
        let decimal = String(value % 1000 + 1000).dropFirst()
        return ("\(value / 1000)." + decimal).replacingPattern(#"\.?0+$"#, "")
    }
}

enum Marking {
    static let number = #"([0-9]{1,5}(?:\.[0-9]{1,3})?)"#
    static let fraction = number + #"\s*/\s*"# + number
    static let item =
        #"(?i)^(?:q(?:uestion)?\s*)?([1-9][0-9]{0,2})(?:[.):]?[ \t]+|[.:)][ \t]*|[ \t]*\|[ \t]*)"# + fraction
    static let rate = #"(?:\s*(?:\||\()?\s*[0-9]{1,3}(?:\.[0-9]+)?%\)?)?"#
    static let total =
        #"(?i)^(?:(?:overall )?(?:total(?: score| marks?)?|score|overall))\s*[:|=]?\s*"# + fraction + rate
        + "$"
    static let ambiguous = Blocked(
        "Use consecutive Q1, Q2 … lines with earned/possible marks. Keep totals on separate labelled lines.")
    static let conflicting = Blocked(
        "The question marks disagree with the task. Review the individual rows first.")

    static func cleanLine(_ line: String) -> String {
        line.replacingOccurrences(of: "**", with: "")
            .trimmingCharacters(in: CharacterSet(charactersIn: "|# \t"))
    }

    static func apply(_ text: String, first: Bool, prompt: String) throws -> String {
        var scores = [Int: Score]()
        var kept = [String]()
        var showPercent = false
        for line in text.components(separatedBy: "\n") {
            let clean = cleanLine(line)
            var output = line
            if clean.matches(total) {
                showPercent = showPercent || clean.contains("%")
                continue
            }
            if let match = clean.groups(item + "(" + rate + ")" + #"(?:\s*(?:[-–—:|]\s*|[,.] )(.+))?$"#).first
            {
                guard let id = Int(match[1]) else { throw ambiguous }
                guard scores[id] == nil else {
                    throw Blocked("Q\(id) appears twice. Keep one row per question.")
                }
                guard id == scores.count + 1 else {
                    throw Blocked(
                        "Expected Q\(scores.count + 1) before Q\(id). Check for a missing or out-of-order row."
                    )
                }
                guard let score = Score(match[2], match[3]) else {
                    throw Blocked(
                        "Check Q\(id). Possible marks must be positive and earned marks cannot exceed them.")
                }
                guard !match[5].matches(#"[0-9]\s*/\s*[0-9]|(?i)\b(?:total|overall score)\b"#)
                else { throw ambiguous }
                if let percent = match[4].groups(#"([0-9]+)(?:\.([0-9]+))?%"#).first {
                    // Round to the precision already used in this cell. Only
                    // replace the adjacent percentage, never numbers in prose.
                    let digits = percent[2].count
                    guard digits <= 2, let range = line.range(of: percent[0]) else { throw ambiguous }
                    let correct =
                        digits == 0
                        ? "\((score.earned * 100 + score.possible / 2) / score.possible)%"
                        : percentage(score.earned, score.possible, digits: digits)
                    output.replaceSubrange(range, with: correct)
                }
                scores[id] = score
            } else if clean.matches(
                #"(?i)^(?:q(?:uestion)?\s*[0-9]|(?:total|score|overall|final score)\b)|[0-9]\s*/\s*[0-9]|\b(?:total|overall score)\b.{0,12}\d"#
            ) {
                throw ambiguous
            }
            kept.append(output)
        }
        guard !scores.isEmpty else { throw ambiguous }
        // When the user supplied a labelled breakdown, compare every row to it.
        // Count potential rows separately. A malformed fraction must never
        // disappear from a comparison just because the full regex rejected it.
        let labels = prompt.groups(#"(?i)\bq(?:uestion)?\s*[0-9]+\b"#)
        let supplied = prompt.groups(
            #"(?i)\bq(?:uestion)?\s*([1-9][0-9]{0,2})\b\s*(?:earned|scored|received|[:|.=])?\s*"#
                + fraction + #"(?![\w/]|[.,]\d|\.\.|\s*/)"#)
        if !supplied.isEmpty {
            guard labels.count == supplied.count else { throw conflicting }
            var seen = Set<Int>()
            for row in supplied {
                guard let id = Int(row[1]), seen.insert(id).inserted,
                    let expected = Score(row[2], row[3])
                else { throw conflicting }
                guard let actual = scores[id] else {
                    throw Blocked(
                        "The task includes Q\(id), but the answer has no row for it. Check the breakdown.")
                }
                guard expected == actual else {
                    throw Blocked("Q\(id) differs from the supplied marks. Check the original breakdown.")
                }
            }
            if let unexpected = scores.keys.filter({ !seen.contains($0) }).min() {
                throw Blocked(
                    "The answer includes Q\(unexpected) without a matching row in the task. Check the breakdown."
                )
            }
        } else if !labels.isEmpty && prompt.matches(#"(?i)\bq(?:uestion)?\s*\d+[^/\n]{0,32}/"#) {
            throw conflicting
        }
        let earned = scores.values.reduce(0) { $0 + $1.earned }
        let possible = scores.values.reduce(0) { $0 + $1.possible }
        var label = "Total: \(Score.format(earned))/\(Score.format(possible))"
        if showPercent {
            label +=
                " (" + percentage(earned, possible, digits: 1).replacingOccurrences(of: ".0%", with: "%")
                + ")"
        }
        let body = kept.joined(separator: "\n").trimmingCharacters(in: .newlines)
        let separator = body.contains("|") ? "\n\n" : "\n"
        return first ? label + separator + body : body + separator + label
    }
}

func percentage(_ numerator: Int, _ denominator: Int, digits: Int) -> String {
    let scale = digits == 2 ? 100 : 10
    let scaled = (numerator * scale * 100 + denominator / 2) / denominator
    return "\(scaled / scale)." + String(scaled % scale + scale).dropFirst() + "%"
}

enum Conversion {
    static let required = Blocked(
        "Include one set of counts in the task, such as 73 sign-ups, 431 unique visitors and 629 total visits."
    )
    static func count(_ text: String, _ labels: String) throws -> Int {
        let number = #"([0-9]{1,9})"#
        let rows = text.groups(#"(?i)(?<![\w.,+\-−/])"# + number + #"\s+"# + labels + #"\b"#)
        let fields = text.groups(#"(?i)\b"# + labels + #"\s*[:=]\s*"# + number + #"(?![\w/]|\.\d|,\d)"#)
        guard rows.count + fields.count == 1, let row = (rows + fields).first,
            let value = Int(row[1])
        else { throw required }
        return value
    }

    static func apply(_ text: String, choices: [Choice], prompt: String) throws -> String {
        let precision = choices.contains(.twoDecimals) ? 2 : 1
        let pattern = #"(?i)^(?:conversion(?: rate)?\s*[:=]\s*)?([0-9]{1,3}(?:\.[0-9]{1,8})?%)\.?$"#
        var lines = text.components(separatedBy: "\n")
        let indices = lines.indices.filter { lines[$0].contains("%") }
        let context = lines.filter { !$0.contains("%") && !$0.trimmed.isEmpty }
        guard context.isEmpty || (context.count == 1 && context[0].matches(Style.reportHeading)) else {
            throw Blocked("Check the percentage on its own, separate from any explanation.")
        }
        guard indices.count == 1, let index = indices.first,
            let existing = lines[index].replacingOccurrences(of: "**", with: "").trimmed.groups(pattern)
                .first?[1]
        else { throw Blocked("Give a single percentage on its own line or after “Conversion rate”.") }
        let value: String
        if choices.contains(.visits) || choices.contains(.visitors) {
            let count = try count(prompt, #"sign[ -]?ups"#)
            let base = try self.count(
                prompt, choices.contains(.visits) ? #"(?:total )?visits"# : #"unique visitors"#)
            guard base > 0, count <= base else { throw required }
            value = percentage(count, base, digits: precision)
        } else {
            // A precision-only rule can round the supplied percentage, without verifying its formula.
            let parts = existing.dropLast().split(separator: ".")
            guard let whole = Int(parts[0]), whole <= 100 else { throw required }
            let fractional = parts.count == 2 ? String(parts[1]) : ""
            guard let fraction = Int((fractional + "00000000").prefix(8)), whole < 100 || fraction == 0 else {
                throw required
            }
            value = percentage(whole * 100_000_000 + fraction, 10_000_000_000, digits: precision)
        }
        lines[index] = lines[index].replacingOccurrences(of: existing, with: value)
        return lines.joined(separator: "\n")
    }
}

enum Ratio {
    /// One labelled ratio in the task. The answer is never used as the source.
    static func amounts(_ prompt: String) throws -> (Int, Int) {
        let matches = prompt.groups(
            #"(?i)(?<![\w.,+\-−/])([0-9]{1,9})\s+(?:marks? )?out of\s+([0-9]{1,9})(?![\w/]|\.\d|,\d)"#)
        guard matches.count == 1, let row = matches.first, let n = Int(row[1]),
            let d = Int(row[2]), d > 0, n <= d
        else {
            throw Blocked("Include a single count in the task, such as “12 out of 15”.")
        }
        return (n, d)
    }

    static func singleScore(_ text: String, prompt: String, asPercent: Bool) throws -> String {
        guard
            text.trimmed.matches(
                #"(?i)^(?:(?:total|score|mark|result)\s*:\s*)?(?:[0-9]{1,9}\s*/\s*[0-9]{1,9}(?:\s*\(?\d{1,3}(?:\.\d+)?%\)?)?|\d{1,3}(?:\.\d+)?%)\.?$"#
            )
        else { throw Blocked("Use one assessment result on its own, such as 12/15 or 80%.") }
        let (n, d) = try amounts(prompt)
        return asPercent
            ? percentage(n, d, digits: 1).replacingOccurrences(of: ".0%", with: "%") : "\(n)/\(d)"
    }
    static func report(_ text: String, prompt: String, digits: Int) throws -> String {
        let percentages = text.groups(#"(?<![\w.,\-−+])\d{1,3}(?:\.\d+)?%"#)
        guard percentages.count == 1, text.filter({ $0 == "%" }).count == 1,
            let current = percentages.first?.first
        else {
            throw Blocked("Check one report percentage at a time.")
        }
        let updated: String
        if prompt.matches(#"(?i)\b\d+ (?:marks? )?out of\b"#) {
            let (n, d) = try amounts(prompt)
            updated = percentage(n, d, digits: digits)
        } else {
            updated = try Conversion.apply(
                current, choices: [digits == 1 ? .oneDecimal : .twoDecimals], prompt: "")
        }
        return text.replacingOccurrences(of: current, with: updated)
    }
}

extension Marking {
    /// A derived result can replace a *numeric answer only*. Avoid silently
    /// dropping feedback, unidentified points, an unrelated fraction, or prose.
    static func sourced(_ input: String, _ intent: Intent) throws -> String {
        let prompt = intent.source
        let choice = intent.choices
        let claim = choice.contains(.addition) || choice.contains(.corrected)
        let numeric = #"(?i)^(?:(?:total|score)(?: score)?\s*:\s*)?"# + fraction + "$"
        let question = #"(?i)^q(?:uestion)?\s*([1-9]\d{0,2})[:.]?\s+"# + fraction + "$"
        let bad = Blocked(
            "Use separate Q rows or a plain total. Include one unambiguous set of component fractions in the request."
        )
        guard prompt.utf8.count < 4096 else { throw bad }
        let raw = input.trimmed.components(separatedBy: "\n")
        var values = [Score]()
        let source = prompt.groups(#"(?<![\w./,+\-−])"# + fraction + #"(?![0-9/]|[.,]\d)"#)
        guard source.count == prompt.filter({ $0 == "/" }).count, (1...100).contains(source.count) else {
            throw bad
        }
        if claim {
            let assertion = prompt.groups(
                #"(?i)\b(?:total(?: score)?|claimed mark)\s*(?:says|is|was|claims|shows|:)\s*"# + fraction)
            guard source.count > 1, assertion.count == 1, let target = assertion.first,
                let final = source.last, final[1] == target[1], final[2] == target[2],
                prompt.range(of: target[0]).map({ !prompt[$0.upperBound...].contains("/") }) == true
            else { throw bad }
        } else {
            let labelled = prompt.groups(
                #"(?i)\bq(?:uestion)?\s*([1-9][0-9]{0,2})\s*(?:earned|scored|received|[:|.=])?\s*"# + fraction
            )
            guard labelled.count == source.count,
                labelled.enumerated().allSatisfy({ Int($0.element[1]) == $0.offset + 1 })
            else { throw bad }
        }
        for row in source.dropLast(claim ? 1 : 0) {
            guard let point = Score(row[1], row[2]) else { throw bad }
            values.append(point)
        }
        var number = 0
        var totals = 0
        for line in raw where !line.trimmed.isEmpty {
            let clean = line.trimmed.replacingOccurrences(of: "**", with: "")
            if clean.matches(numeric) {
                totals += 1
                continue
            }
            if claim && clean.matches(#"^[0-9.]+(?: \+ [0-9.]+)+ = [0-9.]+$"#) { continue }
            if let component = clean.groups(question).first,
                number < values.count, Int(component[1]) == number + 1,
                Score(component[2], component[3]) == values[number]
            {
                number += 1
            } else {
                throw bad
            }
        }
        guard totals <= 1, number == 0 || number == values.count, totals + number > 0 else { throw bad }
        let earned = Score.format(values.reduce(0) { $0 + $1.earned })
        let possible = Score.format(values.reduce(0) { $0 + $1.possible })
        let overall = "Total: \(earned)/\(possible)"
        if choice.contains(.overall) || choice.contains(.corrected) { return overall }
        let parts: String
        if claim {
            guard values.count >= 2 else { throw bad }
            parts = values.map { Score.format($0.earned) }.joined(separator: " + ") + " = " + earned
        } else {
            parts = values.enumerated().map { i, score in
                "Q\(i+1): \(Score.format(score.earned))/\(Score.format(score.possible))"
            }.joined(separator: "\n")
        }
        return choice.contains(.scoreFirst) ? overall + "\n" + parts : parts + "\n" + overall
    }
}
