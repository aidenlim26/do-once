// Development only. The source archive's test program owns its isolated
// WebKit document. No provider connection, account, profile or network.
import AppKit
import DoOnceCore
import WebKit

@MainActor final class FixtureHost: NSObject, WKScriptMessageHandlerWithReply {
    private let folder: URL
    private var pipes: [String: Bridge] = [:]
    init(folder: URL) { self.folder = folder }

    func userContentController(
        _ userContentController: WKUserContentController, didReceive message: WKScriptMessage,
        replyHandler: @escaping @MainActor @Sendable (Any?, String?) -> Void
    ) {
        do {
            guard let body = message.body as? [String: Any], let id = body["connection"] as? String else {
                replyHandler(nil, "Missing connection")
                return
            }
            let input = try JSONSerialization.data(withJSONObject: body)
            let command = try JSONDecoder().decode(Command.self, from: input)
            if pipes[id] == nil { pipes[id] = Bridge(store: LocalStore(folder: folder)) }
            let answer = pipes[id]!.handle(command, now: ProcessInfo.processInfo.systemUptime)
            let bytes = try JSONEncoder().encode(answer)
            replyHandler(try JSONSerialization.jsonObject(with: bytes), nil)
        } catch { replyHandler(nil, "Invalid test command") }
    }
}

@main @MainActor struct DOMCheck {
    static func main() async {
        do {
            let app = NSApplication.shared
            app.setActivationPolicy(.accessory)
            let storage = FileManager.default.temporaryDirectory.appending(
                path: "DoOnce-Fixture-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: storage) }
            let config = WKWebViewConfiguration()
            config.websiteDataStore = .nonPersistent()
            config.userContentController.addScriptMessageHandler(
                FixtureHost(folder: storage), contentWorld: .page, name: "fixture")
            let size = NSRect(x: 0, y: 0, width: 900, height: 680)
            let window = NSPanel(
                contentRect: size, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
                defer: false)
            let view = WKWebView(frame: size, configuration: config)
            window.contentView = view
            window.setFrameOrigin(NSPoint(x: -10000, y: -10000))
            window.orderFront(nil)
            defer { window.orderOut(nil) }
            view.loadHTMLString(
                """
                <!doctype html><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'">
                <title>Own local test fixture</title><body id="fixture"></body>
                """, baseURL: nil)
            var loaded = false
            for _ in 0..<80 {
                if (try? await view.evaluateJavaScript("document.body?.id")) as? String == "fixture" {
                    loaded = true
                    break
                }
                try await Task.sleep(for: .milliseconds(50))
            }
            guard loaded else { throw CocoaError(.fileReadUnknown) }
            let files = [
                "Browser/Extension/sites.js", "Browser/Extension/conversation.js",
                "Browser/Extension/activation.js", "Tools/web-fixtures.js", "Tools/dom-check.js",
            ]
            let script = try files.map { try String(contentsOfFile: $0, encoding: .utf8) }.joined(
                separator: "\n")
            let result = try await view.callAsyncJavaScript(
                script, arguments: [:], in: nil, contentWorld: .page)
            guard let lines = result as? [String], !lines.isEmpty else {
                throw CocoaError(.fileReadCorruptFile)
            }
            for line in lines { print(line) }
            if lines.last != "PASS · WebKit fixture complete" { exit(EXIT_FAILURE) }
        } catch {
            print("FAIL · \(error) · \((error as NSError).userInfo)")
            exit(EXIT_FAILURE)
        }
    }
}
