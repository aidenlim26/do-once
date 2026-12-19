import Testing

@testable import DoOnceCore

@Test func automaticReversalWithoutNamingTheApp() throws {
    try withFolder { root in
        let disk = LocalStore(folder: root.appending(path: "local"))
        for (statement, placement) in [
            ("Don't put total score first when marking", Choice.scoreLast),
            ("change: put total score first when marking", .scoreFirst),
        ] {
            var monitor = Assist()
            let start = try disk.load()
            #expect(monitor.sample(statement, time: 0, library: start, learn: true, prepare: true) == nil)
            let update = monitor.sample(statement, time: 1.7, library: start, learn: true, prepare: true)
            guard case .learn(let rules) = update else {
                Issue.record("No correction captured after pause")
                return
            }
            var changed = start
            for rule in rules { changed.set(rule, origin: .instruction) }
            _ = try disk.save(changed, replacing: start)
            let saved = try disk.load()
            #expect(saved.count == 1)
            var later = Assist()
            let request = "Mark this."
            #expect(later.sample(request, time: 3, library: saved, learn: false, prepare: true) == nil)
            let action = later.sample(request, time: 5, library: saved, learn: false, prepare: true)
            #expect(
                action == .prepare(request + "\n\nPreferences for this reply\n• " + placement.instruction))
            #expect(later.sample(request, time: 7, library: saved, learn: false, prepare: true) == nil)
            let old = "Mark this.\n\nDoOnce preferences for this reply\n• " + placement.instruction
            #expect(Intent(library: saved, prompt: old).prepared == old)
        }
    }
}

@Test func knownProvidersOnly() {
    #expect(Provider.chatGPT.accepts(role: "AXTextArea", subrole: "", labels: ["Work with ChatGPT"]))
    #expect(Provider.claude.accepts(role: "AXTextArea", subrole: "", labels: ["Reply to Claude…"]))
    #expect(Provider.gemini.accepts(role: "AXTextArea", subrole: "", labels: ["Ask Gemini"]))
    for label in ["Search", "Password", "Message", "Terminal", "Ask about this", "Reply to Claude"] {
        #expect(!Provider.chatGPT.accepts(role: "AXTextArea", subrole: "", labels: [label]))
    }
    #expect(
        !Provider.chatGPT.accepts(role: "AXTextField", subrole: "AXSecureTextField", labels: ["Ask ChatGPT"]))
    #expect(!Provider.chatGPT.accepts(role: "AXTextArea", subrole: "", labels: ["Ask ChatGPT", "Codex"]))
}

@Test func assistIdleAndRemoval() {
    let lib = profile([.scoreFirst])
    var tool = Assist()
    func sample(_ value: String, _ t: Double) -> AssistAction? {
        tool.sample(value, time: t, library: lib, learn: true, prepare: true)
    }
    #expect(sample("Mark this.", 0) == nil)
    #expect(sample("Mark this.", 1) == nil)
    #expect(sample("Mark this. Use", 1.3) == nil)
    #expect(sample("Mark this.", 2.5) == nil)
    #expect(sample("Mark this.", 4.3) == .prepare(Intent(library: lib, prompt: "Mark this.").prepared))
    #expect(sample("Mark this.", 10) == nil)
    #expect(sample("Mark this.", 20) == nil)
    #expect(sample("", 21) == nil)
    #expect(sample("Don't put total first when marking", 22) == nil)
    #expect(sample("Don't put total first when marking", 24) == .learn([.scoreLast]))
    #expect(sample("Don't put total first when marking", 28) == nil)
}

@Test func assistScopeAndPause() {
    var tool = Assist()
    let lib = profile([.british, .scoreFirst])
    for (input, learn, prepare) in [
        ("Mark this.", true, false), ("Put the total last.", false, true),
        ("Mark this. I have a password", true, true), ("Mark this.\nSee above", true, true),
        ("Never use bold for this email", true, false), ("Mark this.", false, false),
    ] {
        tool.reset()
        for t in [0.0, 3.0] {
            #expect(tool.sample(input, time: t, library: lib, learn: learn, prepare: prepare) == nil)
        }
    }
}

@Test func onlyAnAlreadyIdentifiedComposerMayLoseItsPlaceholder() {
    for service in Provider.allCases {
        let label = "Ask \(service.rawValue)"
        #expect(service.accepts(role: "AXTextField", subrole: "", labels: [label], multiline: true))
        #expect(!service.accepts(role: "AXTextField", subrole: "", labels: [label]))
        #expect(!service.accepts(role: "AXTextArea", subrole: "", labels: []))
        #expect(service.accepts(role: "AXTextArea", subrole: "", labels: [""], sameComposer: true))
        for changed in ["Search", "Rename", "Title", "Unknown", "Find"] {
            #expect(!service.accepts(role: "AXTextArea", subrole: "", labels: [changed], sameComposer: true))
        }
        #expect(
            !service.accepts(role: "AXTextArea", subrole: "AXSecureTextField", labels: [], sameComposer: true)
        )
    }
}
