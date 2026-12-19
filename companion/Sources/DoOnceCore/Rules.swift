import Foundation

public enum Family: String, CaseIterable, Codable, Sendable, Identifiable {
    case auto, writing, marking, email, meeting, report, filename, mathematics, delivery
    public var id: Self { self }
    public var title: String {
        switch self {
        case .auto: "Automatic"
        case .writing: "General writing"
        case .marking: "Marking"
        case .email: "Email"
        case .meeting: "Meeting notes"
        case .report: "Reports"
        case .filename: "Filenames"
        case .mathematics: "Maths"
        case .delivery: "Delivery lists"
        }
    }
}

public enum Topic: String, CaseIterable, Codable, Sendable, Identifiable {
    case score, spelling, signoff, lists, dash, bold, heading, conversion, precision
    case emailSpelling, subject, currency, separator, date, meetingOrder, reportPrecision, scoreFormat
    case breakdown, claim, example, root, algebra, spreadsheets, structure
    public var id: Self { self }
    public var title: String {
        switch self {
        case .score: "Score placement"
        case .spelling: "Spelling"
        case .signoff: "Email sign-off"
        case .lists: "Meeting lists"
        case .dash: "Em dashes"
        case .bold: "Bold text"
        case .heading: "Report heading"
        case .conversion: "Conversion rate"
        case .precision: "Conversion precision"
        case .emailSpelling: "Email spelling"
        case .subject: "Email subject line"
        case .currency: "Hong Kong amounts"
        case .separator: "Filename separators"
        case .date: "Filename dates"
        case .meetingOrder: "Meeting section order"
        case .reportPrecision: "Report percentages"
        case .scoreFormat: "Single assessment score"
        case .breakdown: "Question breakdown"
        case .claim: "Claimed totals"
        case .example: "Worked examples"
        case .root: "Square roots"
        case .algebra: "Algebra steps"
        case .spreadsheets: "Delivery spreadsheets"
        case .structure: "Delivery folders"
        }
    }
    public var family: Family {
        switch self {
        case .score, .scoreFormat, .breakdown, .claim: .marking
        case .root, .example, .algebra: .mathematics
        case .spreadsheets, .structure: .delivery
        case .signoff, .emailSpelling, .subject: .email
        case .lists, .meetingOrder: .meeting
        case .heading, .conversion, .precision, .currency, .reportPrecision: .report
        case .separator, .date: .filename
        case .spelling, .dash, .bold: .writing
        }
    }
    public var choices: [Choice] { Choice.allCases.filter { $0.topic == self } }
}

