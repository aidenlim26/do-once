import Testing

@testable import DoOnceCore

private final class TestTree: MessageTree {
    struct Item {
        var role: String
        var keys: [String] = []
        var children: [Int] = []
        var value: String?
        var busy = false
    }
    var nodes: [Int: Item] = [
        1: Item(role: "AXWindow", children: [2, 3, 4]),
        2: Item(role: "AXGroup", keys: ["Sidebar"], children: [14]),
        3: Item(role: "AXTextArea"),
        4: Item(role: "AXScrollArea", keys: ["Chat messages"], children: [5, 6]),
        5: Item(role: "AXGroup", keys: ["You said:"], children: [7]),
        6: Item(role: "AXGroup", keys: ["ChatGPT said:"], children: [8, 9]),
        7: Item(role: "AXStaticText", value: "Mark this."),
        8: Item(role: "AXGroup", children: [10, 11]),
        9: Item(role: "AXToolbar", children: [12]),
        10: Item(role: "AXStaticText", value: "Q1 3/4"),
        11: Item(role: "AXStaticText", value: "Total: 2/4"),
        12: Item(role: "AXButton", keys: ["Copy response"]),
        13: Item(role: "AXButton", keys: ["Stop generating"]),
        14: Item(role: "AXStaticText", value: "Earlier private text"),
    ]
    var reads = [Int]()
    func role(_ node: Int) -> String? { nodes[node]?.role }
    func markers(_ node: Int) -> [String] { nodes[node]?.keys ?? [] }
    func children(_ node: Int, limit: Int, tail: Bool) -> [Int]? {
        guard let children = nodes[node]?.children, tail || children.count <= limit else { return nil }
        return Array(children.suffix(limit))
    }
    func busy(_ node: Int) -> Bool { nodes[node]?.busy ?? true }
    func plainText(_ node: Int) -> String? {
        reads.append(node)
        return nodes[node]?.value
    }
}

@Test func structuralDiscoveryDoesNotReadAnyBody() throws {
    for (host, person, bot) in [
        (Provider.chatGPT, "user-message", "ChatGPT said:"),
        (.claude, "human_message", "Claude response"),
        (.gemini, "user-query", "model-response"),
    ] {
        let tree = TestTree()
        tree.nodes[5]?.keys = [person]
        tree.nodes[6]?.keys = [bot]
        let reader = MessageReader(tree, for: host)
        let list = try #require(reader.locate(in: 1))
        #expect(tree.reads.isEmpty)
        #expect(list.container == 4)
        #expect(reader.read(list.messages[0], in: 4) == .complete("Mark this."))
        #expect(reader.read(list.messages[1], in: 4) == .complete("Q1 3/4\nTotal: 2/4"))
        #expect(tree.reads == [7, 10, 11])
    }
}

@Test func conflictingRolesAndOtherProvidersAndMultipleLogsRefused() {
    let tree = TestTree()
    let reader = MessageReader(tree, for: .chatGPT)
    #expect(MessageReader(tree, for: .claude).locate(in: 1) == nil)
    tree.nodes[5]?.keys = ["You said:", "Assistant message"]
    #expect(reader.locate(in: 1) == nil)
    tree.nodes[5]?.keys = ["You said:"]
    tree.nodes[1]?.children.append(15)
    tree.nodes[15] = .init(role: "AXLog")
    #expect(reader.locate(in: 1) == nil)
    tree.nodes[15] = .init(role: "AXGroup", children: [1])
    #expect(reader.locate(in: 1) == nil)
    #expect(tree.reads.isEmpty)
}

@Test func streamingOrIncompleteControlsNeverReleaseABody() {
    let tree = TestTree()
    let reader = MessageReader(tree, for: .chatGPT)
    func body() -> MessageBody { reader.read(Message(6, .assistant), in: 4) }
    tree.nodes[4]?.busy = true
    #expect(body() == .pending)
    tree.nodes[4]?.busy = false
    tree.nodes[8]?.busy = true
    #expect(body() == .pending)
    tree.nodes[8]?.busy = false
    tree.nodes[9]?.children = [12, 13]
    #expect(body() == .pending)
    tree.nodes[9]?.children = []
    #expect(body() == .pending)
    tree.nodes[9]?.children = [12]
    tree.nodes[12]?.keys = ["Copy code"]
    #expect(body() == .unsupported)
    tree.nodes[12]?.keys = ["Copy"]
    for role in ["AXTextArea", "AXLink", "AXImage", "AXSecureTextField", "AXTable", "AXUnknown"] {
        tree.nodes[8]?.role = role
        #expect(body() == .unsupported)
    }
    tree.nodes[8]?.role = "AXGroup"
    tree.nodes[8]?.children = [8]
    #expect(body() == .unsupported)
    #expect(tree.reads.isEmpty)
}

