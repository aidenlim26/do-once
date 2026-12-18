// Development client for the public macOS Services interface. A separate,
// named pasteboard carries fixed fixtures. Never use the user's clipboard.
import AppKit

@main
struct ServiceProbe {
    @MainActor static func main() {
        let options = Array(CommandLine.arguments.dropFirst())
        if options == ["refresh"] {
            // Explicit repair for stale macOS Services entries after an upgrade.
            _ = NSApplication.shared
            NSUpdateDynamicServices()
            return
        }
        guard options.count == 2, ["offline", "companion"].contains(options[0]),
            ["teach", "reply", "edit", "request", "sequence", "next"].contains(options[1])
        else {
            print("Choose offline|companion then teach|request|reply|edit|sequence|next.")
            exit(2)
        }
        let identifier = "local.doonce." + options[0]
        let suffix = " with DoOnce" + (options[0] == "offline" ? " Offline" : "")
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        guard NSRunningApplication.runningApplications(withBundleIdentifier: identifier).count == 1 else {
            print("Run exactly one matching edition with --demo-window --test-services first.")
            exit(2)
        }
        let body = "| Question | Marks |\n|---|---|\n| Q1 | 4/5 |\n| Q2 | 2.5/4 |\n| Q3 | 6/8 |\n| Q4 | 3/3 |"
        let fixtures = [
            "teach": ("Prepare request", "Don't put total score first when marking"),
            "request": ("Prepare request", "Mark this."),
            "reply": ("Check reply", "Total: 17.5/20 (87.5%)\n\n" + body + "\n"),
            "edit": ("Compare my edit", "Total: 15.5/20 (77.5%)\n\n" + body + "\n"),
            "next": ("Check reply", "Q1 7/8\nQ2 3.5/5\nQ3 4/6\nQ4 5/6\nTotal: 21/25 (84%)\n"),
        ]
        for step in options[1] == "sequence" ? ["request", "reply", "edit"] : [options[1]] {
            guard let (name, fixture) = fixtures[step], send(name + suffix, fixture) else {
                print("Fixture rejected at \(step). Check service registration and open editor state.")
                exit(1)
            }
            print("\(step) dispatched. No return text. Confirm receipt in the test window.")
        }
    }

    @MainActor static func send(_ service: String, _ fixture: String) -> Bool {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.prepareForNewContents(with: .currentHostOnly)
        guard board.setString(fixture, forType: .string) else { return false }
        let revision = board.changeCount
        guard NSPerformService(service, board) else {
            print("macOS could not deliver \(service).")
            return false
        }
        // A send-only dispatch is not an acknowledgement from the receiver.
        // Keep the board available for a full event-loop turn before release.
        // The proof of delivery is the checker's Activity row and visible output.
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
        guard board.changeCount == revision && board.string(forType: .string) == fixture else {
            print("Unexpected change to the fixture pasteboard.")
            return false
        }
        return true
    }
}