// Only these fixed instructions may enter a provider draft. Dictionary text stays local.
public enum Choice: String, CaseIterable, Codable, Sendable, Identifiable {
    case scoreFirst, scoreLast, british, american, kindRegards, bestWishes, bestRegards
    case bullets, numbered, commas, hyphens, plain, findings, results, visitors, visits, oneDecimal,
        twoDecimals
    case emailBritish, emailAmerican, includeSubject, noSubject, hkd, hkDollar, underscores, dashSeparator,
        isoDate,
        shortDate
    case paragraphs, actionsFirst, decisionsFirst, reportOne, reportTwo, fraction, percentageOnly
    case questions, overall, addition, corrected, workedExample, generalRule, exactRoot, decimalRoot
    case rearrange, solutionOnly, includeSheets, excludeSheets, byType, flat
    public var id: Self { self }
    public var topic: Topic {
        switch self {
        case .scoreFirst, .scoreLast: .score
        case .british, .american: .spelling
        case .kindRegards, .bestWishes, .bestRegards: .signoff
        case .bullets, .numbered, .paragraphs: .lists
        case .actionsFirst, .decisionsFirst: .meetingOrder
        case .reportOne, .reportTwo: .reportPrecision
        case .fraction, .percentageOnly: .scoreFormat
        case .questions, .overall: .breakdown
        case .addition, .corrected: .claim
        case .workedExample, .generalRule: .example
        case .exactRoot, .decimalRoot: .root
        case .rearrange, .solutionOnly: .algebra
        case .includeSheets, .excludeSheets: .spreadsheets
        case .byType, .flat: .structure
        case .commas, .hyphens: .dash
        case .plain: .bold
        case .findings, .results: .heading
        case .visitors, .visits: .conversion
        case .oneDecimal, .twoDecimals: .precision
        case .emailBritish, .emailAmerican: .emailSpelling
        case .includeSubject, .noSubject: .subject
        case .hkd, .hkDollar: .currency
        case .underscores, .dashSeparator: .separator
        case .isoDate, .shortDate: .date
        }
    }
    public var label: String {
        switch self {
        case .scoreFirst: "Total first"
        case .scoreLast: "Total last"
        case .british: "British English"
        case .american: "American English"
        case .kindRegards: "Kind regards"
        case .bestRegards: "Best regards"
        case .bestWishes: "Best wishes"
        case .bullets: "Bullet points"
        case .numbered: "Numbered list"
        case .commas: "Replace with commas"
        case .hyphens: "Replace with hyphens"
        case .plain: "Remove bold"
        case .findings: "Findings"
        case .results: "Results"
        case .visitors: "Per unique visitor"
        case .visits: "Per visit"
        case .oneDecimal: "One decimal place"
        case .twoDecimals: "Two decimal places"
        case .emailBritish: "British spelling in emails"
        case .emailAmerican: "American spelling in emails"
        case .includeSubject: "Subject first"
        case .noSubject: "Omit subject line"
        case .hkd: "HKD 400"
        case .hkDollar: "HK$400"
        case .underscores: "Monthly_Report"
        case .dashSeparator: "Monthly-Report"
        case .isoDate: "2026-12-04"
        case .shortDate: "4 Dec 2026"
        case .paragraphs: "Prose paragraphs"
        case .actionsFirst: "Actions first"
        case .decisionsFirst: "Decisions first"
        case .reportOne: "One decimal in reports"
        case .reportTwo: "Two decimals in reports"
        case .fraction: "Fraction only"
        case .percentageOnly: "Percentage only"
        case .questions: "Show each question"
        case .overall: "Overall mark only"
        case .addition: "Show addition"
        case .corrected: "Corrected total only"
        case .workedExample: "Include an example"
        case .generalRule: "Rule only"
        case .exactRoot: "Exact square root"
        case .decimalRoot: "Two decimal places"
        case .rearrange: "Show rearrangement"
        case .solutionOnly: "Answer only"
        case .includeSheets: "Include spreadsheets"
        case .excludeSheets: "Exclude spreadsheets"
        case .byType: "Group by file type"
        case .flat: "Flat list"
        }
    }
    public var instruction: String {
        switch self {
        case .scoreFirst: "Show the total score on the first line, once, as earned/possible."
        case .scoreLast: "Show the total score on the final line, once, as earned/possible."
        case .british, .american: "Use \(label) spelling."
        case .kindRegards, .bestRegards, .bestWishes: "Sign off with “\(label)”."
        case .bullets: "Use bullet points for meeting notes."
        case .numbered: "Number the meeting notes."
        case .commas: "Use commas instead of em dashes."
        case .hyphens: "Use spaced hyphens instead of em dashes."
        case .plain: "Avoid bold formatting."
        case .findings, .results: "Use “\(label)” for the first report heading."
        case .visitors: "Calculate conversion as sign-ups divided by unique visitors."
        case .visits: "Calculate conversion as sign-ups divided by total visits."
        case .oneDecimal: "Give the conversion percentage to one decimal place."
        case .twoDecimals: "Give the conversion percentage to two decimal places."
        case .emailBritish, .emailAmerican: "Use \(label)."
        case .includeSubject: "Start with a Subject line."
        case .noSubject: "Omit the Subject line."
        case .hkd: "Use HKD before amounts in Hong Kong dollars."
        case .hkDollar: "Use HK$ before amounts in Hong Kong dollars."
        case .underscores: "Join words in the filename with underscores."
        case .dashSeparator: "Join words in the filename with hyphens."
        case .isoDate: "Start the filename with a date formatted YYYY-MM-DD."
        case .paragraphs: "Write meeting notes as prose paragraphs."
        case .actionsFirst: "Put the Action items section before Decisions."
        case .decisionsFirst: "Put Decisions before the Action items section."
        case .reportOne: "Give report percentages to one decimal place."
        case .reportTwo: "Give report percentages to two decimal places."
        case .questions: "Show every question on a separate line."
        case .overall: "Give only the overall mark."
        case .addition: "Check the claimed total and show the addition."
        case .corrected: "Give only the corrected mark without arithmetic."
        case .workedExample: "Include a worked numerical example."
        case .generalRule: "Give only the general rule without an example."
        case .exactRoot: "Give the square root in simplest exact form."
        case .decimalRoot: "Give the square root to two decimal places."
        case .rearrange: "Show the rearrangement before the algebra answer."
        case .solutionOnly: "Give only the final algebra answer."
        case .includeSheets: "Include working spreadsheets in the proposed list."
        case .excludeSheets: "Exclude working spreadsheets from the proposed list."
        case .byType: "Group proposed filenames by file type."
        case .flat: "Use a flat list of proposed filenames."
        case .fraction: "Give the single assessment score as a fraction only."
        case .percentageOnly: "Give the single assessment score as a percentage only."
        case .shortDate: "Start the filename with a date formatted like 4 Dec 2026."
        }
    }
}

public enum Origin: String, Codable, Sendable {
    case instruction, edit, manual
}

public struct Entry: Codable, Sendable, Equatable, Identifiable {
    public var id: Topic { choice.topic }
    public let choice: Choice
    public let origin: Origin
    public var enabled: Bool
}

