import Foundation

public enum Speaker: Sendable { case user, assistant }

public struct Message<Node: Equatable>: Equatable {
    public let node: Node
    public let speaker: Speaker
    public init(_ node: Node, _ speaker: Speaker) {
        self.node = node
        self.speaker = speaker
    }
}

/// An ordered tail of one identified message list. This contains references only.
/// A baseline must be taken while the user still has a nonempty draft.
public struct Transcript<Node: Equatable>: Equatable {
    public let container: Node
    public let messages: [Message<Node>]
    // A newly opened chat can have an explicit empty state before its
    // transcript exists. Only MessageReader can attest to that state.
    private(set) var window: Node?
    var isOpening: Bool { window == container && messages.isEmpty }

    func located(in root: Node) -> Self {
        var copy = self
        copy.window = root
        return copy
    }
    public init?(container: Node, messages: [Message<Node>]) {
        guard messages.count <= 12 else { return nil }
        for (index, item) in messages.enumerated() {
            guard item.node != container, !messages.prefix(index).contains(where: { $0.node == item.node })
            else { return nil }
        }
        self.container = container
        self.messages = messages
    }
    fileprivate func additions(since original: Self) -> [Message<Node>]? {
        guard container == original.container else { return nil }
        guard let end = original.messages.last else { return messages }
        guard let i = messages.firstIndex(of: end) else { return nil }
        // The head may scroll out. Everything still present before the boundary
        // must match, and an old message cannot be recycled as a fresh turn.
        let count = min(i + 1, original.messages.count)
        guard original.messages.suffix(count).elementsEqual(messages[...i].suffix(count)) else { return nil }
        let added = Array(messages.dropFirst(i + 1))
        guard !added.contains(where: { item in original.messages.contains { $0.node == item.node } }) else {
            return nil
        }
        return added
    }
}

public enum MessageBody: Equatable, Sendable {
    case pending
    case complete(String)
    case unsupported
}

public enum TurnProgress: Equatable, Sendable {
    case awaitingUser, responding, settling
    case learned([Choice])
    case finished(Draft)
    case stopped(Stop)

    public enum Stop: String, Sendable {
        case changed = "The conversation changed."
        case unmatched = "The new message didn’t match the draft."
        case timeout = "No confirmed answer in time."
        case unavailable = "The message format isn’t accessible."
        case stale = "The dictionary changed."
        case ended = "This check already ended."
    }
}

/// One in-flight turn. No timers or provider side effects here. The caller must
/// confirm the same signed foreground window on every sample and drop the whole
/// value on focus loss, opt-out, another draft or cancellation.
public struct Conversation<Node: Equatable> {
    public let request: TurnRequest
    public private(set) var baseline: Transcript<Node>
    private let started: Double
    private var last: Double
    private var sent: Node?
    private var answer: Node?
    private var candidate: String?
    private var stableSince = 0.0
    private var ended = false

    public init(request: TurnRequest, after baseline: Transcript<Node>, now: Double) {
        self.request = request
        self.baseline = baseline
        started = now
        last = now
    }

    private mutating func end(_ result: TurnProgress) -> TurnProgress {
        ended = true
        candidate = nil
        return result
    }

    /// The read callback is lazy. No earlier message body is requested. A
    /// correction-only session never asks to see assistant text, even if present.
    public mutating func step(
        _ feed: Transcript<Node>, now: Double, revision: UUID,
        read: (Message<Node>) -> MessageBody
    ) -> TurnProgress {
        guard !ended else { return .stopped(.ended) }
        guard revision == request.revision else { return end(.stopped(.stale)) }
        guard now.isFinite, now >= last, now - started <= 120, now - last <= 5,
            sent != nil || now - started <= 7
        else { return end(.stopped(.timeout)) }
        let gap = now - last
        last = now
        if baseline.isOpening {
            guard feed.window == baseline.window, feed.messages.count <= 2 else {
                return end(.stopped(.changed))
            }
            if feed.isOpening { return .awaitingUser }
            guard feed.container != baseline.container,
                let empty = Transcript<Node>(container: feed.container, messages: [])
            else {
                return end(.stopped(.changed))
            }
            // Bind exactly once. Further list changes end the check.
            baseline = empty.located(in: baseline.container)
        }
        guard let new = feed.additions(since: baseline), new.count <= 2 else {
            return end(.stopped(.changed))
        }
        guard let first = new.first else {
            return sent == nil ? .awaitingUser : end(.stopped(.changed))
        }
        guard first.speaker == .user, sent == nil || first.node == sent,
            new.count == 1 || new[1].speaker == .assistant,
            answer == nil || (new.count == 2 && new[1].node == answer)
        else { return end(.stopped(.changed)) }
        switch read(first) {
        case .pending:
            if sent != nil { return end(.stopped(.changed)) }
            return .awaitingUser
        case .unsupported: return end(.stopped(.unavailable))
        case .complete(let echo):
            guard request.matchesEcho(echo)
            else { return end(.stopped(.unmatched)) }
        }
        sent = first.node
        if case .learn(let choices) = request.purpose { return end(.learned(choices)) }
        guard new.count == 2 else { return .responding }
        answer = new[1].node
        switch read(new[1]) {
        case .pending:
            candidate = nil
            return .responding
        case .unsupported: return end(.stopped(.unavailable))
        case .complete(let text):
            guard text.utf8.count <= Engine.maxBytes, !text.trimmed.isEmpty, !text.contains("\u{FFFC}")
            else { return end(.stopped(.unavailable)) }
            // A pause by itself is never completion. Require the adapter's
            // positive finish evidence on consecutive samples of the same body.
            if text != candidate || gap > 2 {
                candidate = text
                stableSince = now
                return .settling
            }
            guard now - stableSince >= 1.2 else { return .settling }
            var draft = Draft()
            draft.prompt = request.prompt
            draft.reply = text
            if case .check(let family) = request.purpose { draft.family = family }
            return end(.finished(draft))
        }
    }

}
