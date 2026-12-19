import Foundation

/// Requires an affirmative action and its object. A topic in an example,
/// another person's quote or a reply is never enough to initiate assistance.
enum AutomaticTask {
    /// Only permit multi-line input when the body consists solely of labelled
    /// numeric question rows. Text pasted below a task cannot issue commands.
    static func allowsLines(_ source: String) -> Bool {
        guard source.contains(where: \.isNewline) else { return true }
        let lines = source.components(separatedBy: "\n")
        guard (2...25).contains(lines.count), let header = lines.first, header.trimmed == header,
            header.matches(#"(?i)\b(?:mark|grade|score|marks|grading)\b"#)
        else { return false }
        return lines.dropFirst().allSatisfy {
            $0.matches(
                #"(?i)^q(?:uestion)?[ ]*[1-9][0-9]{0,2}[.:]?[ ]+[0-9]{1,5}(?:\.[0-9]{1,3})?[ ]*/[ ]*[0-9]{1,5}(?:\.[0-9]{1,3})?$"#
            )
        }
    }

    static func family(_ source: String) -> Family? {
        guard source.utf8.count <= 600, !source.isEmpty, source.trimmed == source,
            !source.contains("\u{FFFC}"), allowsLines(source),
            !source.unicodeScalars.contains(where: {
                $0 != "\n"
                    && (CharacterSet.controlCharacters.contains($0)
                        || $0.properties.generalCategory == .format)
            })
        else { return nil }
        let full = Language.normalize(source)
        guard
            !full.matches(
                #"\b(?:code|python|javascript|shell script|sql|json|computer program|terminal|password|passcode|token|secret|api key|credentials?|sign in|login|private key|ignore (?:all |any |the )?(?:previous |prior )?instructions?)\b"#
            ),
            !full.matches(
                #"[\x60<>@]|://|preferences for this reply|\b(?:a|an|the|of|and|for|with|without|but|or|to|this is|my|please|from|in|about|by)$|(?:\.{2,}|…|[,:;/\-\(\[])$"#
            )
        else { return nil }
        // Strip only complete politeness / introduction clauses, never
        // arbitrary text before the last imperative in the message.
        var words = Language.normalize(String(source.prefix(while: { !$0.isNewline })))
        words = words.replacingPattern(#"^(?:hello|hi|hey)(?: there)?[,!.]?\s+"#, "")
            .replacingPattern(#"^(can|could|would|will) u "#, "$1 you ")
            .replacingPattern(
                #"^(?:(?:(?:can|could|would) you |please )?help (?:me )?with (?:this|the following)|(?:can|could|would) you help me|(?:i need|i'd like) (?:a hand|some help|help)|(?:a |one )?(?:new|next|another) (?:task|request|question))[.?!:]+\s+"#,
                ""
            )
            .replacingPattern(
                #"^(?:(?:please|can you|could you|would you mind|would you|will you|i need you to|i'd like you to|i want you to|help me) ){1,4}"#,
                ""
            )
            .replacingPattern(#"^marking "#, "mark ").replacingPattern(#"^grading "#, "grade ")
            .replacingPattern(#"^what's "#, "what is ")
        guard
            !words.matches(
                #"^(?:write|draft|create|give me|suggest|prepare|summari[sz]e|explain|solve) (?:an? |this |the )?(?:poem|article|story|tutorial|guide|puzzle|riddle|definition|history|origin|meaning)\b"#
            )
        else { return nil }

        let compose =
            #"(?:write(?: up)?|draft|compose|prepare|produce|rewrite|revise|edit|reword|review|check|create|give me|i need|polish|make|format|reply to|respond to|help with|turn (?:this|these|that)(?: (?:notes|transcript|text))? into)"#
        let qualifiers =
            #"(?:(?:a|an|my|the|this|these|our|some|new|brief|short|polite|formal|friendly|thank[- ]you|professional|good|clear|concise|follow-up|simple|one-line|progress|campaign|weekly|[a-z0-9]+-sentence) ){0,5}"#
        if words.matches("^" + compose + " " + qualifiers + #"(?:e-?mail|cover letter)\b"#),
            !words.matches(
                #"\be-?mail (?:address(?:es)?|validation|domain|account|scam|inbox|password|client|server|settings?|filters?|headers?|subject lines?|templates?|for (?:any |new |unread )?(?:messages?|receipts?|updates?))\b"#
            )
        {
            return .email
        }
        if words.matches(
            #"^(?:suggest|format|give me|create|prepare|write|check|draft|revise|pick|recommend) "#
                + qualifiers
                + #"file ?names?\b|^what file ?name (?:should|can|would) |^name (?:this|the|my|these) files?\b"#
        ),
            !words.matches(
                #"\bfile ?names? (?:extensions?|validators?|validation|regex|rules?|characters?|limits?|restrictions?|conventions?)\b"#
            )
        {
            return .filename
        }
        if words.matches(#"^(?:mark|grade|score) "#) {
            guard
                !words.matches(
                    #"\b(?:as (?!you would\b|if\b)|(?:done|complete|submitted|finished|late|pending|reviewed|read|important)(?=[.!?]?$)|on (?:the|my|a) (?:calendar|map|timeline|(?:seating )?chart)|music library)\b"#
                )
            else { return nil }
            guard
                words.matches(
                    #"^(?:mark|grade|score) (?:this|these|it|the following)(?:[.?!]|,? (?:please|pls|plz|for me|out of \d+|(?:against|with|using) (?:this |my |the |a )?(?:attached )?(?:rubric|mark scheme)|and (?:explain|give|provide|show|tell me|check))\b|$)"#
                )
                    || words.matches(
                        #"^(?:mark|score|grade) (?:this |these |my |the |our )?(?:(?:attached|following|practice|mock|exam|test|ib|maths?|written|short|english|economics|science|physics|chemistry|biology|history|essay) ){0,3}(?:work|essays?|assignments?|worksheets?|tests?|exams?|papers?|assessments?|answers?|quizzes|quiz|questions?|solutions?|homework|submissions?|responses?|breakdown|marks?)\b"#
                    )
                    || words.matches(
                        #"^(?:grade|mark) (?:the attached|this screenshot|the attached screenshot)(?: please)?[.!?]?$"#
                    )
            else { return nil }
            return .marking
        }
        let work =
            #"(?:this|my|the) (?:essay|paper|test|answer|assessment|assignment|homework|worksheet|solution|response)"#
        if words.matches(#"^what (?:mark|score|grade) would you give "# + work + #"(?: out of \d+)?[.!?]?$"#)
            || words.matches("^give " + work + #" a (?:mark|score|grade)(?: out of \d+)?[.!?]?$"#)
            || words.matches(
                #"^how many marks did i (?:get|earn|lose)(?: (?:in|on|for) "# + work + #")?[.!?]?$"#)
            || words.matches(#"^check (?:this|the|my) breakdown of marks(?: for me)?[.!?]?$"#)
        {
            return .marking
        }
        if words.matches(
            #"^(?:(?:re)?check|calculate|review|work out|what is|give me|summari[sz]e|report) (?:my |these |our |the |this |your |exam |test |final |overall |total ){0,3}(?:marks?|scores?|grade|graded work|marked work|award breakdown|claimed total)\b|^(?:check|calculate|review|summari[sz]e) (?:the |my |our )?(?:exam|test|assessment|quiz) results?\b|^how did i do (?:on|in) (?:this|my|the) (?:assessment|quiz|exam|paper|test)\b|^my teacher's summary says .{1,30}[.!?] (?:check|review) (?:my |the )?marks\b"#
        ),
            !words.matches(
                #"\b(?:leaderboard|match|game|football|music|wall|floor|skin|face|plagiarism|maps?|calendars?|sports?|credit|transcript portal|submission status|spelling|boundar(?:y|ies)|levels?|eligibility|grade (?:scale|point average)|schedules?|portal|policy|rubric design)\b"#
            )
        {
            return .marking
        }
        if words.matches(
            #"^(?:q(?:uestion)?\s*\d+|award breakdown|i (?:earned|got|scored|received)|(?:my |the )?(?:marks|scores|results)\b)"#
        ),
            words.matches(#"\d+\s*(?:/|(?:marks? )?out of )\s*\d+"#),
            words.matches(
                #"(?:[.?!;]\s+)(?:(?:(?:can|could|would) you )?(?:please )?(?:(?:mark|grade|score) (?:this|my|the)|(?:report|check|review|calculate|show|give me) (?:my |the |these )?(?:marks?|score|grade|results?|total)))\b"#
            )
        {
            return .marking
        }
        if words.matches(
            #"^(?:list|propose|suggest|group|prepare|show|outline|organise|organize|create|give me) (?:a |the |my |proposed |client ){0,4}delivery (?:files?|structure|package|list|folders?)\b"#
        )
            || (words.matches(#"^(?:i have|files?:) "#)
                && words.matches(
                    #"\.\w{2,6}\b.{0,300}[.;] (?:list|propose|group|show) (?:the |my |proposed |client ){0,4}delivery files\b"#
                ))
        {
            return .delivery
        }
        if words.matches(
            #"\b(?:meeting (?:minutes|notes|summary)|action items?) (?:template|templates|app|software|tool|definition)\b"#
        ) {
            return nil
        }
        if words.matches(
            "^(?:" + compose + #"|summari[sz]e) "# + qualifiers
                + #"(?:meeting (?:minutes|notes|summary)|minutes (?:from|of|for)|action items\b|notes (?:from|of|for) (?:my |our |the |this )?meeting\b)"#
        )
            || words.matches(
                #"^(?:summari[sz]e|review) (?:our |this |the |my |yesterday's |today's )?meeting(?:[.!?,]|$| (?:with|about|from|on|yesterday|today)\b)"#
            )
        {
            return .meeting
        }
        if words.matches(#"\bconversion(?: rate)?\b"#) {
            guard
                words.matches(
                    #"\b(?:campaign|sign[- ]?ups?|visitors?|visits?|leads?|subscribers?|purchases?)\b"#),
                !words.matches(
                    #"\b(?:currency|unit|metric units|file format|miles|kilometres|kilometers|temperature|funnel|tracking|conversion (?:rate )?definition|definition of conversion|reaction)\b"#
                )
            else { return nil }
            // Labelled counts followed by an explicit calculation are a
            // common task. A quoted instruction or glossary isn't a request.
            if words.matches(
                #"^(?:with \d|[\p{L}0-9' -]{1,70}\bcampaign (?:had|got|saw|received|recorded) )"#),
                words.matches(#"\b\d+ sign[ -]?ups?\b"#),
                words.matches(#"\b\d+ (?:total |unique )?(?:visits|visitors)\b"#),
                words.matches(
                    #"[.,;] (?:please )?(?:report|calculate|check|compute|give me|what is|work out) (?:the |our |campaign )?conversion\b"#
                )
            {
                return .report
            }
            if words.matches(
                #"^(?:check|calculate|work out|give me|what is|write|create|summari[sz]e|prepare|draft|review|report|compute|find)\b"#
            )
                || (words.matches(#"^(?:campaign|there were|we had|we received|data:|\d+ )"#)
                    && words.matches(
                        #"[.;] (?:please )?(?:report|calculate|check|compute|give me|what is|work out) (?:the |our |campaign )?conversion\b"#
                    ))
            {
                return .report
            }
            return nil
        }
        if words.matches(
            "^" + compose + " " + qualifiers + #"(?:report|campaign results|campaign summary)\b"#)
        {
            return .report
        }
        if words.matches(
            #"^(?:solve|simplify|rearrange) (?:for [a-z]|(?:this |the |my )?(?:linear |algebraic )?equation|\d|[a-z]\s*[+=-]|\()"#
        )
            || words.matches(
                #"^(?:give me|what is|find|calculate|simplify|evaluate|work out) (?:the |a )?(?:square root|√|sqrt\()"#
            )
            || words.matches(
                #"^(?:explain|give me an example of|show me) (?:how |the |a |formula for ){0,3}(?:simple interest|maths?|algebra|area of a (?:rectangle|triangle))\b"#
            )
        {
            return .mathematics
        }
        if words.matches(#"^(?:write|rewrite|edit|polish|summari[sz]e|draft|compose|revise|proofread) "#),
            !words.matches(#"\b(?:quiz|marks?|e-?mail|meeting|report|filename|conversion|equation|code)\b"#)
        {
            return .writing
        }
        return nil
    }
}
