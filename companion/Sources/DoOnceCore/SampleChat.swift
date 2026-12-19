import Foundation

/// A deterministic, no-permission conversation for the first-run walkthrough.
/// Only the host and the clock are synthetic. It uses the production reader,
/// session, matching, verification, retry and checked-copy paths.
public final class SampleChat: MessageTree {
    public let provider: Provider
    public private(set) var library: Library
    public private(set) var composer = ""
    public private(set) var result: LiveResult?
    public private(set) var reads = 0
    public private(set) var insertions = 0
    public private(set) var userMessages = 0
    public private(set) var session: LiveSession<Int>
    private var rows = [Int]()
    private var text = [Int: String]()
    private var streaming = false
    public init(
        _ provider: Provider, library: Library = Library(),
        policy: AssistancePolicy = AssistancePolicy(learnSent: true, prepare: true, check: true)
    ) {
        self.provider = provider
        self.library = library
        session = LiveSession(policy)
    }

    public func type(_ value: String) { composer = value }
    public func submitSample() {
        guard !composer.isEmpty else { return }
        userMessages += 1
        result = nil
        let id = userMessages * 20
        rows.append(id)
        text[id + 2] = composer
        composer = ""
    }
    public func showSample(_ answer: String, streaming: Bool) {
        guard userMessages > 0 else { return }
        let id = userMessages * 20 + 10
        if rows.last != id { rows.append(id) }
        text[id + 2] = answer
        self.streaming = streaming
    }

    @discardableResult public func tick(_ now: Double, newlyFocused: Bool = false, writable: Bool = true)
        -> LiveEvent?
    {
        let reader = MessageReader(self, for: provider)
        let update = session.sample(
            draft: composer, now: now, library: library, newlyFocused: newlyFocused,
            locate: { reader.locate(in: 1) },
            refresh: { reader.transcript(in: $0) }, read: { reader.read($0, in: $1) },
            append: { previous, value in
                guard writable, self.composer == previous else { return false }
                self.composer = value
                self.insertions += 1
                return true
            })
        switch update {
        case .learned(let choices, _):
            library.learnConfirmed(choices)
        case .result(let report): result = report
        default: break
        }
        return update
    }

    public func tryFollowUp(_ now: Double) -> Bool {
        guard let result else { return false }
        let reader = MessageReader(self, for: provider)
        return session.prepareFollowUp(
            id: result.id, now: now, library: library, refresh: { reader.transcript(in: $0) },
            read: { reader.read($0, in: $1) },
            insert: { value in
                guard self.composer.isEmpty else { return false }
                self.composer = value
                self.insertions += 1
                return true
            })
    }

    public func role(_ node: Int) -> String? {
        if node == 1 { return "AXWindow" }
        if node == 2 { return "AXLog" }
        switch node % 10 {
        case 0: return "AXGroup"
        case 2: return "AXStaticText"
        case 3: return "AXButton"
        default: return nil
        }
    }
    public func markers(_ node: Int) -> [String] {
        guard node >= 20 else { return [] }
        if node % 10 == 3 { return [streaming ? "Stop generating" : "Copy response"] }
        let user = node.isMultiple(of: 20)
        switch provider {
        case .chatGPT: return [user ? "You said:" : "ChatGPT said:"]
        case .claude: return [user ? "human-message" : "claude-response"]
        case .gemini: return [user ? "user-query" : "model-response"]
        }
    }
    public func children(_ node: Int, limit: Int, tail: Bool) -> [Int]? {
        if node == 1 { return [2] }
        if node == 2 { return tail ? Array(rows.suffix(limit)) : rows }
        if node.isMultiple(of: 10) {
            return node.isMultiple(of: 20) ? [node + 2] : [node + 2, node + 3]
        }
        return []
    }
    public func busy(_ node: Int) -> Bool { node == rows.last && streaming }
    public func plainText(_ node: Int) -> String? {
        reads += 1
        return text[node]
    }
}
