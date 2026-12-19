import Foundation

public struct Intent: Sendable, Equatable {
    public let family: Family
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
        let family = requested == .auto ? Self.identify(text, reply: response) : requested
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

    // Only offer automatic preparation on a clear, short request. Keep imported material out.
    public var canPrepareAutomatically: Bool {
        canTrackAutomatically && prepared != source
    }

    /// A topic mention is enough for a manually reviewed suggestion. Automatic
    /// processing additionally needs evidence of the intended output.
    var canTrackAutomatically: Bool {
        guard !skips, Self.isPlainRequest(source) else { return false }
        let words = Language.normalize(source).replacingPattern(
            #"^(?:(?:please|can you|could you|would you) ){0,2}"#, "")
        if words.matches(#"^(?:mark|grade|score) "#) {
            guard family == .marking else { return false }
            if words.matches(
                #"^(?:mark|grade|score) (?:this|these|it|the following)(?:[.?!]|,? (?:please|for me|out of \d+|using (?:this|my|the) (?:rubric|mark scheme)|and (?:explain|give|provide|show|tell me|check))\b|$)"#
            ) {
                return true
            }
            return words.matches(
                #"^(?:mark|score|grade) (?:this |these |my |the |our )?(?:(?:attached|following|practice|mock|exam|test|maths?|written|short) ){0,3}(?:work|essays?|assignments?|tests?|exams?|papers?|assessments?|answers?|quizzes|quiz|questions?|solutions?|homework|submissions?|responses?|breakdown|marks?)\b"#
            )
                && !words.matches(#"\b(?:as (?:un)?read|on (?:the|my) calendar|as (?:done|complete))\b"#)
        }
        switch family {
        case .marking:
            return words.matches(
                #"\b(?:my marks|the marks|my score|exam score|my results|claimed total|award breakdown|question marks|grading|marked work|my grade)\b|\bq\d+\s*[:|.]?\s*\d"#
            )
                && words.matches(
                    #"^(?:my teacher's summary says|check|calculate|review|work out|what is|give me|summari[sz]e)\b"#
                )
        case .report:
            if conversion {
                return words.matches(
                    #"\b(?:campaign|sign[- ]?ups?|visitors?|visits?|leads?|subscribers?|purchases?)\b"#)
                    && words.matches(
                        #"^(?:check|calculate|work out|give me|what is|write|create|summari[sz]e|prepare|draft|review)\b"#
                    )
            }
            return words.matches(#"\b(?:report|campaign results|campaign summary)\b"#)
        case .meeting:
            return words.matches(
                #"\b(?:meeting notes|meeting minutes|minutes (?:from|of|for)|action items|notes (?:of|for|from) (?:the |our |my )?meeting)\b|^(?:summari[sz]e|review) (?:our |this |the |my )?meeting\b"#
            )
        case .email:
            return words.matches(
                #"^(?:write|draft|compose|prepare|rewrite|revise|edit|review|check|create|give me)\b"#)
                && !words.matches(#"\b(?:poem|story|article|essay|guide|tutorial) about\b"#)
        case .filename:
            return words.matches(#"^(?:suggest|format|give me|create|prepare|write|check|draft|revise)\b"#)
        default: return true
        }
    }

    static func isPlainRequest(_ source: String) -> Bool {
        guard !source.isEmpty, source.utf8.count <= 600, source.trimmed == source,
            !source.contains(where: \.isNewline), !source.contains("\u{FFFC}"),
            !source.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains)
        else { return false }
        let text = Language.normalize(source)
        return text.matches(
            #"^(?:(?:please|can you|could you|would you) ){0,2}(?:mark |grade |score |write |draft |compose |summari[sz]e |prepare |calculate |create |rewrite |revise |edit |check |give me |explain |solve |format |suggest |work out |review |what is |my teacher's summary says )"#
        )
            && !text.matches(
                #"\b(?:code|python|javascript|shell script|sql|json|computer program|terminal|password|passcode|token|secret|api key|credentials?|sign in|login|private key)\b"#
            )
            && !text.matches(
                #"[\x60<>@]|://|preferences for this reply|\b(?:a|an|the|of|and|for|with|without|but|or|to|this is|my|please|from|in|about|by)$|(?:\.{2,}|…|[,:;/\-\(\[])$"#
            )
    }
}
