// Developer-only snapshots of local, synthetic SwiftUI views. No screenshots
// of the desktop, other windows, live permissions or personal data.
import AppKit
import DoOnceCore
import SwiftUI

@main @MainActor struct ViewChecks {
    static func main() async throws {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        if CommandLine.arguments.contains("--owned-chat") {
            app.setActivationPolicy(.regular)
            try NativeConversation.hostFixture()
            return
        }
        if CommandLine.arguments.contains("--native") {
            do {
                try await NativeConversation.run()
                return
            } catch {
                print("FAIL · " + error.localizedDescription)
                exit(1)
            }
        }
        let model = AppModel(store: nil, testing: true)
        let folder = URL(fileURLWithPath: ".build/ui", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        func render<V: View>(_ name: String, _ view: V, size: NSSize, dark: Bool = false, wait: Int = 250)
            async throws
        {
            let host = NSHostingView(rootView: view)
            let box = NSRect(origin: .zero, size: size)
            let window = NSWindow(contentRect: box, styleMask: [.titled], backing: .buffered, defer: false)
            window.isRestorable = false
            window.title = "Test only"
            window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            window.contentView = host
            window.setContentSize(size)
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(wait))
            host.layoutSubtreeIfNeeded()
            guard let image = host.bitmapImageRepForCachingDisplay(in: host.bounds) else {
                throw ViewFailure()
            }
            host.cacheDisplay(in: host.bounds, to: image)
            guard let data = image.representation(using: .png, properties: [:]), data.count > 2500,
                host.frame.width <= size.width + 1, host.frame.height <= size.height + 1
            else { throw ViewFailure() }
            let url = folder.appendingPathComponent(name + ".png")
            try data.write(to: url)
            print("\(name) · \(Int(host.frame.width)) × \(Int(host.frame.height)) · \(data.count) bytes")
            window.contentView = nil
        }
        let small = NSSize(width: 890, height: 640)
        let setup = AutomaticSetup(model: model, firstRun: true, apply: { _, _, _ in }, dismiss: {})
        try await render("setup", setup, size: NSHostingView(rootView: setup).fittingSize)
        let receipt = LearnedReceipt(provider: .chatGPT, label: Choice.scoreLast.label, undo: {})
        try await render("learned", receipt, size: NSHostingView(rootView: receipt).fittingSize, dark: true)
        try await render("overview", MainView(model: model), size: small)
        model.page = .settings
        model.apps = [.chatGPT, .gemini]
        model.checkApps = [.gemini]
        model.assistPrepare = true
        model.learnSent = true
        try await render("settings", MainView(model: model), size: small, dark: true)
        try await render(
            "sample", SampleChatView(model: model), size: NSSize(width: 670, height: 640), wait: 3600)
        model.page = .dictionary
        model.set([.scoreFirst], origin: .manual)
        try await render("dictionary", MainView(model: model), size: small, dark: true)
        model.beginExample(.marks)
        try await render("editing", MainView(model: model), size: small)
        model.endExample()
        let example = SampleChat(.gemini, library: model.library)
        example.type("Mark this.")
        example.tick(0)
        example.tick(0.5)
        example.submitSample()
        example.showSample("Total: 17.5/20 (87.5%)\nQ1 4/5\nQ2 2.5/4\nQ3 6/8\nQ4 3/3", streaming: false)
        example.tick(0.7)
        guard case .result(let report) = example.tick(2.2) else { throw ViewFailure() }
        model.witnessed(.composer, in: .gemini)
        model.notePrepared(.gemini)
        model.witnessed(.confirmed, in: .gemini)
        model.witnessed(.completed, in: .gemini)
        model.present(report, from: .gemini)
        guard let recent = model.recent else { throw ViewFailure() }
        let card = AnswerCard(model: model, answer: recent, open: {}, close: {})
        try await render("card", card.background(Palette.bg), size: NSSize(width: 355, height: 152))
        let expanded = AnswerCard(model: model, answer: recent, open: {}, close: {}, expanded: true)
        try await render(
            "preview", expanded.background(Palette.pane), size: NSSize(width: 355, height: 355), dark: true)
        model.page = .activity
        try await render("activity", MainView(model: model), size: small)
        model.togglePause()
        try await render("paused", MainView(model: model), size: small, dark: true)
        print("Only isolated, generated fixtures were rendered.")
    }
    struct ViewFailure: Error {}
}
