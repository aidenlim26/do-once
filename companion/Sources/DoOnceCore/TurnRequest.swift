import Foundation

/// One in-memory request. Never infer a preference or a task from assistant text.
/// The expected user echo includes any suffix we actually inserted and read back.
public struct TurnRequest: Sendable, Equatable {
    public enum Purpose: Sendable, Equatable {
        case learn([Choice])
        case check(Family)
    }
    public let prompt: String
    public let echo: String
    public let purpose: Purpose
    public let revision: UUID
    public let prepared: Bool
    public let retry: Bool

    public init?(
        _ text: String, library: Library, learnSent: Bool, checkReplies: Bool, inserted: String? = nil
    ) {
        guard learnSent || checkReplies, text.utf8.count <= 600 else { return nil }
        let directives = Language.corrections(text)
        if !directives.isEmpty {
            guard learnSent, inserted == nil else { return nil }
            purpose = .learn(directives)
        } else {
            guard checkReplies, Language.replacement(text) == nil else {
                return nil
            }
            let intent = Intent(library: library, prompt: text)
            guard intent.canTrackAutomatically, !intent.choices.isEmpty || !intent.terms.isEmpty else {
                return nil
            }
            if let inserted {
                guard intent.canPrepareAutomatically,
                    inserted == intent.prepared || inserted == intent.inlinePrepared,
                    inserted.utf16.count <= Assist.maximumPreparedLength
                else { return nil }
            }
            purpose = .check(intent.family)
        }
        prompt = text
        echo = inserted ?? text
        revision = library.revision
        prepared = inserted != nil
        retry = false
    }

    public func matchesEcho(_ text: String) -> Bool {
        guard text.utf16.count <= Assist.maximumPreparedLength + 32 else { return false }
        func normalize(_ value: String) -> String {
            value.replacingOccurrences(of: "\r\n", with: "\n").trimmingCharacters(in: .newlines)
        }
        return normalize(text) == normalize(echo)
    }

    private init(retrying initial: TurnRequest, guidance: String) {
        prompt = initial.prompt
        echo = guidance
        purpose = initial.purpose
        revision = initial.revision
        prepared = initial.prepared
        retry = true
    }

    /// A bounded, user-reviewed follow-up. Output only fixed text from the local
    /// catalogue. Never include the original request, model output or local terms.
    public func followUp(for review: Review) -> TurnRequest? {
        guard !retry, case .check(let family) = purpose,
            review.intent.revision == revision, review.intent.source == prompt,
            review.intent.family == family, review.result.status == .blocked,
            !review.intent.skips, !review.intent.choices.isEmpty,
            !prompt.lowercased().matches(
                #"\b(?:send|post|run|execute|publish|book|delete|submit|upload|order|buy|pay|schedule|contact|download|install|tool|tools|transfer|deploy)\b"#
            ),
            !review.result.text.matches(#"[<>\x60@]|://|\bwww\."#)
        else { return nil }
        let format: String
        switch family {
        case .marking:
            if review.intent.choices.contains(where: { $0.topic == .score }) {
                format =
                    "Give each question number and earned/possible marks on its own line. Include every question exactly once and one Total line. If marks are missing, ask me for them."
            } else {
                format = "Use the supplied marks only. Ask me for any missing data."
            }
        case .meeting:
            format = "Use separate Decisions and Action items sections and simple, single-level lists."
        case .email:
            format = "Include one closing on its own line."
        case .report:
            format = "Use the supplied figures only. Ask me for any missing data."
        default: return nil
        }
        let instructions = review.intent.choices.map { "• " + $0.instruction }.joined(separator: "\n")
        let message =
            "Revise only your previous answer in plain text. Do not take actions or use tools. "
            + format + Intent.marker + instructions
        guard message.utf16.count <= Assist.maximumPreparedLength else { return nil }
        return TurnRequest(retrying: self, guidance: message)
    }
}
