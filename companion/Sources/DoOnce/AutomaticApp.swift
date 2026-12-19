#if !OFFLINE_ONLY
    import AppKit
    import ApplicationServices
    import DoOnceCore
    import ServiceManagement
    import SwiftUI

    /// Ordinary use has no main window. The single setup sheet exists for user
    /// consent, macOS permissions and subsequent changes to that consent.
    @MainActor final class AutomaticApp: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
        private var model: AppModel!
        private var monitor: ProviderMonitor?
        private let card = AnswerPanel()
        private var item: NSStatusItem?
        private var window: NSWindow?
        private var permission: Task<Void, Never>?
        private let demo = CommandLine.arguments.contains("--demo-window")
        private var configured: Bool { !demo && UserDefaults.standard.bool(forKey: "backgroundConsentV1") }

        func applicationDidFinishLaunching(_ notification: Notification) {
            model = AppModel(store: demo ? nil : .standard, testing: demo)
            model.automaticPolicy(
                configured ? model.apps : [], followUp: configured && model.automaticFollowUp)
            let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            let menu = NSMenu()
            menu.delegate = self
            status.menu = menu
            item = status
            model.statusChanged = { [weak self] in self?.updateIcon() }
            model.cardChanged = { [weak self] in
                guard let self else { return }
                self.card.display(self.model)
            }
            model.caution = { [weak self] provider, message in
                self?.card.caution(provider, message)
            }
            model.confirmedChange = { [weak self] provider, values in
                guard let self else { return }
                self.card.learned(self.model, provider: provider, choices: values)
            }
            if !demo {
                let watcher = ProviderMonitor(model: model)
                monitor = watcher
                watcher.leftProvider = { [weak self] in
                    self?.model.dismissAnswer()
                    self?.card.hide()
                }
                model.dictionaryChanged = { [weak self] in self?.monitor?.resetTurn() }
                model.changedConsent = { [weak self] in self?.refresh() }
                model.retryRequested = { [weak self] in self?.monitor?.prepareRetry($0) ?? false }
            }
            refresh()
            if !configured || model.loadFailed { setup() }
        }

        private func refresh() {
            permission?.cancel()
            permission = nil
            monitor?.update()
            updateIcon()
            guard model.liveAllowed, !model.trusted else { return }
            // Permission can change in System Settings without reactivating a
            // menu bar app. Never trigger a permission prompt from this loop.
            permission = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(1))
                    guard !Task.isCancelled, let self, self.model.liveAllowed else { return }
                    if AXIsProcessTrusted() {
                        self.monitor?.update()
                        self.updateIcon()
                        self.window?.close()
                        return
                    }
                }
            }
        }
        private func updateIcon() {
            let icon: String
            if model.paused || model.apps.isEmpty {
                icon = "pause.circle"
            } else if !model.trusted || model.loadFailed {
                icon = "exclamationmark.bubble"
            } else if model.recent?.result.status == .blocked {
                icon = "exclamationmark.bubble.fill"
            } else if model.recent?.result.status == .repaired {
                icon = "checkmark.seal.fill"
            } else {
                icon = "checkmark.bubble.fill"
            }
            let image = NSImage(systemSymbolName: icon, accessibilityDescription: "DoOnce")
            image?.isTemplate = true
            item?.button?.image = image
            item?.button?.toolTip = "DoOnce · " + summary
        }
        private var summary: String {
            if model.loadFailed { return "Preferences unavailable" }
            if model.apps.isEmpty { return "Desktop chat is off" }
            if model.paused { return "Desktop chat is paused" }
            if !model.trusted { return "Needs Accessibility permission" }
            return model.assistance
        }
        private func add(_ menu: NSMenu, _ title: String, _ action: Selector? = nil) {
            let row = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
            if action != nil { row.target = self }
        }
        func menuNeedsUpdate(_ menu: NSMenu) {
            menu.removeAllItems()
            add(menu, "DoOnce · " + summary)
            if model.liveAllowed && model.trusted {
                add(
                    menu,
                    "This session · \(model.learnedCount) saved · \(model.preparedCount) prepared · \(model.checkedCount) checked"
                )
            }
            menu.addItem(.separator())
            if model.loadFailed { add(menu, "Reload local preferences", #selector(reload)) }
            if !model.apps.isEmpty && !model.loadFailed {
                add(menu, model.paused ? "Resume desktop chat" : "Pause desktop chat", #selector(pause))
            }
            add(menu, "Desktop apps & privacy…", #selector(setup))
            if !model.paused && !model.loadFailed && !demo {
                _ = model.syncProfile()
                if model.undoLibrary != nil { add(menu, "Undo last preference change", #selector(undo)) }
                if model.library.count > 0 {
                    let row = menu.addItem(withTitle: "Saved on this Mac", action: nil, keyEquivalent: "")
                    let saved = NSMenu()
                    for entry in model.library.entries {
                        let child = saved.addItem(
                            withTitle: entry.id.title + " · " + entry.choice.label,
                            action: #selector(toggleRule(_:)), keyEquivalent: "")
                        child.target = self
                        child.state = entry.enabled ? .on : .off
                        child.representedObject = entry.id.rawValue
                        child.toolTip = "Enable or pause this preference"
                    }
                    if !model.library.terms.isEmpty {
                        add(saved, "\(model.library.terms.count) local word replacements")
                    }
                    saved.addItem(.separator())
                    add(saved, "Forget saved preferences…", #selector(forget))
                    row.submenu = saved
                }
            }
            menu.addItem(.separator())
            add(menu, "Quit DoOnce", #selector(quit))
        }
        @objc private func reload() { model.reload() }
        @objc private func quit() { NSApp.terminate(nil) }
        @objc private func pause() {
            model.togglePause()
            updateIcon()
        }
        @objc private func undo() { model.undo() }
        @objc private func toggleRule(_ sender: NSMenuItem) {
            guard let name = sender.representedObject as? String, let topic = Topic(rawValue: name) else {
                return
            }
            var next = model.library
            next.toggle(topic)
            model.save(next, message: "Updated the saved preference.")
        }
        @objc private func forget() {
            let alert = NSAlert()
            alert.messageText = "Forget all saved preferences on this Mac?"
            alert.informativeText =
                "This clears the shared desktop and browser dictionary, including local word replacements. It won’t change any chat."
            alert.addButton(withTitle: "Cancel")
            alert.addButton(withTitle: "Forget all")
            if alert.runModal() == .alertSecondButtonReturn { model.forgetAll() }
        }
        @objc private func setup() {
            guard let model else { return }
            if window == nil {
                let view = AutomaticSetup(
                    model: model, firstRun: !configured,
                    apply: { [weak self] apps, retry, login in self?.apply(apps, retry: retry, login: login)
                    },
                    dismiss: { [weak self] in self?.window?.close() })
                let host = NSHostingView(rootView: view)
                let win = NSWindow(
                    contentRect: NSRect(origin: .zero, size: host.fittingSize),
                    styleMask: [.titled, .closable], backing: .buffered, defer: false)
                win.title = "DoOnce"
                win.titlebarAppearsTransparent = true
                win.titleVisibility = .hidden
                win.isReleasedWhenClosed = false
                win.isRestorable = false
                win.tabbingMode = .disallowed
                win.contentView = host
                win.delegate = self
                win.center()
                window = win
            }
            window?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
        private func apply(_ apps: Set<Provider>, retry: Bool, login: Bool) {
            guard !demo, !model.loadFailed else { return }
            let service = SMAppService.mainApp
            let registered = service.status == .enabled || service.status == .requiresApproval
            model.problem = ""
            if login != registered {
                do {
                    if login { try service.register() } else { try service.unregister() }
                } catch {
                    model.problem =
                        "Couldn’t change login. Keep DoOnce in Applications and check Login Items."
                    return
                }
            }
            model.automaticPolicy(apps, followUp: retry)
            model.consentChanged()
            UserDefaults.standard.set(true, forKey: "backgroundConsentV1")
            if login && service.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            }
            if !apps.isEmpty && !AXIsProcessTrusted() {
                ProviderMonitor.requestPermission()
                if model.paused { window?.close() }
            } else {
                window?.close()
            }
            updateIcon()
        }
        func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
            setup()
            return true
        }
        func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
        func windowWillClose(_ notification: Notification) {
            if let win = notification.object as? NSWindow, win === window { window = nil }
            if demo { NSApp.terminate(nil) }
        }
        func applicationWillTerminate(_ notification: Notification) {
            permission?.cancel()
            monitor?.stop()
            model?.dismissAnswer()
            card.hide()
            if let item { NSStatusBar.system.removeStatusItem(item) }
        }
    }
#endif
