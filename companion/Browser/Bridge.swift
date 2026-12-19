import DoOnceCore
import Foundation

// One pipe per active, supported top-level chat. Never retain browser data in
// preferences, diagnostics, URLs or reply titles. Pages cannot invoke this API.
struct Command: Decodable {
    let id: Int
    let op: String
    let provider: String
    let token: UUID?
    let text: String?
}

struct Outcome: Encodable {
    let kind: String
    var token: UUID?
    var suffix: String?
    var label: String?
    var corrected: String?
    var prepared: Bool?
    init(
        _ kind: String, token: UUID? = nil, suffix: String? = nil, label: String? = nil,
        corrected: String? = nil, prepared: Bool? = nil
    ) {
        self.kind = kind
        self.token = token
        self.suffix = suffix
        self.label = label
        self.corrected = corrected
        self.prepared = prepared
    }
}

struct Bridge {
    private struct Proposal {
        let id = UUID()
        let started: Double
        let library: Library
        let request: TurnRequest
        let visible: TurnRequest?
        var confirmed: Double?
        var prepared = false
    }
    private struct Undo {
        let token = UUID()
        let before: Library
        let after: Library
        let time: Double
    }
    private let store: LocalStore
    private var owner: Provider?
    private var pending: Proposal?
    private var undo: Undo?
    private var sequence = 0

    init(store: LocalStore) { self.store = store }

    private func current(_ snapshot: Library) throws -> Bool {
        let latest = try store.load()
        return latest == snapshot || (latest.count == 0 && snapshot.count == 0)
    }

    mutating func handle(_ input: Command, now: Double) -> Outcome {
        guard input.id > sequence, let provider = Provider(rawValue: input.provider),
            owner == nil || owner == provider, now.isFinite
        else {
            pending = nil
            return Outcome("cancelled")
        }
        owner = provider
        sequence = input.id
        if let undo, now - undo.time > 30 { self.undo = nil }
        do {
            switch input.op {
            case "cancel":
                pending = nil
                return Outcome("cancelled")
            case "undo":
                guard let prior = undo, input.token == prior.token, now >= prior.time,
                    input.text == nil
                else { return Outcome("cancelled") }
                undo = nil
                pending = nil
                _ = try store.save(prior.before, replacing: prior.after)
                return Outcome("undone")
            case "plan":
                pending = nil
                guard input.token == nil, let raw = input.text, raw.utf8.count <= 600,
                    !raw.isEmpty
                else { return Outcome("ignore") }
                let saved = try store.load()
                let rules = saved.fixedPreferences
                guard let request = TurnRequest(raw, library: rules, learnSent: true, checkReplies: true)
                else {
                    return Outcome("ignore")
                }
                var visible: TurnRequest?
                if case .check = request.purpose {
                    let candidate = Intent(library: rules, prompt: raw).inlinePrepared
                    if candidate != raw {
                        visible = TurnRequest(
                            raw, library: rules, learnSent: false, checkReplies: true, inserted: candidate)
                    }
                }
                let plan = Proposal(started: now, library: saved, request: request, visible: visible)
                pending = plan
                let suffix = visible.map { String($0.echo.dropFirst(raw.count)) }
                return Outcome("ready", token: plan.id, suffix: suffix)
            case "confirm":
                guard var plan = pending, input.token == plan.id, plan.confirmed == nil,
                    now >= plan.started, now - plan.started <= 180,
                    let echo = input.text,
                    plan.request.matchesEcho(echo) || plan.visible?.matchesEcho(echo) == true,
                    try current(plan.library)
                else {
                    pending = nil
                    return Outcome("cancelled")
                }
                switch plan.request.purpose {
                case .learn(let choices):
                    pending = nil
                    var changed = plan.library
                    let saved = changed.learnConfirmed(choices)
                    guard changed != plan.library else { return Outcome("unchanged") }
                    let written = try store.save(changed, replacing: plan.library)
                    let reversal = Undo(before: plan.library, after: written, time: now)
                    undo = reversal
                    let labels = saved.map(\.label)
                    return Outcome("saved", token: reversal.token, label: labels.joined(separator: " · "))
                case .check:
                    plan.confirmed = now
                    plan.prepared = plan.visible?.matchesEcho(echo) == true
                    pending = plan
                    return Outcome("watch")
                }
            case "check":
                defer { pending = nil }
                guard let plan = pending, input.token == plan.id, let start = plan.confirmed,
                    now >= start, now - start <= 120, let reply = input.text,
                    !reply.isEmpty, reply.utf8.count <= Engine.maxBytes,
                    case .check(let family) = plan.request.purpose, try current(plan.library)
                else {
                    return Outcome("cancelled")
                }
                var draft = Draft()
                draft.prompt = plan.request.prompt
                draft.family = family
                draft.reply = reply
                let view = draft.review(using: plan.library.fixedPreferences)
                switch view.result.status {
                case .unmatched: return Outcome("ignore")
                case .blocked: return Outcome("blocked", prepared: plan.prepared)
                case .passed, .repaired:
                    let label = view.result.checks.prefix(3).joined(separator: " · ")
                    let corrected = view.result.status == .repaired ? view.result.text : nil
                    return Outcome(
                        corrected == nil ? "passed" : "repaired", label: label, corrected: corrected,
                        prepared: plan.prepared)
                }
            default:
                pending = nil
                return Outcome("cancelled")
            }
        } catch {
            pending = nil
            return Outcome("unavailable")
        }
    }
}