public struct Term: Codable, Sendable, Equatable, Identifiable {
    public var id: String { original.lowercased() }
    public let original: String
    public let replacement: String
    public var enabled: Bool
    public init?(_ source: String, _ target: String) {
        let a = source.trimmed
        let b = target.trimmed
        // No sentence-sized entries, numbers, URLs, control characters or templates.
        guard a != b, Self.valid(a), Self.valid(b) else { return nil }
        original = a
        replacement = b
        enabled = true
    }
    static func valid(_ s: String) -> Bool {
        (2...40).contains(s.count)
            && s.matches(#"^[\p{L}][\p{L}\p{M}'’-]*(?: [\p{L}][\p{L}\p{M}'’-]*){0,2}$"#)
    }
}

public enum LocalError: String, Error, LocalizedError {
    case invalid = "The local dictionary could not be validated. It was left unchanged."
    case unsafe = "DoOnce needs a private, writable local folder without links."
    case stale = "Another change was saved. Reload the dictionary before trying again."
    case write = "Could not save locally. Check free space and permissions."
    case conflict = "These terms overlap or form a replacement loop. Remove the earlier term first."
    case capacity = "This dictionary already has 500 terms."
    public var errorDescription: String? { rawValue }
}

public struct Library: Codable, Equatable, Sendable {
    public private(set) var entries: [Entry] = []
    public private(set) var terms: [Term] = []
    public internal(set) var revision = UUID()
    private var schema = 1
    public init() {}
    public var count: Int { entries.count + terms.count }

    /// Even a local overlay in a browser must never contain private word pairs.
    public var fixedPreferences: Self {
        var copy = self
        copy.terms.removeAll()
        return copy
    }

    /// Confirmed chat corrections never turn disabled topics back on or
    /// overwrite what a person deliberately paused.
    @discardableResult public mutating func learnConfirmed(_ choices: [Choice]) -> [Choice] {
        var changes = [Choice]()
        for choice in choices {
            if let old = entries.first(where: { $0.id == choice.topic }), !old.enabled || old.choice == choice
            {
                continue
            }
            set(choice, origin: .instruction)
            changes.append(choice)
        }
        return changes
    }

    public mutating func set(_ choice: Choice, origin: Origin = .manual) {
        if let index = entries.firstIndex(where: { $0.id == choice.topic }) {
            if entries[index].choice == choice { return }
            entries[index] = Entry(choice: choice, origin: origin, enabled: entries[index].enabled)
        } else {
            entries.append(Entry(choice: choice, origin: origin, enabled: true))
        }
    }
    public mutating func remove(_ topic: Topic) { entries.removeAll { $0.id == topic } }
    public mutating func removeTerm(_ key: String) { terms.removeAll { $0.id == key } }
    public mutating func toggle(_ topic: Topic) {
        if let i = entries.firstIndex(where: { $0.id == topic }) { entries[i].enabled.toggle() }
    }
    public mutating func toggleTerm(_ key: String) {
        if let i = terms.firstIndex(where: { $0.id == key }) { terms[i].enabled.toggle() }
    }
    public mutating func add(_ term: Term) throws {
        var next = terms.filter { $0.id != term.id }
        guard next.count < 500 else { throw LocalError.capacity }
        // Simultaneous replacements must stay stable across repeated checks.
        if next.contains(where: { prior in
            Self.contains(prior.replacement, term.original) || Self.contains(term.replacement, prior.original)
                || Self.contains(prior.original, term.original)
                || Self.contains(term.original, prior.original)
        }) {
            throw LocalError.conflict
        }
        guard term.id == term.replacement.lowercased() || !Self.contains(term.replacement, term.original)
        else { throw LocalError.conflict }
        next.append(term)
        terms = next
    }
    private static func contains(_ s: String, _ needle: String) -> Bool {
        (" " + s.lowercased() + " ").contains(" " + needle.lowercased() + " ")
    }
    func validate() throws {
        guard schema == 1, Set(entries.map(\.id)).count == entries.count,
            Set(terms.map(\.id)).count == terms.count, terms.count <= 500
        else { throw LocalError.invalid }
        // Up to three words per side. Validate full stores in linear time by looking
        // up complete source phrases in each source and replacement's contiguous spans.
        let keys = Set(terms.map(\.id))
        for term in terms {
            guard let validated = Term(term.original, term.replacement),
                validated.original == term.original, validated.replacement == term.replacement
            else {
                throw LocalError.invalid
            }
            for value in [term.id, term.replacement.lowercased()] {
                let parts = value.split(separator: " ")
                for i in parts.indices {
                    for j in i..<parts.count {
                        let phrase = parts[i...j].joined(separator: " ")
                        if keys.contains(phrase) && !(phrase == term.id && phrase == value) {
                            throw LocalError.conflict
                        }
                    }
                }
            }
        }
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
    func matches(_ pattern: String) -> Bool { range(of: pattern, options: .regularExpression) != nil }
    func replacingPattern(_ pattern: String, _ replacement: String) -> String {
        replacingOccurrences(of: pattern, with: replacement, options: .regularExpression)
    }
}
