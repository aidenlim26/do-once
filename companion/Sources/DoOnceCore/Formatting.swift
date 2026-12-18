import Foundation

/// These are text-only operations. A filename is a suggestion, never a path to open.
enum Formatting {
    static func subject(_ text: String, include: Bool) throws -> String {
        let lines = text.components(separatedBy: "\n")
        let found = lines.indices.filter { lines[$0].matches(#"(?i)^\s*\**subject\s*:"#) }
        if found.isEmpty && !include { return text }
        guard found == [0], lines[0].matches(#"(?i)^subject: +\S"#),
            !lines.dropFirst().joined().trimmed.isEmpty
        else {
            throw Blocked("Use a single Subject line at the top. DoOnce won’t invent a missing subject.")
        }
        return include ? text : lines.dropFirst().joined(separator: "\n").trimmingCharacters(in: .newlines)
    }

    static func currency(_ text: String, hkd: Bool) throws -> String {
        let amount = #"([0-9]{1,3}(?:,[0-9]{3})+|[0-9]+)(\.[0-9]{1,2})?"#
        let before = #"(?i)(?<!\w)(?:HKD\b|HK\$)\s*"# + amount + #"(?!\w|[.,]\d)"#
        let after = #"(?i)(?<![\w,.])"# + amount + #"\s+Hong Kong dollars?\b"#
        guard text.matches(before) || text.matches(after) else {
            throw Blocked("Include an explicit HK$, HKD or Hong Kong dollars label. No exchange rate is assumed.")
        }
        let template = (hkd ? "HKD " : #"HK\$"#) + "$1$2"
        return text.replacingPattern(before, template).replacingPattern(after, template)
    }

    static let months = [
        "January", "February", "March", "April", "May", "June", "July", "August", "September", "October",
        "November", "December",
    ]
    static let missingDate = Blocked(
        "Use a single plain filename with a valid date at the start, such as 2026-12-04 or 4 Dec 2026.")

    static func filename(_ text: String, choices: [Choice]) throws -> String {
        let input = text.trimmed
        guard input.utf8.count < 256, input.matches(#"^[\p{L}\p{N}][\p{L}\p{M}\p{N} _-]*\.[a-zA-Z0-9]{1,10}$"#)
        else {
            throw Blocked(
                "Use a single suggested filename including the extension. Leave out paths and punctuation.")
        }
        var name = input
        var prefix = ""
        var date: (Int, Int, Int)?
        if let match = input.groups(#"^([0-9]{4})-([0-9]{2})-([0-9]{2})[ _-]+"#).first,
            let y = Int(match[1]), let m = Int(match[2]), let d = Int(match[3])
        {
            prefix = match[0]
            date = (y, m, d)
        } else if let match = input.groups(#"^([0-9]{1,2})[ _-]([a-zA-Z]+)[ _-]([0-9]{4})[ _-]+"#).first,
            let d = Int(match[1]), let y = Int(match[3]),
            let m = months.firstIndex(where: { $0 == match[2].capitalized || $0.prefix(3) == match[2].capitalized })
        {
            prefix = match[0]
            date = (y, m + 1, d)
        }
        name.removeFirst(prefix.count)
        let separator = choices.contains(.underscores) ? "_" : choices.contains(.dashSeparator) ? "-" : nil
        if let separator { name = name.replacingPattern(#"[ _-]+"#, separator) }
        if choices.contains(.isoDate) || choices.contains(.shortDate) {
            guard let (year, month, day) = date, year >= 1000, (1...12).contains(month), (1...31).contains(day),
                !name.hasPrefix(".")
            else { throw missingDate }
            let components = DateComponents(year: year, month: month, day: day)
            guard components.isValidDate(in: Calendar(identifier: .gregorian)) else { throw missingDate }
            prefix =
                choices.contains(.isoDate)
                ? String(format: "%04d-%02d-%02d", year, month, day)
                : "\(day) \(months[month-1].prefix(3)) \(year)"
            prefix += separator ?? " "
        } else if let separator, !prefix.isEmpty {
            prefix = prefix.replacingPattern(#"[ _-]+$"#, separator)
        }
        return prefix + name
    }
}

enum Meeting {
    static func order(_ text: String, actions: Bool) throws -> String {
        let lines = text.trimmed.components(separatedBy: "\n")
        let headings = lines.indices.filter {
            lines[$0].matches(#"(?i)^(?:#{1,3} )?(?:action items|actions|decisions):?$"#)
        }
        let first = headings.first ?? -1
        let second = headings.last ?? -1
        guard headings.count == 2, first == 0, second > 1, second < lines.count - 1,
            !lines.enumerated().contains(where: {
                !headings.contains($0.offset) && $0.element.matches(#"^#|^[\p{L} ]+:$"#)
            })
        else { throw Blocked("Provide two sections headed Action items and Decisions, each on a separate line.") }
        let firstAction = lines[first].lowercased().contains("action")
        guard firstAction != lines[second].lowercased().contains("action") else {
            throw Blocked("Use one Action items section and one Decisions section.")
        }
        let a = lines.prefix(second).joined(separator: "\n").trimmed
        let b = lines.dropFirst(second).joined(separator: "\n").trimmed
        return actions == firstAction ? text : b + "\n\n" + a
    }
    static func paragraphs(_ text: String) throws -> String {
        let lines = text.components(separatedBy: "\n")
        guard !lines.contains(where: { $0.matches(#"^\s+(?:[-•*]|[0-9]+[.)]) |^\d{4,}[.)] "#) }) else {
            throw Blocked("Review nested meeting notes before using paragraphs.")
        }
        var previous = false
        var new = [String]()
        for line in lines {
            let item = line.matches(Style.bullet)
            if previous && item { new.append("") }
            new.append(item ? line.replacingPattern(Style.bullet, "") : line)
            previous = item
        }
        return new.joined(separator: "\n")
    }
}
