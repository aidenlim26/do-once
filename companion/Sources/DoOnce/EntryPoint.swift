import AppKit
import DoOnceCore
import SwiftUI

@main struct EntryPoint {
    @MainActor static func main() {
        let app = NSApplication.shared
        let arguments = Set(CommandLine.arguments)
        if !arguments.isDisjoint(with: ["--self-test", "--diagnose"]) {
            app.setActivationPolicy(.prohibited)
            if arguments.contains("--diagnose") {
                #if OFFLINE_ONLY
                    print("Offline edition. No provider inspection.")
                #else
                    ProviderMonitor.diagnose()
                #endif
            } else {
                do {
                    try SelfTest.run()
                } catch {
                    FileHandle.standardError.write(
                        Data("Self-test failed · \(error.localizedDescription)\n".utf8))
                    exit(EXIT_FAILURE)
                }
            }
            return
        }
        #if OFFLINE_ONLY
            let delegate = Delegate()
            let quiet =
                !arguments.contains("--demo-window") && UserDefaults.standard.bool(forKey: "startQuietly")
            app.setActivationPolicy(quiet ? .accessory : .regular)
        #else
            let delegate = AutomaticApp()
            app.setActivationPolicy(.accessory)
        #endif
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

// The legacy offline editor is a separate, sandboxed build. No services,
// editor, clipboard shortcut or dashboard are registered by the companion.
#if OFFLINE_ONLY
    @MainActor final class Delegate: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
        private let title = "DoOnce Offline"
        private var window: NSWindow?
        private var item: NSStatusItem?
        private var model: AppModel!
        private var localKey: NSMenuItem?
        private var pauseItem: NSMenuItem?
        private var testWindow = false
        private let card = AnswerPanel()
        private lazy var shortcut = QuickShortcut { [weak self] in self?.quick() }

        func applicationDidFinishLaunching(_ notification: Notification) {
            testWindow = CommandLine.arguments.contains("--demo-window")
            model = AppModel(store: testWindow ? nil : .standard, testing: testWindow)
            model.statusChanged = { [weak self] in self?.setStatus() }
            model.cardChanged = { [weak self] in
                guard let self else { return }
                self.card.display(self.model) { [weak self] in self?.show() }
            }
            model.shortcutChanged = { [weak self] in self?.configureShortcut() }
            configureShortcut()
            buildMenus()
            if !testWindow || CommandLine.arguments.contains("--test-services") {
                NSApp.servicesProvider = self
            }
            if model.startQuietly && !testWindow && !model.loadFailed {
                NSApp.setActivationPolicy(.accessory)
            } else {
                show()
            }
        }

        func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
            show()
            return true
        }
        func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
        func windowWillClose(_ notification: Notification) {
            model.clearWindow()
            window?.contentView = nil
            window = nil
            NSApp.setActivationPolicy(.accessory)
        }
        func applicationWillTerminate(_ notification: Notification) {
            shortcut.stop()
            model?.clearWindow()
            card.hide()
            if let item { NSStatusBar.system.removeStatusItem(item) }
        }

