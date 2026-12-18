import Foundation

/// An explicit, per-app consent set is required in addition to macOS permission.
/// Never accept a generic text area or a browser title as proof of a composer.
public enum Provider: String, CaseIterable, Identifiable, Sendable {
    case chatGPT = "ChatGPT"
    case claude = "Claude"
    case gemini = "Gemini"
    public var id: Self { self }
    public var team: String {
        switch self {
        case .chatGPT: "2DC432GLL2"
        case .claude: "Q6L2SF6YDW"
        case .gemini: "EQHXZ8M8AV"
        }
    }
    public var identifiers: Set<String> {
        switch self {
        case .chatGPT: ["com.openai.chat", "com.openai.codex"]
        case .claude: ["com.anthropic.claudefordesktop"]
        case .gemini: ["com.google.GeminiMacOS"]
        }
    }
    public func accepts(role: String, subrole: String, labels: [String]) -> Bool {
        let exact: Set<String>
        switch self {
        case .chatGPT: exact = ["ask chatgpt", "ask anything", "message chatgpt", "work with chatgpt"]
        case .claude: exact = ["message claude", "reply to claude", "ask claude", "how can i help you today?"]
        case .gemini: exact = ["ask gemini", "message gemini", "enter a prompt for gemini"]
        }
        guard role == "AXTextArea", subrole == "" || subrole == "AXStandardTextArea" else { return false }
        let all = labels.map { $0.trimmed.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "….")) }
        guard
            !all.contains(where: {
                $0.matches(#"\b(?:password|secure|secret|token|login|codex|code|cowork|terminal)\b"#)
            })
        else { return false }
        return !exact.isDisjoint(with: all)
    }
}

public enum AssistAction: Equatable, Sendable {
    case learn([Choice])
    case prepare(String)
}

/// Ephemeral state for one identified, focused composer. Never infer "sent" from a
/// cleared field. One action per draft, including after a user removes a suggestion.
public struct Assist: Sendable {
    private var value = ""
    private var since = 0.0
    private var handled = false
    public init() {}
    public mutating func reset() { self = Assist() }

    public mutating func sample(
        _ draft: String, time: Double, library: Library,
        learn: Bool, prepare: Bool
    ) -> AssistAction? {
        if draft.isEmpty {
            reset()
            return nil
        }
        guard !handled, learn || prepare, draft.utf8.count <= 600,
            !draft.contains(where: \.isNewline)
        else {
            if draft.contains(Intent.marker) { handled = true }
            value = ""
            return nil
        }
        guard draft == value else {
            since = time
            value = draft
            return nil
        }
        guard time - since >= 1.6 else { return nil }
        let choices = Language.corrections(draft)
        if !choices.isEmpty {
            guard learn else { return nil }
            handled = true
            value = ""
            return .learn(choices)
        }
        guard prepare else { return nil }
        let task = Intent(library: library, prompt: draft)
        guard task.canPrepareAutomatically else { return nil }
        handled = true
        value = ""
        return .prepare(task.prepared)
    }
}
