import Foundation

/// The platform adapter fetches structural information first. Values are a
/// separate operation, reserved for a newly matched turn by Conversation.step.
public protocol MessageTree {
    associatedtype Node: Equatable
    func role(_ node: Node) -> String?
    func markers(_ node: Node) -> [String]
    func children(_ node: Node, limit: Int, tail: Bool) -> [Node]?
    func busy(_ node: Node) -> Bool
    func plainText(_ node: Node) -> String?
}

extension Provider {
    fileprivate var userMarkers: Set<String> {
        switch self {
        case .chatGPT: ["user message", "you said", "your message", "message user"]
        case .claude: ["user message", "human message", "you said", "user message content"]
        case .gemini: ["user query", "query content", "you said", "user message"]
        }
    }
    fileprivate var assistantMarkers: Set<String> {
        switch self {
        case .chatGPT: ["assistant message", "chatgpt said", "chatgpt response", "message assistant"]
        case .claude: ["assistant message", "claude said", "claude response", "claude message"]
        case .gemini: ["model response", "gemini said", "gemini response", "response container"]
        }
    }
    fileprivate var completionMarkers: Set<String> {
        switch self {
        case .chatGPT: ["copy", "copy response", "copy answer", "copy message", "copy turn action button"]
        case .claude: ["copy", "copy message", "copy response", "copy to clipboard"]
        case .gemini: ["copy", "copy response", "copy text", "copy answer"]
        }
    }
}

/// Experimental, English accessibility contracts. No inference from alternation,
/// avatar, window name, arbitrary text or screen coordinates.
public struct MessageReader<Tree: MessageTree> {
    public typealias Node = Tree.Node
    private let tree: Tree
    private let service: Provider
    public init(_ tree: Tree, for service: Provider) {
        self.tree = tree
        self.service = service
    }

    private func markers(_ item: Node) -> Set<String> {
        Set(
            tree.markers(item).prefix(16).compactMap { value -> String? in
                guard value.utf8.count <= 90 else { return nil }
                return value.lowercased().replacingPattern("[-_.]+", " ")
                    .trimmingCharacters(in: CharacterSet(charactersIn: " :"))
            })
    }
    private var groups: Set<String> {
        ["AXGroup", "AXArticle", "AXListItem", "AXRow", "AXSection", "AXLayoutArea", "AXGenericElement"]
    }
    private var containers: Set<String> {
        ["AXList", "AXScrollArea", "AXLog", "AXOutline", "AXWebArea"]
    }
    private var skip: Set<String> {
        [
            "sidebar", "history", "chat history", "search", "navigation", "code", "terminal", "cowork",
            "codex", "projects", "attachments", "sources", "tools", "settings",
        ]
    }

    /// Find one unambiguous message list. Bound both depth and total work.
    /// Require positive evidence of an empty chat before allowing a new list.
    public func locate(in root: Node) -> Transcript<Node>? {
        var stack = [(root, 0)]
        var seen = [Node]()
        var found: Transcript<Node>?
        var opening = false
        var ambiguous = false
        while let (item, depth) = stack.popLast() {
            guard seen.count < 80, !seen.contains(item) else { return nil }
            seen.append(item)
            guard let role = tree.role(item) else { return nil }
            guard
                containers.contains(role) || groups.contains(role)
                    || ["AXWindow", "AXSplitGroup", "AXSplitView"].contains(role)
            else { continue }
            let keys = markers(item)
            guard keys.isDisjoint(with: skip) else { continue }
            if groups.contains(role),
                !keys.isDisjoint(with: [
                    "empty conversation", "new chat welcome", "conversation empty state",
                    "empty chat", "chat welcome screen",
                ])
            {
                guard !opening, !tree.busy(item) else { return nil }
                opening = true
            }
            if !keys.isDisjoint(with: service.assistantMarkers.union(service.userMarkers)) {
                ambiguous = true
            }
            let marked =
                role == "AXLog"
                || !keys.isDisjoint(with: [
                    "conversation", "messages", "chat messages", "conversation messages", "chat transcript",
                    "chat log",
                    "message list", "conversation turns", "axlog", "axapplicationlog",
                ])
            if marked || role == "AXList" || role == "AXScrollArea" {
                if let result = transcript(in: item), marked || result.messages.count >= 2 {
                    guard found == nil else { return nil }
                    found = result.located(in: root)
                    continue
                }
                if marked { return nil }
            }
            guard depth < 9 else {
                ambiguous = true
                continue
            }
            if let nodes = tree.children(item, limit: 16, tail: false) {
                stack.append(contentsOf: nodes.map { ($0, depth + 1) })
            } else {
                ambiguous = true
            }
        }
        if opening {
            guard !ambiguous, found == nil, tree.role(root) == "AXWindow" else { return nil }
            return Transcript<Node>(container: root, messages: [])?.located(in: root)
        }
        return found
    }

    public func refresh(in root: Node, after container: Node) -> Transcript<Node>? {
        guard let feed = locate(in: root), container == root || feed.container == container
        else { return nil }
        return feed
    }

    public func transcript(in list: Node) -> Transcript<Node>? {
        guard let rows = tree.children(list, limit: 12, tail: true) else { return nil }
        var messages = [Message<Node>]()
        for item in rows {
            guard let role = tree.role(item) else { return nil }
            if role == "AXScrollBar" || role == "AXProgressIndicator" { continue }
            guard groups.contains(role) else { return nil }
            let keys = markers(item)
            let user = !keys.isDisjoint(with: service.userMarkers)
            let assistant = !keys.isDisjoint(with: service.assistantMarkers)
            guard user != assistant, keys.isDisjoint(with: skip) else { return nil }
            messages.append(Message(item, user ? .user : .assistant))
        }
        guard rows.isEmpty || !messages.isEmpty else { return nil }
        return Transcript(container: list, messages: messages)
    }

