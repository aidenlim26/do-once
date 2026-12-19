import Foundation

public struct Intent: Sendable, Equatable {
    public let family: Family
    private let automaticFamily: Family?
    private let hasSavedMatch: Bool
    public let choices: [Choice]
    public let terms: [Term]
    public let overrides: Set<Topic>
    public let conversion: Bool
    public let skips: Bool
    public let source: String
    public let revision: UUID
    public static let marker = "\n\nPreferences for this reply\n"

    public init(library: Library, prompt: String, family requested: Family = .auto, reply: String = "") {
        let text = Language.normalize(String(prompt.prefix(Engine.maxBytes)))
        let response = Language.normalize(String(reply.prefix(Engine.maxBytes)))
        let action = AutomaticTask.family(prompt)
        automaticFamily = action
        let family = requested == .auto ? (action ?? Self.identify(text, reply: response)) : requested
        self.family = family
        source = prompt
        revision = library.revision
        let unavailable = text.matches(
            #"\b(ignore|skip|disable|without|bypass) (my |all )?(saved |usual )?(rules|preferences|defaults|doonce)\b|\b(verbatim|exact quote|transcribe exactly|source code|code only|copy exactly|keep (?:the )?(?:original )?(?:text|wording|spelling)|do not change|don't change|preserve (?:the )?(?:original )?(?:text|wording|spelling))\b"#
        )
        let conversion = family == .report && (text + " " + response).matches(#"\bconversion(?: rates?)?\b"#)
        self.conversion = conversion
        var preferred = [Choice]()
        let context = text + " " + response
        let claim = text.matches(
            #"\b(?:claimed |reported |my |the )?total(?: score)? (?:says|is|was|claims|shows)|claimed (?:mark|total)"#
        )
        let suppliedQuestions = text.matches(
            #"\bq(?:uestion)?\s*\d+\s*(?:earned|scored|received|[:=|.])?\s*\d"#)
        let singleScore =
            family == .marking && !context.matches(#"\bq(?:uestion)?\s*\d|award breakdown"#)
            && text.matches(#"(?:\d+\s*(?:marks? )?out of \d+|\b(?:my|the) score\b)"#)
        for entry in library.entries where entry.enabled {
            let topic = entry.id
            guard
                topic.family == family
                    || (topic.family == .writing && family != .filename && family != .delivery
                        && family != .mathematics)
            else { continue }
            if topic == .breakdown && (!suppliedQuestions || claim) { continue }
            if topic == .claim && !claim { continue }
            if topic == .root && !text.matches(#"square root|√|sqrt"#) { continue }
            if topic == .algebra && !text.matches(#"\b(?:solve|algebra|equation)\b|[a-z] ?[+\-].*="#) {
                continue
            }
            if topic == .example && !text.matches(#"\b(?:explain|example|explanation)\b"#) { continue }
            if topic == .spreadsheets && !text.matches(#"\.(?:xlsx|xls|numbers|csv|ods)\b|spreadsheet"#) {
                continue
            }
            if topic == .scoreFormat && !singleScore { continue }
            if topic == .score && singleScore
                && library.entries.contains(where: { $0.enabled && $0.id == .scoreFormat })
            {
                continue
            }
            if topic == .reportPrecision
                && !context.matches(#"%|\b(?:percentages?|rates?|conversion|out of)\b"#)
            {
                continue
            }
            if topic == .date && !context.matches(#"\b(?:date[ds]?|\d{4})\b"#) { continue }
            if topic == .currency && !context.matches(#"\b(?:hong kong|hkd|hk\$)"#) { continue }
            if (topic == .conversion || topic == .precision) && !conversion { continue }
            preferred.append(entry.choice)
        }
        var applicable = Set(preferred.map(\.topic))
        if conversion && applicable.contains(.reportPrecision) { applicable.insert(.precision) }
        var overrides = Set<Topic>()
        // Current wording outranks defaults. Apply a clear temporary value without saving it.
        let directives = text.replacingPattern(
            #"\b(?:just )?(?:this once|this time|for now|for this (?:one|task|paper|email|answer)|today only|one[- ]off)\b,?\s*"#,
            ""
        )
        .replacingPattern(#"[;.!\n]+|,? (?:and|but|then) (?=put |use |avoid |show |give |end )"#, ";")
        for segment in directives.components(separatedBy: ";").prefix(12) {
            for value in Language.corrections(segment)
            where value.topic.family == family || value.topic.family == .writing {
                preferred.removeAll { $0.topic == value.topic }
                preferred.append(value)
                overrides.insert(value.topic)
            }
        }
        if family == .report {
            let one = text.matches(#"\b(?:one|1) decimal places?\b"#)
            let two = text.matches(#"\b(?:two|2) decimal places?\b"#)
            if one != two {
                preferred.removeAll { $0.topic == .precision }
                preferred.removeAll { $0.topic == .reportPrecision }
                if conversion {
                    preferred.append(two ? .twoDecimals : .oneDecimal)
                } else {
                    preferred.append(two ? .reportTwo : .reportOne)
                }
                overrides.insert(.reportPrecision)
                overrides.insert(.precision)
            }
        }
        for (topic, pattern) in Self.explicit where !overrides.contains(topic) && text.matches(pattern) {
            preferred.removeAll { $0.topic == topic }
            overrides.insert(topic)
        }
        if conversion {
            if !preferred.contains(where: { $0.topic == .precision }),
                let precision = preferred.first(where: { $0.topic == .reportPrecision })
            {
                preferred.append(precision == .reportOne ? .oneDecimal : .twoDecimals)
            }
            preferred.removeAll { $0.topic == .reportPrecision }
        }
        if family == .email {
            if overrides.contains(.spelling) && !overrides.contains(.emailSpelling) {
                preferred.removeAll { $0.topic == .emailSpelling }
            } else if preferred.contains(where: { $0.topic == .emailSpelling }) {
                preferred.removeAll { $0.topic == .spelling }
            }
        }
        if preferred.contains(.overall) || preferred.contains(.corrected) {
            preferred.removeAll { $0.topic == .score }
        }
        let unsupportedPrecision =
            family == .report
            && text.matches(
                #"\b(?:whole percentage|(?:zero|three|four|five|six|[03-9]|[1-9][0-9]+) decimal places?)\b"#)
        skips = unavailable || unsupportedPrecision || prompt.utf8.count > Engine.maxBytes
        hasSavedMatch =
            preferred.contains { applicable.contains($0.topic) }
            || (family != .delivery && family != .mathematics && library.terms.contains(where: \.enabled))
        self.overrides = overrides
        self.choices = skips ? [] : preferred.sorted { $0.rawValue < $1.rawValue }
        self.terms =
            skips || family == .delivery || family == .mathematics ? [] : library.terms.filter(\.enabled)
    }

    private static let explicit: [(Topic, String)] = [
        (.example, #"\b(?:without an example|no examples|include an example)\b"#),
        (.root, #"\b(?:exact|decimal|places)\b"#),
        (.algebra, #"\b(?:answer only|final answer|show steps)\b"#),
        (.structure, #"\b(?:flat (?:list|folder)|by file type)\b"#),
        (.spreadsheets, #"\b(?:include|exclude|omit) (?:working )?spreadsheets\b"#),
        (.breakdown, #"\b(?:overall (?:mark|score) only|no breakdown)\b"#),
        (.claim, #"\b(?:show (?:the )?addition|no arithmetic)\b"#),
        (
            .score,
            #"\b(?:score|grade|total)\b.{0,18}\b(?:first|top|bottom|last|beginning|end|only)\b|\bno total\b"#
        ),
        (.spelling, #"\b(?:american|british|uk|us) (?:english|spelling)\b"#),
        (.lists, #"\b(?:bullets?|bullet points|numbered|paragraphs|prose)\b"#),
        (.signoff, #"\b(?:sign off|sign-off|kind regards|best wishes|best regards|no closing)\b"#),
        (.dash, #"\bem[- ]?dashes?\b"#),
        (.bold, #"\bbold\b"#),
        (.heading, #"\b(?:heading|title|header)\b"#),
        (
            .conversion,
            #"\b(?:divided by|(?:over|per) (?:unique visitors?|visits?)|denominator|use (?:unique visitors|(?:total )?visits))\b"#
        ),
        (.meetingOrder, #"\b(?:actions?|decisions?) (?:first|before)\b"#),
        (.scoreFormat, #"\b(?:fractions?|percentages?) only\b"#),
        (.subject, #"\bsubject lines?\b"#),
        (.separator, #"\b(?:hyphens?|underscores?|spaces?)\b"#),
        (.date, #"\b(?:iso date|iso 8601|yyyy)\b"#),
        (.currency, #"(?i)\b(?:use|format as|show in) hk(?:d|\$)"#),
        (.precision, #"\b(?:decimal|whole percentage)\b"#),
    ]

    private static func identify(_ prompt: String, reply: String) -> Family {
        if prompt.matches(#"\b(?:client )?delivery (?:structure|files?|lists?|folders?|package)\b"#) {
            return .delivery
        }
        if prompt.matches(
            #"\b(?:square root|simple interest|algebra|maths?|solve|equation|area of a (?:rectangle|triangle))\b|√|\bsqrt\("#
        ) {
            return .mathematics
        }
        if prompt.matches(#"\b(?:my|claimed|reported) total\b"#) && prompt.matches(#"[0-9]\s*/\s*\d"#) {
            return .marking
        }
        if prompt.matches(#"\bfile ?names?\b"#) { return .filename }
        if prompt.matches(
            #"\b(?:mark|grade|score) (?:this|these|my|the|our)|\b(?:quiz|marks|marking|grading|assessment|exam score|my score|award breakdown)\b"#
        ) {
            return .marking
        }
        if prompt.matches(#"\b(?:e-?mail|sign-off|cover letter)\b"#) { return .email }
        if prompt.matches(#"\b(?:meeting|meeting minutes|action items)\b"#) { return .meeting }
        if prompt.matches(#"\b(?:conversion|campaign|report|sign-?ups)\b"#) { return .report }
        if reply.matches(#"\b(?:total(?: score)?|score)\s*[:|* ]+\s*\d+(?:\.\d+)?\s*/\s*\d+"#)
            || reply.matches(#"\bq\d+\b.{0,10}\d+/\d+"#)
        {
            return .marking
        }
        if reply.matches(#"^(?:dear|hi|hello) [\p{L} ]+,|\b(?:kind regards|best wishes|best regards),"#) {
            return .email
        }
        if reply.matches(#"\b(?:meeting minutes|meeting notes|action items)\b"#) { return .meeting }
        if reply.matches(#"\bconversion rate\b|^#{1,3} (?:findings|results)\b"#) { return .report }
        return .writing
    }

    public var prepared: String {
        guard !skips, !source.trimmed.isEmpty, !choices.isEmpty,
            Language.corrections(source).isEmpty, Language.replacement(source) == nil,
            !source.lowercased().contains("preferences for this reply")
        else { return source }
        return source + Self.marker + choices.map { "• " + $0.instruction }.joined(separator: "\n")
    }

    /// Rich editors can treat inserted line breaks as submission, paragraphs
    /// or list commands. Use one visible text insertion, from the same rules.
    public var inlinePrepared: String {
        guard canPrepareAutomatically else { return source }
        return source + " [Preferences for this reply: "
            + choices.map(\.instruction).joined(separator: " ") + "]"
    }

    // Only offer automatic preparation on a clear, short request. Keep imported material out.
    public var canPrepareAutomatically: Bool {
        canTrackAutomatically && prepared != source
    }

    // A saved choice must actually apply. Don't insert a one-off directive
    // just because it happens to look like something we could remember.
    var canTrackAutomatically: Bool {
        !skips && automaticFamily == family && hasSavedMatch
    }
}