        @objc func show() {
            if NSApp.activationPolicy() != .regular { NSApp.setActivationPolicy(.regular) }
            if window == nil {
                let win = NSWindow(
                    contentRect: NSRect(x: 0, y: 0, width: 995, height: 690),
                    styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered,
                    defer: false
                )
                win.title = title + (testWindow ? " · Test session" : "")
                win.titlebarAppearsTransparent = true
                win.isReleasedWhenClosed = false
                win.isRestorable = false
                win.tabbingMode = .disallowed
                win.delegate = self
                win.contentView = NSHostingView(rootView: MainView(model: model))
                win.contentMinSize = NSSize(width: 890, height: 640)
                win.center()
                window = win
            }
            window?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
        private func configureShortcut() {
            shortcut.stop()
            localKey?.keyEquivalent = model.quickEnabled && model.canUse ? "d" : ""
            if model.quickEnabled && model.canUse && !shortcut.start() {
                model.configureShortcut(false)
                model.problem = "The shortcut is in use. Check copied text from the DoOnce menu instead."
            }
        }
        @objc private func quick() {
            if testWindow {
                let synthetic = NSPasteboard.withUniqueName()
                defer { synthetic.releaseGlobally() }
                LocalCopy.put("Total: 17.5/20\nQ1 4/5\nQ2 2.5/4\nQ3 6/8\nQ4 3/3", on: synthetic)
                QuickCheck.run(model, board: synthetic)
            } else {
                QuickCheck.run(model, board: .general)
            }
            show()
        }

        @objc private func dictionary() {
            model.page = .dictionary
            show()
        }
        @objc private func privacy() {
            model.page = .settings
            show()
        }
        @objc private func toggle() { model.togglePause() }
        @objc private func undoPreference() { model.undo() }
        @objc private func overview() {
            model.page = .home
            show()
        }
        @objc private func reviewAnswer(_ item: NSMenuItem) {
            guard let id = item.representedObject as? UUID else { return }
            model.reviewRecent(id)
            show()
        }
        @objc private func copyAnswer(_ item: NSMenuItem) {
            guard let id = item.representedObject as? UUID else { return }
            if model.copyRecent(id, writer: LocalCopy.write(for: model)) {
                card.hide()
            } else {
                model.page = .home
                show()
            }
        }
        @objc private func checker() {
            model.page = .check
            show()
        }

        private func setStatus() {
            let icon: String
            if model.paused {
                icon = "pause.circle"
            } else if model.recent?.result.status == .blocked {
                icon = "exclamationmark.bubble.fill"
            } else if model.recent?.result.status == .repaired {
                icon = "checkmark.seal.fill"
            } else {
                icon = model.liveAllowed && model.trusted ? "checkmark.bubble.fill" : "checkmark.bubble"
            }
            item?.button?.image = NSImage(systemSymbolName: icon, accessibilityDescription: title)
            item?.button?.toolTip =
                title + " · " + (model.paused ? "Paused" : (model.recent?.title ?? model.assistance))
            pauseItem?.title = model.paused ? "Resume" : "Pause & clear open text"
        }

        private func add(
            _ menu: NSMenu, _ title: String, _ action: Selector, _ key: String = "", target: AnyObject? = nil
        ) {
            let row = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
            row.target = target
        }
        private func buildMenus() {
            let bar = NSMenu()
            func submenu(_ name: String) -> NSMenu {
                let sub = NSMenu(title: name)
                let row = NSMenuItem()
                row.submenu = sub
                bar.addItem(row)
                return sub
            }
            let app = submenu(title)
            add(app, "Apps & Privacy…", #selector(privacy), ",", target: self)
            let services = NSMenu(title: "Services")
            let serviceRow = app.addItem(withTitle: "Services", action: nil, keyEquivalent: "")
            serviceRow.submenu = services
            NSApp.servicesMenu = services
            app.addItem(.separator())
            add(app, "Hide " + title, #selector(NSApplication.hide(_:)), "h")
            add(app, "Quit " + title, #selector(NSApplication.terminate(_:)), "q")
            let file = submenu("File")
            add(file, "Overview", #selector(overview), "0", target: self)
            add(file, "Check a reply", #selector(checker), "1", target: self)
            localKey = file.addItem(
                withTitle: "Check & copy clipboard text", action: #selector(quick),
                keyEquivalent: model.quickEnabled && model.canUse ? "d" : "")
            localKey?.target = self
            localKey?.keyEquivalentModifierMask = [.command, .control, .option]
            add(file, "Dictionary", #selector(dictionary), "2", target: self)
            add(file, "Close", #selector(NSWindow.performClose(_:)), "w")
            let edit = submenu("Edit")
            add(edit, "Cut", #selector(NSText.cut(_:)), "x")
            add(edit, "Copy", #selector(NSText.copy(_:)), "c")
            add(edit, "Paste", #selector(NSText.paste(_:)), "v")
            add(edit, "Select All", #selector(NSText.selectAll(_:)), "a")
            let win = submenu("Window")
            add(win, "Minimise", #selector(NSWindow.performMiniaturize(_:)), "m")
            NSApp.mainMenu = bar
            NSApp.windowsMenu = win
            let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            let menu = NSMenu()
            menu.delegate = self
            status.menu = menu
            item = status
            setStatus()
        }

        func menuNeedsUpdate(_ menu: NSMenu) {
            menu.removeAllItems()
            let summary = model.paused ? "Paused" : (model.liveAllowed ? model.assistance : "On this Mac")
            menu.addItem(withTitle: title + " · " + summary, action: nil, keyEquivalent: "")
            menu.addItem(.separator())
            if let answer = model.recent, model.canUse {
                if answer.result.review.result.allowed {
                    let copy = menu.addItem(
                        withTitle: "Copy checked reply", action: #selector(copyAnswer(_:)), keyEquivalent: "")
                    copy.target = self
                    copy.representedObject = answer.id
                }
                let action = menu.addItem(
                    withTitle: "Review " + answer.provider.rawValue + " reply…",
                    action: #selector(reviewAnswer(_:)), keyEquivalent: "")
                action.target = self
                action.representedObject = answer.id
                menu.addItem(.separator())
            }
            add(menu, "Overview…", #selector(overview), target: self)
            if !testWindow && model.canUse && model.example == nil {
                add(menu, "Check & copy clipboard text", #selector(quick), target: self)
            }
            add(menu, "Check a reply…", #selector(checker), target: self)
            add(menu, "Dictionary…", #selector(dictionary), target: self)
            if model.undoLibrary != nil && model.canUse && model.example == nil {
                add(menu, "Undo last dictionary change", #selector(undoPreference), target: self)
            }
            add(menu, "Apps & privacy…", #selector(privacy), target: self)
            pauseItem = menu.addItem(withTitle: "Pause", action: #selector(toggle), keyEquivalent: "")
            pauseItem?.target = self
            setStatus()
            menu.addItem(.separator())
            add(menu, "Quit " + title, #selector(NSApplication.terminate(_:)), "q")
        }

        @objc func reviewSelection(
            _ board: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>
        ) {
            // One-way input only. Never inspect a caller-supplied general pasteboard
            // or put a private preference, checked reply or prompt on the service board.
            guard board.name != .general, model.canUse, model.example == nil,
                let value = PlainInput.read(board)?.text
            else {
                error.pointee =
                    "Resume DoOnce, exit any demo and select one plain-text item up to 32 KB." as NSString
                return
            }
            switch userData {
            case "request":
                guard model.receiveRequest(value) else {
                    error.pointee =
                        "Finish editing and clear the previous request in DoOnce first." as NSString
                    return
                }
            case "edit":
                guard model.receiveEdit(value) else {
                    error.pointee =
                        "Open the original reply in DoOnce first. Finish any previous edit." as NSString
                    return
                }
            case "reply", nil, "":
                guard model.receive(value) else {
                    error.pointee = "Finish editing and clear the previous reply in DoOnce first." as NSString
                    return
                }
            default:
                error.pointee = "Unknown DoOnce service." as NSString
                return
            }
            show()
        }
    }
#endif