    /// Return no assistant bytes during a busy state. A copy control outside
    /// this specific answer (including a code snippet) is insufficient.
    public func read(_ message: Message<Node>, in list: Node) -> MessageBody {
        let assistant = message.speaker == .assistant
        if assistant {
            guard let tail = tree.children(list, limit: 12, tail: true), tail.contains(message.node) else {
                return .unsupported
            }
            if tree.busy(list) || tail.contains(where: { tree.role($0) == "AXProgressIndicator" }) {
                return .pending
            }
        }
        var todo = [(message.node, 0)]
        // Text is represented as one leaf. Tables keep their entire matrix
        // until completion so a partial row can never silently disappear.
        var blocks = [[[Node]]]()
        var seen = [Node]()
        var finished = false
        while let (item, depth) = todo.popLast() {
            guard seen.count < 96, depth <= 10, !seen.contains(item), let role = tree.role(item) else {
                return .unsupported
            }
            seen.append(item)
            // A provider may place a thumbnail beside an otherwise exact
            // user echo. Its name, description, bytes and contents are never
            // read. An image inside the answer cannot establish a text result.
            if role == "AXImage" && !assistant { continue }
            if role == "AXProgressIndicator" || tree.busy(item) { return .pending }
            if role == "AXStaticText" {
                blocks.append([[item]])
                continue
            }
            if role == "AXTable" && assistant {
                guard let rows = table(item), !blocks.contains(where: { $0.count > 1 }) else {
                    return .unsupported
                }
                blocks.append(rows)
                continue
            }
            let keys = markers(item)
            if !keys.isDisjoint(with: [
                "stop", "stop generating", "stop response", "streaming", "thinking", "generating", "busy",
            ]) {
                return .pending
            }
            guard keys.isDisjoint(with: skip),
                keys.isDisjoint(with: [
                    "code block", "copy code", "file", "image", "attachment", "citation", "artifact",
                ])
            else {
                return .unsupported
            }
            if role == "AXButton" {
                if !keys.isDisjoint(with: service.completionMarkers) { finished = true }
                continue
            }
            guard groups.contains(role) || role == "AXToolbar",
                let nodes = tree.children(item, limit: 64, tail: false)
            else { return .unsupported }
            todo.append(contentsOf: nodes.reversed().map { ($0, depth + 1) })
        }
        guard !assistant || finished else { return .pending }
        guard !blocks.isEmpty else { return .pending }
        var parts = [String]()
        var size = 0
        for block in blocks {
            let value: String
            if block.count == 1, let leaf = block.first?.first {
                guard let raw = tree.plainText(leaf) else { return .unsupported }
                value = raw
            } else {
                guard let rendered = markingTable(block) else { return .unsupported }
                value = rendered
            }
            size += value.utf8.count + (parts.isEmpty ? 0 : 1)
            guard size <= (assistant ? Engine.maxBytes : 4 * Assist.maximumPreparedLength) else {
                return .unsupported
            }
            parts.append(value)
        }
        return .complete(parts.joined(separator: "\n"))
    }

    private func table(_ node: Node) -> [[Node]]? {
        guard let rows = tree.children(node, limit: 24, tail: false), rows.count >= 2 else { return nil }
        var matrix = [[Node]]()
        for row in rows {
            guard tree.role(row) == "AXRow", !tree.busy(row),
                let cells = tree.children(row, limit: 3, tail: false), (2...3).contains(cells.count),
                matrix.first == nil || matrix[0].count == cells.count
            else { return nil }
            var values = [Node]()
            for item in cells {
                let leaf: Node
                if tree.role(item) == "AXStaticText" {
                    leaf = item
                } else {
                    guard tree.role(item) == "AXCell", !tree.busy(item),
                        let children = tree.children(item, limit: 1, tail: false), children.count == 1,
                        tree.role(children[0]) == "AXStaticText"
                    else { return nil }
                    leaf = children[0]
                }
                guard !tree.busy(leaf), !values.contains(leaf), !matrix.contains(where: { $0.contains(leaf) })
                else { return nil }
                values.append(leaf)
            }
            matrix.append(values)
        }
        return matrix
    }

    private func markingTable(_ rows: [[Node]]) -> String? {
        var lines = [String]()
        for (index, row) in rows.enumerated() {
            var values = [String]()
            for cell in row {
                guard let text = tree.plainText(cell), text.utf8.count <= 64,
                    !text.contains(where: \.isNewline), !text.contains("|")
                else { return nil }
                values.append(text.trimmed)
            }
            if index == 0 {
                let titles = values.map { $0.lowercased() }
                guard titles == ["question", "marks"] || titles == ["question", "marks", "percentage"]
                else { return nil }
            } else {
                guard values[0].matches(#"(?i)^(?:q(?:uestion)?\s*[1-9][0-9]{0,2}|total)$"#),
                    values[1].matches("^" + Marking.fraction + Marking.rate + "$"),
                    values.count == 2
                        || (values[2].matches(#"^\d{1,3}(?:\.\d{1,2})?%$"#) && !values[1].contains("%"))
                else { return nil }
            }
            lines.append("| " + values.joined(separator: " | ") + " |")
            if index == 0 { lines.append("|" + String(repeating: "---|", count: values.count)) }
        }
        return lines.joined(separator: "\n")
    }
}
