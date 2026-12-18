import Foundation

/// Ephemeral input, deliberately not Codable. The two snapshots are forgotten on close.
/// Deciding what to remember and what to apply this time are independent.
public struct Draft: Equatable, Sendable {
    public var prompt = ""
    public var reply = ""
    public var family: Family = .auto
    public var edit: String?
    public var baseline: String?
    public var editing: Bool { edit != nil }
    public init() {}
    public mutating func startEditing(_ result: CheckedReply) {
        baseline = result.text
        edit = result.text
    }
    public mutating func stopEditing() {
        baseline = nil
        edit = nil
    }

    public func review(using saved: Library) -> Review {
        let original = Intent(library: saved, prompt: prompt, family: family, reply: reply)
        guard let baseline, let edit else {
            return Review(intent: original, result: Engine.check(reply, intent: original))
        }
        let change = Edit.detect(before: baseline, after: edit, family: original.family)
        var candidate = saved
        if let change {
            do {
                try change.apply(to: &candidate)
            } catch {
                return Review(
                    intent: original,
                    result: CheckedReply(
                        text: edit, status: .blocked, checks: [],
                        issue: "Conflicting dictionary entry. Review your terms before using this correction."))
            }
        }
        let next = Intent(library: candidate, prompt: prompt, family: original.family, reply: edit)
        let result = Engine.check(edit, intent: next)
        let once = Language.temporary(Language.normalize(prompt))
        // For an approved spelling fix, the old token may now be gone. Verify the
        // proposed pair reproduces the user's entire edit before labelling that check.
        if case .term = change, !result.allowed && result.status == .unmatched {
            let replay = Engine.check(baseline, intent: next)
            if replay.allowed && replay.text == edit {
                return Review(
                    intent: next,
                    result: CheckedReply(text: edit, status: .passed, checks: replay.checks, issue: nil),
                    suggestion: once ? nil : change, updated: once ? nil : candidate)
            }
        }
        guard let change, candidate != saved, result.allowed, result.text == edit else {
            return Review(intent: next, result: result)
        }
        if case .rule(let rule) = change, !next.choices.contains(rule) || next.overrides.contains(rule.topic) {
            return Review(intent: next, result: result)
        }
        return Review(
            intent: next, result: result, suggestion: once ? nil : change, updated: once ? nil : candidate)
    }
}

public struct Review: Equatable, Sendable {
    public let intent: Intent
    public let result: CheckedReply
    public let suggestion: Edit?
    public let updated: Library?
    init(intent: Intent, result: CheckedReply, suggestion: Edit? = nil, updated: Library? = nil) {
        self.intent = intent
        self.result = result
        self.suggestion = suggestion
        self.updated = updated
    }
    public var rememberByDefault: Bool {
        if case .rule = suggestion { return true }
        return false
    }

    /// Called synchronously at a checked handoff. Nothing goes to the pasteboard
    /// until the displayed preview is reproduced against the current revision.
    public func transfer(
        _ draft: Draft, library: Library, store: LocalStore?,
        remember: Bool
    ) throws -> Transfer {
        let current = try store?.load() ?? library
        guard current == library || (current.count == 0 && library.count == 0) else { throw LocalError.stale }
        guard result.allowed, self == draft.review(using: library) else { throw LocalError.stale }
        if remember, let updated {
            let saved = try store?.save(updated, replacing: library) ?? updated
            return Transfer(text: result.text, library: saved)
        }
        return Transfer(text: result.text, library: library)
    }
}

public struct Transfer: Equatable, Sendable {
    public let text: String
    public let library: Library
}
