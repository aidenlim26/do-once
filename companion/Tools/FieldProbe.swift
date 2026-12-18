// Synthetic in-process fixture only. Never looks at another app or asks for permission.
import AppKit
import ApplicationServices

@MainActor
final class FieldProbe: NSObject, NSApplicationDelegate, NSTextViewDelegate {
    private var window: NSWindow?
    private var changed = 0
    private var received = false
    private var reply = NSTextField(labelWithString: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        let host = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 220),
            styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window = host
        host.title = "DoOnce · local test"
        host.center()
        let field = NSTextView(frame: NSRect(x: 18, y: 16, width: 440, height: 94))
        field.isRichText = false
        field.delegate = self
        field.setAccessibilityLabel("Synthetic composer")
        reply.frame = NSRect(x: 18, y: 134, width: 440, height: 62)
        host.contentView?.addSubview(field)
        host.contentView?.addSubview(reply)
        host.makeKeyAndOrderFront(nil)
        host.makeFirstResponder(field)
        field.insertText("Mark this.", replacementRange: NSRange(location: 0, length: 0))
        let readOK = field.accessibilityValue() == "Mark this."
        field.setAccessibilityValue("Mark this. Show the total last.")
        let editOK = field.string == "Mark this. Show the total last."
        let button = NSButton(title: "Submit fixture", target: self, action: #selector(submit))
        button.performClick(nil)
        let replyOK = reply.accessibilityValue() == "Q1 4/5\nTotal 4/5"
        print(
            "Own test field • read=\(readOK) editable=\(editOK) changeEvents=\(changed) submit=\(received) reply=\(replyOK)"
        )
        print(
            "AX trust for this executable: \(AXIsProcessTrusted()). No permission requested. No external UI accessed."
        )
        let pass = readOK && editOK && changed > 0 && received && replyOK
        host.orderOut(nil)
        exit(pass ? 0 : 1)
    }

    func textDidChange(_ notification: Notification) { changed += 1 }

    @objc private func submit() {
        received = true
        reply.stringValue = "Q1 4/5\nTotal 4/5"
    }
}

@main
struct Launch {
    @MainActor static func main() {
        let app = NSApplication.shared
        let probe = FieldProbe()
        app.setActivationPolicy(.accessory)
        app.delegate = probe
        withExtendedLifetime(probe) { app.run() }
    }
}
