// Test client only. Each step starts a fresh process with an isolated store.
// No services, providers, Accessibility calls, personal data or clipboard.
import DoOnceCore
import Foundation

@main
@MainActor struct RestartCheck {
    enum Step: String, CaseIterable {
        case control, learn, apply, reverse, replay, term, next, forget, cleared
    }

    struct Failure: Error {
        let name: String
        init(_ name: String) { self.name = name }
    }

    static func require(_ ok: Bool, _ name: String) throws {
        if !ok { throw Failure(name) }
    }

    static func folder(_ run: UUID) -> URL {
        FileManager.default.temporaryDirectory.appending(path: "DoOnce proof " + run.uuidString)
    }

    static func main() {
        do {
            let args = CommandLine.arguments
            if args.count == 4, args[1] == "--fixture", let id = UUID(uuidString: args[2]),
                let step = Step(rawValue: args[3])
            {
                try exercise(step, root: folder(id))
                print("PASS · " + step.rawValue)
                return
            }
            guard args.count == 1, let tool = Bundle.main.executableURL else {
                throw Failure("test invocation")
            }
            let run = UUID()
            let root = folder(run)
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
            defer { try? FileManager.default.removeItem(at: root) }
            for step in Step.allCases {
                let process = Process()
                process.executableURL = tool
                process.arguments = ["--fixture", run.uuidString, step.rawValue]
                try process.run()
                process.waitUntilExit()
                try require(process.terminationStatus == 0, step.rawValue)
            }
            print("Nine independent synthetic processes completed. No AI provider was connected.")
            try browserAndDesktop(root: root)
        } catch {
            print("FAIL · \(error)")
            exit(1)
        }
    }

    // The two adapters must see one authoritative file, even when a native
    // app remains running across a browser correction. Test stale Undo too.
    private static func browserAndDesktop(root: URL) throws {
        for browser in Provider.allCases {
            for provider in Provider.allCases {
                let dir = root.appending(path: "Shared-\(browser.rawValue)-\(provider.rawValue)")
                let disk = LocalStore(folder: dir)
                let app = AppModel(store: disk, testing: true)
                app.automaticPolicy([provider], followUp: false)
                var web = Bridge(store: disk)
                var id = 0
                func command(_ op: String, _ text: String? = nil, _ token: UUID? = nil) -> Outcome {
                    id += 1
                    return web.handle(
                        Command(id: id, op: op, provider: browser.rawValue, token: token, text: text),
                        now: Double(id))
                }
                let request = "Mark this."
                let teaching = "When marking, put the total at the end."
                try require(command("plan", request).kind == "ignore", "control triggered without a rule")
                let plan = command("plan", teaching)
                try require(
                    plan.kind == "ready" && app.syncProfile() && app.library.count == 0, "learned a web draft"
                )
                let undo = command("confirm", teaching, plan.token)
                try require(undo.kind == "saved" && app.syncProfile(), "web update not available")
                let native = Intent(library: app.library, prompt: request)
                try require(
                    native.canPrepareAutomatically && native.prepared.contains(Choice.scoreLast.instruction),
                    "web to native")
                let waiting = command("plan", request)
                app.learn([.scoreFirst], from: provider, sent: true)
                try require(
                    app.learnedCount == 1 && command("confirm", request, waiting.token).kind == "cancelled",
                    "stale web plan")
                try require(
                    command("undo", nil, undo.token).kind != "undone", "stale web undo replaced native update"
                )
                let changed = command("plan", request)
                try require(changed.suffix?.contains(Choice.scoreFirst.instruction) == true, "native to web")
                let reversal = command("plan", teaching)
                try require(command("confirm", teaching, reversal.token).kind == "saved", "web reversal")
                try require(
                    app.syncProfile() && app.undoLibrary == nil
                        && app.library.entries.first?.choice == .scoreLast, "stale native undo")
                var paused = app.library
                paused.toggle(.score)
                try require(
                    app.save(paused, message: "Pause") && command("plan", request).kind == "ignore",
                    "paused rule used")
                app.forgetAll()
                let cleared = try disk.load()
                try require(
                    cleared.count == 0 && command("plan", request).kind == "ignore",
                    "rule restored after deletion")
            }
        }
        print(
            "PASS · 9 browser/desktop pairs · empty control, teaching, reversal, stale edits, pause and removal"
        )
    }

