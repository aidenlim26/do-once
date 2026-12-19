import AppKit
import ApplicationServices
import DoOnceCore

/// Only compiled into the developer harness. The foreground and permission
/// checks still run. The only possible target is our own directly spawned,
/// still-running copy of this binary. No external PID or app argument.
@MainActor enum FixtureIdentity {
    static var child: Process?
    static func enabled(_ model: AppModel) -> Bool {
        model.testing && !model.paused && !model.loadFailed && model.apps.count == 1
            && child?.isRunning == true && child?.executableURL == Bundle.main.executableURL
    }
    static func service(_ app: NSRunningApplication, _ model: AppModel) -> Provider? {
        guard enabled(model), app.processIdentifier == child?.processIdentifier else { return nil }
        return model.apps.first
    }
}

/// Only native controls owned by this test pair. No permissions, key events,
/// clipboard, external app launch, system database or signed-provider override.
@MainActor struct NativeConversation {
    private struct Failure: LocalizedError {
        let context: String
        var errorDescription: String? { context }
    }
    private static func require(_ value: Bool, _ context: String) throws {
        if !value { throw Failure(context: context) }
    }

    private static func group(_ marker: String, _ children: [NSView]) -> NSView {
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 525, height: 240))
        view.setAccessibilityElement(true)
        view.setAccessibilityRole(.group)
        view.setAccessibilityIdentifier(marker)
        install(children, in: view)
        return view
    }
    private static func install(_ children: [NSView], in view: NSView) {
        view.subviews = children
        for (i, child) in children.enumerated() {
            child.setFrameOrigin(NSPoint(x: 0, y: CGFloat(i * 34)))
        }
        view.setAccessibilityChildren(children)
    }
    private static func label(_ value: String) -> NSTextField {
        let field = NSTextField(labelWithString: value)
        field.setAccessibilityElement(true)
        field.setAccessibilityRole(.staticText)
        return field
    }

    /// AppKit exposes the test controls' accessibility contract directly. This
    /// is independent of whether the window server exports cross-process AX.
    private struct LocalTree: MessageTree {
        func role(_ node: NSView) -> String? {
            MainActor.assumeIsolated { node.accessibilityRole()?.rawValue }
        }
        func markers(_ node: NSView) -> [String] {
            MainActor.assumeIsolated {
                [node.accessibilityIdentifier(), node.accessibilityLabel()].compactMap { $0 }
            }
        }
        func children(_ node: NSView, limit: Int, tail: Bool) -> [NSView]? {
            MainActor.assumeIsolated {
                guard let children = node.accessibilityChildren() as? [NSView],
                    tail || children.count <= limit
                else { return nil }
                return Array(children.suffix(limit))
            }
        }
        func busy(_ node: NSView) -> Bool { false }
        func plainText(_ node: NSView) -> String? {
            MainActor.assumeIsolated { node.accessibilityValue() as? String }
        }
    }

    static func exerciseControls() throws {
        let list = group("chat-messages", [])
        let editor = NSTextView()
        editor.isRichText = false
        editor.string = "Mark this."
        editor.setSelectedRange(NSRange(location: editor.string.utf16.count, length: 0))
        let root = group("fixture", [list, editor])
        let reader = MessageReader(LocalTree(), for: .chatGPT)
        var library = Library()
        library.set(.scoreLast)
        var session = LiveSession<NSView>(AssistancePolicy(prepare: true, check: true))
        func sample(_ t: Double) -> LiveEvent? {
            session.sample(
                draft: editor.accessibilityValue() ?? "", now: t, library: library,
                locate: { reader.locate(in: root) }, refresh: { _ in reader.locate(in: root) },
                read: { reader.read($0, in: $1) },
                append: { original, text in
                    let caret = editor.accessibilitySelectedTextRange()
                    guard editor.string == original, caret.length == 0, caret.location == original.utf16.count
                    else { return false }
                    editor.setAccessibilitySelectedText(String(text.dropFirst(original.count)))
                    return editor.accessibilityValue() == text
                })
        }
        try require(sample(0) == .tracking, "Native AppKit list discovery")
        try require(sample(0.5) == .prepared(tracking: true), "Native AppKit draft")
        let user = group("user-message", [label(editor.string)])
        editor.string = ""
        let reply = label("Q1 4/5")
        let bot = group("assistant-message", [reply])
        install([user, bot], in: list)
        let opening = sample(1)
        if opening != .progress(.responding) {
            let rows = reader.locate(in: root)
            let first = user.subviews[0]
            print(
                "Test only · opening \(String(describing:opening)) · roles \(first.accessibilityRole()?.rawValue ?? "-") · messages \(rows?.messages.count ?? -1) · user content \(reader.read(Message(user,.user),in:list))"
            )
        }
        try require(opening == .progress(.responding), "Native AppKit streaming")
        reply.stringValue = "Total: 17.5/20\nQ1 4/5\nQ2 2.5/4\nQ3 6/8\nQ4 3/3"
        let button = NSButton(title: "Copy response", target: nil, action: nil)
        button.setAccessibilityRole(.button)
        button.setAccessibilityIdentifier("copy-response")
        install([reply, button], in: bot)
        try require(sample(2) == .progress(.settling), "Native AppKit completion")
        guard case .result(let result) = sample(3.5) else {
            throw Failure(context: "Native AppKit finalisation")
        }
        let text = try result.checkedCopy(using: library, store: nil, now: 4)
        try require(
            text.hasSuffix("Total: 15.5/20") && reply.stringValue.hasPrefix("Total: 17.5/20"),
            "checked answer differs, provider keeps original")
        print("PASS · own AppKit controls · prepare, user echo, stream, completion and checked answer")
    }

    static func hostFixture() throws {
        let host = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 540, height: 410),
            styleMask: [.titled, .closable], backing: .buffered, defer: false)
        host.title = "DoOnce · Private test fixture"
        host.isRestorable = false
        let editor = NSTextView(frame: NSRect(x: 0, y: 0, width: 520, height: 150))
        editor.isRichText = false
        editor.isAutomaticTextReplacementEnabled = false
        editor.isAutomaticSpellingCorrectionEnabled = false
        editor.isAutomaticQuoteSubstitutionEnabled = false
        editor.setAccessibilityLabel("Ask ChatGPT")
        let list = group("chat-messages", [])
        host.contentView = group("fixture", [list, editor])
        editor.setFrameOrigin(NSPoint(x: 0, y: 250))
        host.center()
        host.makeKeyAndOrderFront(nil)
        defer { host.orderOut(nil) }
        NSApp.activate(ignoringOtherApps: true)
        host.makeFirstResponder(editor)
        RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        let phrase = "Mark this."
        editor.insertText(phrase, replacementRange: NSRange(location: 0, length: 0))
        var library = Library()
        library.set(.scoreLast)
        let desired = Intent(library: library, prompt: phrase).prepared
        try require(editor.accessibilityValue() == phrase, "AppKit value missing")
        let selection = editor.accessibilitySelectedTextRange()
        try require(selection.location == phrase.utf16.count && selection.length == 0, "unexpected selection")
        editor.setAccessibilitySelectedText(String(desired.dropFirst(phrase.count)))
        try require(editor.string == desired, "AppKit selected-text append failed")
        editor.string = ""
        editor.setSelectedRange(NSRange(location: 0, length: 0))
        let user = group("user-message", [label(phrase)])
        let output = label("Q1 4/5")
        let answer = group("assistant-message", [output])
        let copy = NSButton(title: "Copy response", target: nil, action: nil)
        copy.setAccessibilityRole(.button)
        copy.setAccessibilityIdentifier("copy-response")
        var provider = Provider.chatGPT
        let limit = Date().addingTimeInterval(55)
        Task { @MainActor in
            try await Task.sleep(for: .milliseconds(380))
            host.makeKeyAndOrderFront(nil)
            host.makeFirstResponder(editor)
            let state =
                "Test view · key = \(host.isKeyWindow) · visible = \(host.isVisible) · native editor = \(host.firstResponder == editor) · empty = \(editor.string.isEmpty)\n"
            FileHandle.standardError.write(Data(state.utf8))
            ready()
        }
        let timer = Timer.scheduledTimer(withTimeInterval: 0.015, repeats: true) { _ in
            MainActor.assumeIsolated {
                var input = pollfd(fd: STDIN_FILENO, events: Int16(POLLIN), revents: 0)
                guard Date() < limit else { exit(2) }
                if poll(&input, 1, 0) < 1 { return }
                guard let command = FileHandle.standardInput.readData(ofLength: 1).first else { exit(0) }
                switch command {
                case 1:
                    (user.subviews.first as? NSTextField)?.stringValue = editor.string
                    editor.string = ""
                    install([user, answer], in: list)
                case 2:
                    output.stringValue = "Total: 17.5/20\nQ1 4/5\nQ2 2.5/4\nQ3 6/8\nQ4 3/3"
                    install([output, copy], in: answer)
                case 10, 11, 12:
                    provider = Provider.allCases[Int(command) - 10]
                    editor.setAccessibilityLabel("Ask " + provider.rawValue)
                    install([], in: list)
                    editor.string = ""
                    editor.setSelectedRange(NSRange(location: 0, length: 0))
                case 3, 6, 8, 13, 15:
                    switch command {
                    case 6: editor.string = "Change: put total score first when marking"
                    case 13: editor.string = "Don't put total score first when marking."
                    case 15: editor.string = "Mark my homework as submitted."
                    default: editor.string = phrase
                    }
                    editor.setSelectedRange(NSRange(location: editor.string.utf16.count, length: 0))
                    if command != 8 {
                        NSAccessibility.post(element: editor, notification: .valueChanged)
                    }
                case 4, 5, 7, 9:
                    // Add new views for each echo and reply. The previous turn
                    // stays visible to exercise the anchor and stale-answer guards.
                    let echo = group("user-message", [label(editor.string)])
                    editor.string = ""
                    editor.setSelectedRange(NSRange(location: 0, length: 0))
                    let body: String
                    switch command {
                    case 4: body = "Total: 17.5/20\nQ1 4/5\nQ3 6/8"
                    case 5: body = "Q1 4/5\nQ2 2.5/4\nQ3 6/8\nQ4 3/3\nTotal: 15.5/20"
                    case 9: body = "Total: 17.5/20\nQ1 4/5\nQ2 2.5/4\nQ3 6/8\nQ4 3/3"
                    default: body = "Always put the total last when marking."
                    }
                    let done = NSButton(title: "Copy response", target: nil, action: nil)
                    done.setAccessibilityRole(.button)
                    done.setAccessibilityIdentifier("copy-response")
                    let key =
                        switch provider {
                        case .chatGPT: "assistant-message"
                        case .claude: "claude-response"
                        case .gemini: "model-response"
                        }
                    let message = group(key, [label(body), done])
                    install(list.subviews + [echo, message], in: list)
                    NSAccessibility.post(element: editor, notification: .valueChanged)
                default: return
                }
                ready()
            }
        }
        defer { timer.invalidate() }
        NSApp.run()
    }
    private static func ready() { FileHandle.standardOutput.write(Data([1])) }

    /// The only permitted PID is the freshly spawned copy of this very test
    /// executable. There is no PID, app or URL argument. The pipe carries only
    /// numeric step numbers. There is no submit control or external connection.
    static func run() async throws {
        try exerciseControls()
        guard let binary = Bundle.main.executableURL else {
            throw Failure(context: "Missing test executable")
        }
        let fixture = Process()
        let steps = Pipe()
        let replies = Pipe()
        fixture.executableURL = binary
        fixture.arguments = ["--owned-chat"]
        fixture.standardInput = steps
        fixture.standardOutput = replies
        try fixture.run()
        defer {
            try? steps.fileHandleForWriting.close()
            if fixture.isRunning { fixture.terminate() }
            fixture.waitUntilExit()
        }
        func step(_ byte: UInt8) throws {
            if byte != 0 { try steps.fileHandleForWriting.write(contentsOf: Data([byte])) }
            var fds = pollfd(
                fd: replies.fileHandleForReading.fileDescriptor, events: Int16(POLLIN), revents: 0)
            guard poll(&fds, 1, 4000) == 1, replies.fileHandleForReading.readData(ofLength: 1) == Data([1])
            else {
                throw Failure(context: "The owned fixture stopped before the expected step.")
            }
        }
        try step(0)
        // Let AppKit finish launching the non-activating test client and
        // process any pending workspace notifications before asserting focus.
        try await Task.sleep(for: .milliseconds(160))
        print("PASS · native text field · selected-text append and read-back")
        guard AXIsProcessTrusted() else {
            print("UNAVAILABLE · test executable has no Accessibility permission. No permission requested.")
            return
        }
        let pid = fixture.processIdentifier
        guard fixture.isRunning, pid > 0 else { throw Failure(context: "Fixture exited") }
        let app = AXUIElementCreateApplication(pid)
        _ = AXUIElementSetMessagingTimeout(app, 0.35)
        var ownedWindows: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &ownedWindows)
        print(
            "Owned fixture · AX windows result \(status.rawValue) · count \((ownedWindows as? [AXUIElement])?.count ?? -1)"
        )
        guard let windows = ownedWindows as? [AXUIElement], windows.count == 1,
            let mine = windows.first, fixture.isRunning
        else { throw Failure(context: "AX window missing in the owned process") }
        var owner: pid_t = 0
        try require(
            AXUIElementGetPid(mine, &owner) == .success && owner == pid, "Unexpected fixture window owner")
        guard !CFEqual(mine, app), ProviderMonitor.attribute(mine, kAXRoleAttribute) as? String == "AXWindow"
        else {
            print(
                "UNAVAILABLE · the window server returned no distinct AXWindow. No cross-process text read or written."
            )
            return
        }
        let model = AppModel(store: nil, testing: true)
        model.apps = [.chatGPT]
        model.checkApps = [.chatGPT]
        model.learnSent = true
        model.set([.scoreLast], origin: .manual)
        let library = model.library
        let root = AccessibleNode(element: mine)
        let access = { AccessibleMessages(pid: pid, allowed: { fixture.isRunning }) }
        guard let field = ProviderMonitor.focus(app, pid: pid, service: .chatGPT) else {
            if let element = ProviderMonitor.attribute(app, kAXFocusedUIElementAttribute),
                CFGetTypeID(element) == AXUIElementGetTypeID()
            {
                let area = element as! AXUIElement
                let keys = [
                    kAXRoleAttribute, kAXSubroleAttribute, kAXDescriptionAttribute, kAXTitleAttribute,
                    kAXPlaceholderValueAttribute,
                ]
                print("Owned focus · \(keys.map { ProviderMonitor.attribute(area,$0) as? String ?? "-" })")
            }
            throw Failure(context: "AX did not recognise the fixture’s focused text area")
        }
        let phrase = "Mark this."
        if ProviderMonitor.draft(field) != "" || !ProviderMonitor.caretAtEnd(field, "") {
            let length = ProviderMonitor.attribute(field, kAXNumberOfCharactersAttribute) as? Int
            let content = (ProviderMonitor.attribute(field, kAXValueAttribute) as? String)?.utf16.count
            print(
                "Own fixture readiness · length \(length ?? -1), value length \(content ?? -1), valid caret \(ProviderMonitor.caretAtEnd(field,""))"
            )
            try await Task.sleep(for: .milliseconds(150))
        }
        try require(
            ProviderMonitor.draft(field) == "" && ProviderMonitor.caretAtEnd(field, ""),
            "AX empty field/caret read")
        let running = NSRunningApplication(processIdentifier: pid)
        let foreground = running != nil && NSWorkspace.shared.frontmostApplication == running
        if CommandLine.arguments.contains("--timing") {
            guard foreground else { throw Failure(context: "Focus was unavailable for the timing check") }
            try await timing(fixture, field: field, step: step)
            return
        }
        let base = ProcessInfo.processInfo.systemUptime - 15
        var session = LiveSession<AccessibleNode>(
            AssistancePolicy(learnSent: true, prepare: foreground, check: true))
        func sample(_ t: Double, first: Bool = false) -> LiveEvent? {
            let reader = MessageReader(access(), for: .chatGPT)
            guard let draft = ProviderMonitor.draft(field, limit: session.expectedLength) else { return nil }
            return session.sample(
                draft: draft, now: base + t, library: library, newlyFocused: first,
                locate: { reader.locate(in: root) },
                refresh: { _ in reader.locate(in: root) }, read: { reader.read($0, in: $1) },
                append: { prior, text in
                    guard fixture.isRunning, let running else { return false }
                    return ProviderMonitor.append(text, after: prior, box: field, app: running)
                })
        }
        try require(sample(-0.2, first: true) == nil, "Blank composer at first focus")
        try step(8)
        try require(
            ProviderMonitor.draft(field) == phrase && ProviderMonitor.caretAtEnd(field, phrase),
            "AX field/caret read")
        print("PASS · owned process · empty labelled composer, draft, caret")
        try require(sample(0) == .tracking, "AX did not find marked native list")
        if foreground {
            try require(sample(0.5) == .prepared(tracking: true), "AX selected-text insertion")
            print("PASS · owned process · automatic instruction read-back")
        } else {
            print("UNAVAILABLE · fixture not foreground. No cross-window write attempted.")
        }
        try step(1)
        try require(sample(0.8) == .progress(.responding), "AX opening response")
        try step(2)
        try require(sample(1.1) == .progress(.settling), "AX completion control")
        guard case .result(let result) = sample(2.5) else { throw Failure(context: "AX failed finalisation") }
        try require(
            result.status == .repaired && result.review.result.text.hasSuffix("Total: 15.5/20"),
            "AX verified copy")
        print("PASS · owned process · fresh echo, streaming, scoped completion, repaired copy")
        guard foreground, let running else { return }
        let card = AnswerPanel()
        defer { card.hide() }
        model.present(result, from: .chatGPT)
        func verifyPanel(expanded: Bool) throws -> CGFloat {
            let kind = expanded ? "expanded" : "compact"
            try require(
                NSWorkspace.shared.frontmostApplication == running,
                "Fixture lost focus before the \(kind) card")
            FileHandle.standardError.write(Data("Panel test · \(kind)\n".utf8))
            card.display(model, expanded: expanded) {}
            RunLoop.current.run(until: Date().addingTimeInterval(0.09))
            let visible = NSApp.windows.compactMap { $0 as? NSPanel }.filter {
                $0.isVisible && $0.title.hasPrefix("DoOnce · ")
            }
            guard visible.count == 1, let panel = visible.first, let screen = panel.screen else {
                throw Failure(context: "Expected one visible \(kind) card. Found \(visible.count).")
            }
            try require(screen.visibleFrame.contains(panel.frame), "Off-screen \(kind) card")
            try require(!panel.isKeyWindow, "The \(kind) card took keyboard focus")
            if NSWorkspace.shared.frontmostApplication != running {
                let active = NSWorkspace.shared.frontmostApplication
                print(
                    "Foreground · parent \(active == NSRunningApplication.current), missing \(active == nil), child alive \(fixture.isRunning)"
                )
            }
            try require(
                NSWorkspace.shared.frontmostApplication == running,
                "The foreground application changed during the \(kind) card test")
            try require(
                ProviderMonitor.focus(app, pid: pid, service: .chatGPT).map({ CFEqual($0, field) }) == true,
                "Lost the focused composer in the test application during the \(kind) card test")
            return panel.frame.height
        }
        let small = try verifyPanel(expanded: false)
        let large = try verifyPanel(expanded: true)
        try require(large > small + 100, "Expanded preview didn't gain space")
        var local = ""
        try require(
            model.copyRecent(
                result.id,
                writer: {
                    local = $0
                    return true
                }) && local.hasSuffix("Total: 15.5/20"), "Card checked copy")
        card.hide()
        print("PASS · collapsed and expanded correction panel · same foreground editor, checked local copy")

        try step(3)
        try require(sample(3) == .tracking, "Second draft")
        try step(4)
        try require(sample(3.1) == .progress(.settling), "Quick send must skip preparation")
        guard case .result(let missing) = sample(4.6), missing.status == .blocked,
            let retry = missing.followUp, !missing.request.prepared
        else {
            throw Failure(context: "Missing question must block and offer one retry")
        }
        model.present(missing, from: .chatGPT)
        _ = try verifyPanel(expanded: false)
        var wrote = false
        let allowed = model.copyRecent(
            missing.id,
            writer: { _ in
                wrote = true
                return true
            })
        try require(!allowed && !wrote, "Blocked result was copied")
        card.hide()
        let reader = MessageReader(access(), for: .chatGPT)
        let prepared = session.prepareFollowUp(
            id: missing.id, now: base + 5, library: library,
            refresh: { _ in reader.locate(in: root) }, read: { reader.read($0, in: $1) },
            insert: { text in
                fixture.isRunning && ProviderMonitor.append(text, after: "", box: field, app: running)
            })
        try require(
            prepared && ProviderMonitor.draft(field, limit: session.expectedLength) == retry.echo
                && !session.mayRetry && sample(5.2) == nil,
            "Retry must remain a single visible unsent draft")
        try step(5)
        try require(sample(5.4) == .progress(.settling), "Follow-up echo")
        guard case .result(let recovered) = sample(7.0),
            recovered.request.retry, recovered.followUp == nil, recovered.status == .passed
        else {
            throw Failure(context: "Follow-up verification")
        }
        print("PASS · quick send, blocked copy, single unsent follow-up and verified second answer")
        try step(6)
        try require(sample(7.4) == .tracking && sample(9.4) == nil, "Observed unsent correction")
        try step(7)
        let lesson = sample(9.7)
        try require(lesson == .learned([.scoreFirst], sent: true), "New correction only from confirmed user")
        print("PASS · confirmed reversal from user, conflicting assistant text ignored")
        let monitor = ProviderMonitor(model: model)
        model.present(recovered, from: .chatGPT)
        try require(model.recent != nil, "Result available before simulated sleep")
        monitor.workspaceChanged(Notification(name: NSWorkspace.screensDidSleepNotification))
        try require(model.recent == nil && !model.canRetry, "Result not cleared on display sleep")
        print("PASS · simulated display sleep cleared the latest result")
        card.hide()
    }

    private static func timing(_ fixture: Process, field: AXUIElement, step: (UInt8) throws -> Void)
        async throws
    {
        FixtureIdentity.child = fixture
        defer { FixtureIdentity.child = nil }
        let folder = FileManager.default.temporaryDirectory.appending(
            path: "DoOnce-Monitor-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let disk = LocalStore(folder: folder)
        for (i, service) in Provider.allCases.enumerated() {
            try step(UInt8(10 + i))
            let live = AppModel(store: disk, testing: true)
            live.automaticPolicy([service], followUp: false)
            let watcher = ProviderMonitor(model: live)
            defer { watcher.stop() }
            live.dictionaryChanged = { [weak watcher] in watcher?.resetTurn() }
            let timer = ProcessInfo.processInfo
            func until(_ detail: String, _ condition: () -> Bool) async throws {
                let end = timer.systemUptime + 4
                while !condition() {
                    guard timer.systemUptime < end else {
                        throw Failure(context: "\(service.rawValue) · \(detail) · \(live.assistance)")
                    }
                    try await Task.sleep(for: .milliseconds(15))
                }
            }
            watcher.update()
            try await until("automatic discovery") { live.evidence[service]?.contains(.composer) == true }
            let choice: Choice = i == 1 ? .scoreFirst : .scoreLast
            let initial = live.library
            try step(i == 1 ? 6 : 13)
            try await until("detect teaching") { live.assistance.contains("Matching request") }
            try require(initial == live.library, "unsent draft learned")
            try step(7)
            try await until("confirm teaching") {
                live.learnedCount == 1 && live.library.entries.first?.choice == choice
            }
            let before = timer.systemUptime
            // Command 8 sets a value without an explicit notification. The
            // foreground timer must work when providers omit AX notifications.
            try step(8)
            try await until("automatic insertion") { live.preparedCount == 1 }
            let delay = Int((timer.systemUptime - before) * 1000)
            try require(ProviderMonitor.draft(field)?.contains(choice.instruction) == true, "wrong rule")
            try step(9)
            try await until("automatic correction") { live.repairedCount == 1 }
            let corrected = live.recent?.result.review.result.text ?? ""
            try require(
                choice == .scoreFirst
                    ? corrected.hasPrefix("Total: 15.5/20") : corrected.hasSuffix("Total: 15.5/20"),
                "wrong total")
            try step(3)
            try await Task.sleep(for: .milliseconds(70))
            try step(9)
            try await until("rapid send correction") { live.repairedCount == 2 }
            try require(live.preparedCount == 1, "wrote while sending")
            try step(15)
            try await Task.sleep(for: .milliseconds(650))
            try require(live.preparedCount == 1 && live.recent == nil, "unrelated activation")
            print(
                "PASS · automatic \(service.rawValue) fixture · prepared in \(delay) ms, checked ordinary and rapid send, ignored unrelated"
            )
        }
    }
}
