import AppKit
import DoOnceCore

/// No system clipboard, network, live user data or other apps are needed.
@MainActor enum SelfTest {
    struct Failure: LocalizedError {
        let name: String
        var errorDescription: String? { name }
    }
    static func run() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "DoOnce-" + UUID().uuidString)
        let disk = LocalStore(folder: folder)
        defer { try? FileManager.default.removeItem(at: folder) }
        var checks = 0
        func verify(_ passed: Bool, _ name: String) throws {
            guard passed else { throw Failure(name: name) }
            checks += 1
        }
        let model = AppModel(store: disk, testing: true)
        try verify(!model.loadFailed && model.library.count == 0, "new private profile")
        model.beginExample(.marks)
        try verify(model.review.result.text.hasPrefix("Total: 15.5/20"), "marking fixture")
        model.flipExample()
        try verify(model.review.result.text.hasSuffix("Total: 15.5/20 (77.5%)"), "reversed order")
        model.beginExample(.definition)
        try verify(model.review.result.text == "11.6%", "visits")
        model.flipExample()
        try verify(model.review.result.text == "16.9%", "visitors")
        model.beginExample(.word)
        model.draft.edit = "Try DoOnce today."
        model.computeNow()
        var copy = ""
        func take(_ text: String) -> Bool {
            copy = text
            return true
        }
        model.deliver(remember: true, writer: take)
        try verify(copy == "Try DoOnce today." && model.current.count == 1, "approved term")
        model.flipExample()
        try verify(model.review.result.text == "Please introduce DoOnce tomorrow.", "term applied to next reply")
        model.endExample()
        try verify(try disk.load().count == 0 && model.draft.reply.isEmpty, "sample isolation")
        model.draft.prompt = "Put the total last when marking."
        model.set(model.displayedCorrections, origin: .instruction)
        try verify(try disk.load().entries.first?.choice == .scoreLast, "learning")
        let second = AppModel(store: disk, testing: true)
        try verify(second.receive("Total: 3/5\nQ1 4/5"), "selected text")
        try verify(!second.receive("Do not overwrite"), "previous reply protected")
        second.deliver(remember: false, writer: take)
        try verify(copy == "Q1 4/5\nTotal: 4/5", "checked handoff")
        second.draft.startEditing(second.review.result)
        second.draft.edit = "Total: 4/5\nQ1 4/5"
        second.computeNow()
        second.deliver(remember: true, writer: take)
        try verify(try disk.load().entries.first?.choice == .scoreFirst, "edit learning")
        second.undo()
        try verify(try disk.load().entries.first?.choice == .scoreLast, "undo")
        second.togglePause()
        try verify(!second.receive("Q1 2/3") && second.draft.reply.isEmpty, "pause")
        second.togglePause()
        _ = second.receive("Q1 6/5")
        copy = ""
        second.deliver(remember: false, writer: take)
        try verify(copy.isEmpty, "ambiguous copy blocked")
        second.clearWindow()
        // Exercise the actual AppKit pasteboard path on a disposable board only.
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        try verify(LocalCopy.put("Total 5/5\nQ1 3/5", on: board), "named board")
        QuickCheck.run(second, board: board)
        try verify(board.string(forType: .string) == "Q1 3/5\nTotal: 3/5", "one-action correction")
        LocalCopy.put("Total 1/3\nQ1 2/3", on: board)
        QuickCheck.run(second, board: board)
        try verify(board.string(forType: .string) == "Q1 2/3\nTotal: 2/3", "next task")
        LocalCopy.put("Q1 6/5", on: board)
        let invalid = board.changeCount
        QuickCheck.run(second, board: board)
        try verify(board.changeCount == invalid, "unsafe marks leave copy intact")
        LocalCopy.put("Q1 3/5", on: board)
        board.setString("private", forType: .init("org.nspasteboard.ConcealedType"))
        let concealed = board.changeCount
        QuickCheck.run(second, board: board)
        try verify(board.changeCount == concealed && second.draft.reply == "Q1 6/5", "concealed type skipped")
        second.draft.prompt = "Original task"
        LocalCopy.put("Q1 4/5", on: board)
        QuickCheck.run(second, board: board)
        try verify(
            second.draft.prompt == "Original task" && board.string(forType: .string) == "Q1 4/5",
            "protect open text")
        second.togglePause()
        let paused = board.changeCount
        QuickCheck.run(second, board: board)
        try verify(second.draft.reply.isEmpty && board.changeCount == paused, "paused shortcut")
        second.togglePause()
        second.forgetAll()
        try verify(try disk.load().count == 0 && second.undoLibrary == nil, "forget all")
        second.clearWindow()
        try verify(second.draft == Draft() && second.example == nil, "close clears")
        let selected = AppModel(store: disk, testing: true)
        try verify(!selected.receiveEdit("Before the reply"), "edit needs baseline")
        try verify(selected.receiveRequest("Don't put total score first when marking"), "request selection")
        try verify(!selected.receiveRequest("Another task"), "request cannot replace work in progress")
        try verify(
            try disk.load().count == 0 && selected.displayedCorrections == [.scoreLast],
            "service request needs approval")
        selected.set(selected.displayedCorrections, origin: .instruction)
        try verify(selected.receiveRequest("Mark this."), "new task after approval")
        let rows = "| Question | Marks |\n|---|---|\n| Q1 | 4/5 |\n| Q2 | 2.5/4 |\n| Q3 | 6/8 |\n| Q4 | 3/3 |"
        let answer = "Total: 17.5/20 (87.5%)\n\n" + rows
        let total = "Total: 15.5/20 (77.5%)"
        try verify(selected.receive(answer), "table from selection")
        try verify(selected.review.result.text == rows + "\n\n" + total, "table corrected")
        try verify(selected.receiveEdit(total + "\n\n" + rows + "\r\n"), "outside edit with trailing newline")
        try verify(!selected.receiveEdit("A new selection"), "edit cannot replace unfinished edit")
        try verify(
            try disk.load().entries.first?.choice == .scoreLast
                && selected.review.suggestion == .rule(.scoreFirst),
            "outside edit needs approval")
        selected.deliver(remember: false, writer: take)
        try verify(
            try disk.load().entries.first?.choice == .scoreLast && selected.draft.reply == answer
                && selected.draft.edit == copy && copy == total + "\n\n" + rows,
            "copy once preserves original and one-off preview")
        selected.deliver(remember: true, writer: take)
        try verify(
            selected.draft.reply == answer && !selected.draft.editing && selected.review.result.text == copy,
            "learning preserves original and reproduces the edit")
        let restarted = AppModel(store: disk, testing: true)
        try verify(restarted.receive(answer), "new task after restart")
        try verify(restarted.review.result.text == total + "\n\n" + rows, "saved edit applied")
        restarted.clearWindow()
        try verify(restarted.receive("Never put total first when marking"), "plain reply")
        try verify(try disk.load().entries.first?.choice == .scoreFirst, "reply cannot train")
        restarted.togglePause()
        try verify(
            !restarted.receiveRequest("Mark this.") && !restarted.receiveEdit("Do not change anything"),
            "paused services")
        restarted.togglePause()
        restarted.forgetAll()
        try verify(try disk.load().count == 0 && restarted.draft == Draft(), "test data cleared")
        #if OFFLINE_ONLY
            print("Offline · \(checks) checks passed · no cross-app module.")
        #else
            print("Companion · \(checks) checks passed · Accessibility not requested.")
        #endif
    }
}