    private static func exercise(_ step: Step, root: URL) throws {
        let profile = root.appending(path: "Profile")
        let disk = LocalStore(folder: profile)
        let model = AppModel(store: disk, testing: true)
        try require(!model.loadFailed, "open profile")
        let raw = "Total: 17.5/20 (87.5%)\nQ1 4/5\nQ2 2.5/4\nQ3 6/8\nQ4 3/3\nFeedback: Synthetic note."
        let total = "Total: 15.5/20 (77.5%)"
        let body = raw.split(separator: "\n").dropFirst().joined(separator: "\n")
        let first = total + "\n" + body
        let last = body + "\n" + total
        var output = ""
        func capture(_ s: String) -> Bool {
            output = s
            return true
        }
        func sample(_ name: String) throws -> String {
            let file = URL(fileURLWithPath: "Resources/Try It/\(name).txt")
            return try String(contentsOf: file, encoding: .utf8)
        }
        switch step {
        case .control, .cleared:
            try require(model.library.count == 0 && model.receive(raw), "blank profile")
            model.deliver(remember: false, writer: capture)
            try require(output.isEmpty && !model.ready, "no attribution without a rule")
        case .learn:
            var monitor = Assist()
            let input = "Don't put total score first when marking"
            let saved = model.library
            try require(
                monitor.sample(input, time: 1, library: saved, learn: true, prepare: true) == nil, "idle gate"
            )
            guard
                case .learn(let rules) =
                    monitor.sample(input, time: 3, library: saved, learn: true, prepare: true)
            else { throw Failure("explicit instruction") }
            model.set(rules, origin: .instruction)
            try require(try disk.load().entries.first?.choice == .scoreLast, "saved score last")
        case .apply, .replay:
            let choice: Choice = step == .apply ? .scoreLast : .scoreFirst
            var monitor = Assist()
            let request = "Mark this."
            let saved = model.library
            _ = monitor.sample(request, time: 0, library: saved, learn: false, prepare: true)
            let prep = monitor.sample(request, time: 2, library: saved, learn: false, prepare: true)
            try require(
                prep == .prepare(request + Intent.marker + "• " + choice.instruction), "prompt direction")
            try require(model.receive(raw), "fresh reply")
            model.deliver(remember: false, writer: capture)
            try require(output == (step == .apply ? last : first), "correct order and sum")
            model.clearWindow()
            try require(model.receive("Explain a supply curve."), "control input")
            try require(!model.ready, "no score in unrelated writing")
            try require(model.library == saved, "read-only handoff")
            model.clearWindow()
            if step == .apply {
                try require(try model.receive(sample("1 Original")), "packaged original")
                try require(model.review.result.text.hasSuffix(total), "packaged total last")
                try require(try model.receiveEdit(sample("2 My edit")), "packaged edit")
                try require(model.review.suggestion == .rule(.scoreFirst), "packaged edit detected")
            } else {
                try require(try model.receive(sample("3 Next reply")), "packaged next reply")
                model.deliver(remember: false, writer: capture)
                try require(output.hasPrefix("Total: 19.5/25 (78%)\n\n|"), "packaged total first")
                try require(
                    !output.contains("21/25") && output.hasSuffix("Review Q3 and Q2."), "old total removed")
            }
        case .reverse:
            try require(model.receive(raw) && model.review.result.text == last, "before edit")
            try require(model.receiveEdit(first), "selected edit")
            try require(try disk.load().entries.first?.choice == .scoreLast, "approval gate")
            model.deliver(remember: false, writer: capture)
            try require(
                try disk.load().entries.first?.choice == .scoreLast && model.draft.reply == raw
                    && model.draft.edit == first && output == first, "copy once preserves both versions")
            model.deliver(remember: true, writer: capture)
            let saved = try disk.load()
            try require(
                output == first && saved.entries.first?.origin == .edit && saved.count == 1, "learn edit")
            try require(model.draft.reply == raw && model.review.result.text == output, "original unchanged")
        case .term:
            try require(model.receive("Try Do Once in a synthetic note."), "term baseline")
            try require(model.receiveEdit("Try DoOnce in a synthetic note."), "term edit")
            try require(try disk.load().terms.isEmpty, "term approval gate")
            model.deliver(remember: true, writer: capture)
            try require(output == "Try DoOnce in a synthetic note.", "approved term")
        case .next:
            try require(model.receive("Does Do Once work here?"), "new context")
            model.deliver(remember: false, writer: capture)
            try require(output == "Does DoOnce work here?", "fresh term applied")
            let task = Intent(library: model.library, prompt: "Mark this.")
            try require(
                !task.prepared.contains("Do Once") && !task.prepared.contains("DoOnce"), "private terms")
            let json = try String(contentsOf: profile.appending(path: "preferences.json"), encoding: .utf8)
            for fragment in ["Synthetic", "synthetic", "17.5", "Mark this", "Q1", "when marking"] {
                try require(!json.contains(fragment), "no raw samples")
            }
        case .forget:
            try require(model.library.count == 2, "both changes survived")
            model.forgetAll()
            try require(try disk.load().count == 0 && model.undoLibrary == nil, "reset")
        }
    }
}