@Test func aRenderedMarksTableRetainsRowsAndCanNeverSkipMissingCells() throws {
    let tree = TestTree()
    let reader = MessageReader(tree, for: .chatGPT)
    tree.nodes[8] = .init(role: "AXTable")
    let table = [
        ["Question", "Marks", "Percentage"], ["Q1", "7/8", "87.5%"], ["Q2", "3.5/5", "70%"],
        ["Q3", "4/6", "66.7%"], ["Q4", "5/6", "83.3%"], ["Total", "21/25", "84%"],
    ]
    for (index, row) in table.enumerated() {
        let id = 100 + 10 * index
        tree.nodes[8]?.children.append(id)
        tree.nodes[id] = .init(role: "AXRow")
        for (col, text) in row.enumerated() {
            let cell = id + col + 1
            tree.nodes[id]?.children.append(cell)
            tree.nodes[cell] = .init(role: "AXCell", children: [cell + 4])
            tree.nodes[cell + 4] = .init(role: "AXStaticText", value: text)
        }
    }
    func body() -> MessageBody { reader.read(Message(6, .assistant), in: 4) }
    tree.nodes[9]?.children = []
    #expect(body() == .pending && tree.reads.isEmpty)
    tree.nodes[9]?.children = [12]
    guard case .complete(let text) = body() else {
        Issue.record("Missing table")
        return
    }
    let checked = Engine.check(text, intent: Intent(library: profile([.scoreFirst]), prompt: "Mark this."))
    #expect(checked.text.hasPrefix("Total: 19.5/25 (78%)"))
    #expect(checked.text.contains("| Q2 | 3.5/5 | 70% |"))
    tree.nodes[126]?.value = "4/5 | 2/2"
    #expect(body() == .unsupported)
    tree.nodes[126]?.value = "4/5"
    tree.nodes[120]?.children.removeLast()
    #expect(body() == .unsupported)
}

@Test func progressBesideTheReplyIsStillStreaming() throws {
    let tree = TestTree()
    let reader = MessageReader(tree, for: .chatGPT)
    tree.nodes[4]?.children.append(20)
    tree.nodes[20] = .init(role: "AXProgressIndicator")
    let feed = try #require(reader.locate(in: 1))
    let body = reader.read(feed.messages[1], in: feed.container)
    #expect(body == .pending && tree.reads.isEmpty)
}

@Test func userThumbnailsAreNeverReadAndAssistantImagesAreNotText() {
    let tree = TestTree()
    let reader = MessageReader(tree, for: .chatGPT)
    tree.nodes[30] = .init(role: "AXImage", keys: ["attachment"], value: "private file")
    tree.nodes[5]?.children.insert(30, at: 0)
    #expect(reader.read(Message(5, .user), in: 4) == .complete("Mark this."))
    #expect(tree.reads == [7])
    tree.nodes[6]?.children.append(30)
    #expect(reader.read(Message(6, .assistant), in: 4) == .unsupported)
    #expect(tree.reads == [7])
}

@Test func explicitWelcomeCanBecomeOneNewConversationWithoutHistoryReads() throws {
    let tree = TestTree()
    let reader = MessageReader(tree, for: .chatGPT)
    tree.nodes[1]?.children = [2, 3, 15]
    tree.nodes[15] = .init(role: "AXGroup", keys: ["new-chat-welcome"])
    let empty = try #require(reader.locate(in: 1))
    #expect(empty.isOpening)
    let book = profile([.scoreLast])
    let request = try #require(TurnRequest("Mark this.", library: book, learnSent: true, checkReplies: true))
    var chat = Conversation(request: request, after: empty, now: 0)
    #expect(chat.step(empty, now: 0.1, revision: book.revision) { _ in .unsupported } == .awaitingUser)
    tree.nodes[1]?.children = [2, 3, 4, 15]
    #expect(reader.locate(in: 1) == nil)
    tree.nodes[1]?.children = [2, 3, 4]
    let fresh = try #require(reader.refresh(in: 1, after: empty.container))
    #expect(tree.reads.isEmpty)
    for feed in [
        fresh.located(in: 99),
        try #require(Transcript(container: 4, messages: [Message(16, .user)] + fresh.messages)).located(
            in: 1),
    ] {
        var other = chat
        #expect(
            other.step(feed, now: 0.2, revision: book.revision) { reader.read($0, in: 4) }
                == .stopped(.changed))
        #expect(tree.reads.isEmpty)
    }
    #expect(chat.step(fresh, now: 0.3, revision: book.revision) { reader.read($0, in: 4) } == .settling)
    #expect(tree.reads == [7, 10, 11] && chat.baseline.container == 4)
    let swap = try #require(Transcript<Int>(container: 99, messages: fresh.messages)).located(in: 1)
    #expect(chat.step(swap, now: 2, revision: book.revision) { reader.read($0, in: 4) } == .stopped(.changed))
    #expect(tree.reads == [7, 10, 11])
    tree.nodes[1]?.children = [2, 3]
    #expect(reader.locate(in: 1) == nil)
    tree.nodes[1]?.children = [2, 3, 15, 5]
    #expect(reader.locate(in: 1) == nil)
}
