#if !OFFLINE_ONLY
    import AppKit
    import ApplicationServices
    import DoOnceCore
    import SwiftUI

    /// A separately armed, time-limited, synthetic test. Same signed app and insertion
    /// path as production. No user profile, saved settings, clipboard or menu services.
    /// Never read a draft unless its field was first seen empty in this test and its
    /// current character count and cursor location match the exact test phrase.
    @MainActor @Observable final class UnsentTest {
        static let phrase = "Mark this."
        var service: Provider = .chatGPT
        var authorised = AXIsProcessTrusted()
        var running = false
        var completed = false
        var passed = false
        var status = "Test is off."
        private var loop: Task<Void, Never>?
        private var seen: AXUIElement?
        private var host: NSRunningApplication?
        private var state = Assist()
        private var fixed = Library()
        private var attempted = false

        init() {
            fixed.set(.scoreLast)
            say("Test window ready. No chat access yet.")
        }
        private func say(_ message: String) {
            if status != message {
                status = message
                // All messages are fixed diagnostic labels, never data from another app.
                FileHandle.standardOutput.write(Data((message + "\n").utf8))
            }
        }
        func refresh() { authorised = AXIsProcessTrusted() }
        func start() {
            refresh()
            guard authorised, !running, !attempted else { return }
            seen = nil
            host = nil
            state.reset()
            running = true
            completed = false
            say("Armed for three minutes. Focus a new, empty \(service.rawValue) message box.")
            loop = Task { [weak self] in
                for _ in 0..<600 {
                    try? await Task.sleep(for: .milliseconds(300))
                    guard !Task.isCancelled, let self, self.running else { return }
                    self.check()
                }
                self?.stop("Test timed out. No further access.")
            }
        }

        func stop(_ message: String) {
            loop?.cancel()
            loop = nil
            seen = nil
            host = nil
            state.reset()
            running = false
            completed = attempted
            say(message)
        }

        private func check() {
            guard AXIsProcessTrusted() else {
                stop("Permission off. Test stopped.")
                return
            }
            guard let app = NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier,
                service.identifiers.contains(id)
            else {
                state.reset()
                seen = nil
                host = nil
                return
            }
            if host != app {
                guard ProviderMonitor.signatureMatches(app, service) else {
                    stop("App identity mismatch. No access.")
                    return
                }
                host = app
                seen = nil
            }
            let target = AXUIElementCreateApplication(app.processIdentifier)
            guard AXUIElementSetMessagingTimeout(target, 0.12) == .success,
                let box = ProviderMonitor.focus(target, pid: app.processIdentifier, service: service)
            else {
                say("No recognised \(service.rawValue) message box. No text read.")
                state.reset()
                return
            }
            guard let size = ProviderMonitor.attribute(box, kAXNumberOfCharactersAttribute) as? Int else {
                say("The field does not expose a character count. No text read.")
                return
            }
            if size == 0 {
                seen = box
                state.reset()
                say("Empty box recognised. Type Mark this. with a full stop. Do not send.")
                return
            }
            guard let seen, CFEqual(seen, box) else {
                state.reset()
                say("First focus an empty message box for a moment.")
                return
            }
            let phrase = Self.phrase
            guard size == phrase.utf16.count, ProviderMonitor.caretAtEnd(box, phrase) else {
                state.reset()
                say("Waiting for the exact test phrase and cursor at the end.")
                return
            }
            guard ProviderMonitor.draft(box) == phrase else {
                stop("Different draft detected. Left untouched.")
                return
            }
            say("Test phrase confirmed. Waiting for the normal pause.")
            guard
                let action = state.sample(
                    phrase, time: ProcessInfo.processInfo.systemUptime, library: fixed, learn: false,
                    prepare: true, quick: true
                ),
                case .prepare(let ready) = action,
                let current = ProviderMonitor.focus(target, pid: app.processIdentifier, service: service),
                CFEqual(current, box),
                NSWorkspace.shared.frontmostApplication == app, !attempted
            else { return }
            attempted = true
            passed = ProviderMonitor.append(ready, after: phrase, box: current, app: app)
            stop(
                passed
                    ? "PASS · Visible preference appended and read back. No send action."
                    : "Insertion unavailable or unverified. No retry. Inspect the unsent draft.")
        }
    }

    struct TestWindow: View {
        @Bindable var test: UnsentTest
        var close: () -> Void = { NSApp.terminate(nil) }
        var body: some View {
            VStack(alignment: .leading, spacing: 16) {
                SectionHead(
                    title: "Test a draft without sending",
                    subtitle: "No saved preferences, clipboard access or conversation history.")
                Picker("Test app", selection: $test.service) {
                    ForEach(Provider.allCases) { app in Text(app.rawValue).tag(app) }
                }.pickerStyle(.segmented).disabled(test.running || test.completed)
                VStack(alignment: .leading, spacing: 9) {
                    Label(
                        test.authorised ? "Accessibility is on" : "Allow DoOnce in Accessibility",
                        systemImage: "hand.raised"
                    )
                    .font(.headline)
                    Text(
                        "Only enable this app if you trust it. You can turn it off after the test in System Settings → Privacy & Security → Accessibility."
                    )
                    if !test.authorised {
                        HStack {
                            Button("Request Accessibility…") { ProviderMonitor.requestPermission() }
                            Button("Check again") { test.refresh() }
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(14).panel()
                Text(
                    "Start the test, then open a new regular chat in \(test.service.rawValue). Click the empty message box, wait a second, type the line below and leave the cursor at the end. Do not press Return."
                )
                .fixedSize(horizontal: false, vertical: true)
                Text(UnsentTest.phrase).font(.system(.title2, design: .monospaced)).fontWeight(.medium)
                    .padding(12).frame(maxWidth: .infinity, alignment: .leading).panel(
                        fill: Palette.accent.opacity(0.09))
                Text(
                    "DoOnce will try to append a total-last instruction once. Review and discard the draft. AI apps can process unsent text."
                ).font(.callout).foregroundStyle(.secondary)
                Divider()
                Text(test.status).fontWeight(.medium).foregroundStyle(Palette.accent).fixedSize(
                    horizontal: false, vertical: true)
                Spacer(minLength: 0)
                HStack {
                    Button("Close test") {
                        if test.running { test.stop("Stopped. No further access.") }
                        close()
                    }
                    Spacer()
                    if test.running {
                        Button("Stop test") { test.stop("Stopped. No further access.") }
                    } else if !test.completed {
                        Button("Start test") { test.start() }.buttonStyle(.borderedProminent).disabled(
                            !test.authorised)
                    }
                }.controlSize(.large)
            }.padding(24).frame(width: 550, height: 562).tint(Palette.accent)
                .onReceive(
                    NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.willSleepNotification)
                        .merge(
                            with: NSWorkspace.shared.notificationCenter.publisher(
                                for: NSWorkspace.screensDidSleepNotification),
                            NSWorkspace.shared.notificationCenter.publisher(
                                for: NSWorkspace.sessionDidResignActiveNotification))
                ) { _ in
                    if test.running { test.stop("Mac session interrupted. Test stopped.") }
                }
                .onDisappear {
                    if test.running { test.stop("Stopped. No further access.") }
                }
                .onReceive(
                    NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
                ) {
                    _ in test.refresh()
                }
        }
    }
#endif
