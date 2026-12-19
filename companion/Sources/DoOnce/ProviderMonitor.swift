#if !OFFLINE_ONLY
    import AppKit
    import ApplicationServices
    import DoOnceCore
    import Security

    /// The standard edition's opt-in, foreground-only adapter. No keyboard or
    /// clipboard stream. Message discovery requires separate consent.
    @MainActor final class ProviderMonitor: NSObject {
        private let model: AppModel
        private var job: Task<Void, Never>?
        private var wake: Task<Void, Never>?
        private let changes = ComposerChanges()
        private let focusChanges = ComposerChanges()
        var leftProvider: (() -> Void)?
        private var session = LiveSession<AccessibleNode>(AssistancePolicy())
        private var field: AXUIElement?
        private var window: AXUIElement?
        private var process: NSRunningApplication?
        private var provider: Provider?
        private var allowed: Bool {
            #if OWNED_CHAT_TEST
                return FixtureIdentity.enabled(model)
            #else
                return model.liveAllowed
            #endif
        }
        private func eligibleService(_ app: NSRunningApplication) -> Provider? {
            #if OWNED_CHAT_TEST
                return FixtureIdentity.service(app, model)
            #else
                guard let id = app.bundleIdentifier else { return nil }
                return model.apps.first { $0.identifiers.contains(id) && model.policy(for: $0).enabled }
            #endif
        }
        private func verified(_ app: NSRunningApplication, _ service: Provider) -> Bool {
            #if OWNED_CHAT_TEST
                return FixtureIdentity.service(app, model) == service
            #else
                return Self.signatureMatches(app, service)
            #endif
        }
        private var suspended = Set<Notification.Name>()
        private static let wakeEvents: [Notification.Name: Notification.Name] = [
            NSWorkspace.didWakeNotification: NSWorkspace.willSleepNotification,
            NSWorkspace.screensDidWakeNotification: NSWorkspace.screensDidSleepNotification,
            NSWorkspace.sessionDidBecomeActiveNotification: NSWorkspace.sessionDidResignActiveNotification,
        ]

        init(model: AppModel) {
            self.model = model
            super.init()
            if !model.testing {
                let events =
                    Array(Self.wakeEvents.keys) + Array(Self.wakeEvents.values)
                    + [
                        NSWorkspace.didActivateApplicationNotification,
                        NSWorkspace.didDeactivateApplicationNotification,
                    ]
                for event in events {
                    NSWorkspace.shared.notificationCenter.addObserver(
                        self, selector: #selector(workspaceChanged(_:)), name: event, object: nil)
                }
            }
            changes.changed = { [weak self] in
                guard let self, self.wake == nil else { return }
                self.wake = Task { [weak self] in
                    guard !Task.isCancelled, let self else { return }
                    self.wake = nil
                    self.tick()
                }
            }
            focusChanges.changed = changes.changed
        }
        /// Cancel at the app boundary even if focus returns before the next
        /// polling interval. Do not carry a reply preview across user sessions.
        @objc func workspaceChanged(_ note: Notification) {
            if Self.wakeEvents.values.contains(note.name) {
                suspended.insert(note.name)
                model.dismissAnswer()
                update()
            } else if let reason = Self.wakeEvents[note.name] {
                if suspended.remove(reason) != nil && suspended.isEmpty { update() }
            } else if note.name == NSWorkspace.didDeactivateApplicationNotification {
                guard let process,
                    note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication == process
                else { return }
                self.process = nil
                provider = nil
                focusChanges.stop()
                clear("Waiting for an enabled app")
            } else if job != nil && !model.inspecting && suspended.isEmpty && field == nil {
                tick()
            }
        }
        private func clear(_ status: String) {
            if field != nil { leftProvider?() }
            wake?.cancel()
            wake = nil
            changes.stop()
            session.clear()
            field = nil
            window = nil
            model.canRetry = false
            model.assistance = status
        }

        func stop() {
            job?.cancel()
            job = nil
            process = nil
            provider = nil
            focusChanges.stop()
            clear("Off")
        }

        func resetTurn() {
            session.protect()
            model.canRetry = false
        }

        func update() {
            if model.inspecting {
                model.inspecting = false
                model.inspection = "Inspection cancelled."
            }
            stop()
            guard suspended.isEmpty else { return }
            model.trusted = AXIsProcessTrusted()
            guard allowed else { return }
            guard model.trusted else {
                model.assistance = "Needs Accessibility permission"
                return
            }
            job = Task { [weak self] in
                while !Task.isCancelled {
                    self?.tick()
                    let delay =
                        self?.process == nil
                        ? 750 : (self?.field == nil ? 240 : (self?.session.checking == true ? 350 : 110))
                    try? await Task.sleep(for: .milliseconds(delay))
                }
            }
        }

        /// The compatibility check never reads AXValue, changes the draft or sends a message.
        /// Expose only the presence of an empty, identified composer and its capabilities.
        func inspect() {
            update()
            guard suspended.isEmpty, !model.paused, !model.testing, model.example == nil, !model.apps.isEmpty,
                model.trusted
            else {
                return
            }
            job?.cancel()
            model.inspecting = true
            model.inspection = "Focus an empty message box in an enabled app. Leave it empty for a moment."
            model.assistance = "Inspecting for 30 seconds"
            job = Task { [weak self] in
                for _ in 0..<60 {
                    try? await Task.sleep(for: .milliseconds(500))
                    guard !Task.isCancelled, let self, self.model.inspecting else { return }
                    if let result = self.inspectFrontmost() {
                        self.finish(result)
                        return
                    }
                }
                self?.finish("No supported empty message box detected. Use the checked copy workflow.")
            }
        }

        private func finish(_ result: String) {
            model.inspecting = false
            model.inspection = result
            model.record(result, "magnifyingglass")
            update()
        }
        private func inspectFrontmost() -> String? {
            guard AXIsProcessTrusted(), !model.paused,
                let app = NSWorkspace.shared.frontmostApplication,
                let id = app.bundleIdentifier,
                let service = model.apps.first(where: { $0.identifiers.contains(id) })
            else { return nil }
            guard Self.signatureMatches(app, service) else { return "App identity could not be verified." }
            let target = AXUIElementCreateApplication(app.processIdentifier)
            guard AXUIElementSetMessagingTimeout(target, 0.12) == .success,
                let box = Self.focus(target, pid: app.processIdentifier, service: service),
                let length = Self.attribute(box, kAXNumberOfCharactersAttribute) as? Int, length == 0
            else { return nil }
            var attributes: CFArray?
            guard AXUIElementCopyAttributeNames(box, &attributes) == .success,
                let keys = attributes as? [String], keys.contains(kAXValueAttribute)
            else {
                return "\(service.rawValue) · The message box does not expose a standard text value."
            }
            var writable: DarwinBoolean = false
            let supported =
                AXUIElementIsAttributeSettable(box, kAXSelectedTextAttribute as CFString, &writable)
                == .success
                && writable.boolValue && Self.caretAtEnd(box, "")
            return service.rawValue
                + (supported
                    ? " · Empty box found. Insertion is advertised. Reading and writing remain untested."
                    : " · Empty box found. Safe insertion unavailable. Use Preview prompt.")
        }

        static func requestPermission() {
            // Only called by an explicit button in Apps & privacy.
            let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
        }

        /// Health check is limited to public bundle metadata, signature validation and a
        /// read-only permission query. It never asks another process for UI text.
        static func diagnose() {
            print("Accessibility authorised = \(AXIsProcessTrusted())")
            for name in Provider.allCases {
                let ids = name.identifiers.sorted()
                let installed = ids.contains {
                    NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil
                }
                let running = ids.flatMap {
                    NSRunningApplication.runningApplications(withBundleIdentifier: $0)
                }
                let signed = running.contains { signatureMatches($0, name) }
                print(
                    "\(name.rawValue) installed = \(installed), running = \(!running.isEmpty), verified running identity = \(signed)"
                )
            }
        }

        static func signatureMatches(_ app: NSRunningApplication, _ provider: Provider) -> Bool {
            guard let id = app.bundleIdentifier, provider.identifiers.contains(id), !app.isTerminated else {
                return false
            }
            let attributes =
                [kSecGuestAttributePid as String: NSNumber(value: app.processIdentifier)] as CFDictionary
            var guest: SecCode?
            var requirement: SecRequirement?
            let expression =
                "anchor apple generic and identifier \"\(id)\" and certificate leaf[subject.OU] = \"\(provider.team)\""
            guard SecCodeCopyGuestWithAttributes(nil, attributes, [], &guest) == errSecSuccess, let guest,
                SecRequirementCreateWithString(expression as CFString, [], &requirement) == errSecSuccess,
                let requirement
            else { return false }
            return SecCodeCheckValidity(guest, .noNetworkAccess, requirement) == errSecSuccess
        }

        private func tick() {
            guard allowed, AXIsProcessTrusted() else {
                model.dismissAnswer()
                if let changed = model.changedConsent { changed() } else { update() }
                return
            }
            guard let front = NSWorkspace.shared.frontmostApplication,
                let service = eligibleService(front)
            else {
                process = nil
                provider = nil
                focusChanges.stop()
                if field != nil { clear("Waiting for an enabled app") }
                if model.assistance != "Waiting for an enabled app" {
                    model.assistance = "Waiting for an enabled app"
                }
                return
            }
            if front != process || provider != service {
                clear("Checking app signature")
                focusChanges.stop()
                process = nil
                provider = nil
                guard verified(front, service) else {
                    clear("App identity unavailable")
                    return
                }
                process = front
                provider = service
                focusChanges.watch(
                    AXUIElementCreateApplication(front.processIdentifier),
                    pid: front.processIdentifier, focus: true)
                session = LiveSession(model.policy(for: service))
                if let recent = model.recent, recent.provider != service { model.dismissAnswer() }
            }
            let target = AXUIElementCreateApplication(front.processIdentifier)
            guard AXUIElementSetMessagingTimeout(target, 0.1) == .success,
                let anchor = Self.element(target, kAXFocusedWindowAttribute),
                Self.owned(anchor, by: front)
            else {
                clear("Waiting for a \(service.rawValue) window")
                return
            }
            if let window, !CFEqual(window, anchor) { clear("Window changed") }
            let focused = Self.focus(target, pid: front.processIdentifier, service: service, previous: field)
            let box: AXUIElement
            var newlyFocused = false
            if let focused {
                box = focused
                if field == nil || !CFEqual(field, box) {
                    clear("\(service.rawValue) · Ready")
                    guard model.syncProfile() else {
                        clear("Preferences unavailable")
                        return
                    }
                    newlyFocused = true
                    field = box
                    window = anchor
                    model.witnessed(.composer, in: service)
                    changes.watch(box, pid: front.processIdentifier)
                }
            } else if let field, session.waitingForClear || session.checking,
                Self.sendControlFocused(target, app: front, window: anchor),
                Self.attribute(field, kAXNumberOfCharactersAttribute) as? Int == 0
            {
                // A click on Send can move focus onto a button. Only continue
                // an already bound turn, with its known box confirmed empty.
                box = field
            } else {
                clear("Waiting for a \(service.rawValue) message box")
                return
            }
            guard sameWindow(front, target, anchor, box),
                let raw = Self.draft(box, limit: session.expectedLength),
                raw.isEmpty || (focused != nil && Self.caretAtEnd(box, raw))
            else {
                session.protect()
                model.canRetry = false
                model.assistance = "\(service.rawValue) · Skipping this draft"
                return
            }
            let policy = model.policy(for: service)
            let reader = makeReader(service, front, target, anchor, box)
            let root = AccessibleNode(element: anchor)
            let now = ProcessInfo.processInfo.systemUptime
            let event = session.sample(
                draft: raw, now: now, library: model.library, newlyFocused: newlyFocused,
                locate: {
                    guard policy.usesMessages, let list = reader.locate(in: root),
                        self.confirmDraft(raw, front, target, anchor, box, service)
                    else { return nil }
                    return list
                },
                refresh: { list in
                    guard policy.usesMessages else { return nil }
                    return reader.refresh(in: root, after: list)
                },
                read: { message, list in
                    guard policy.usesMessages, message.speaker == .user || policy.check else {
                        return .unsupported
                    }
                    return reader.read(message, in: list)
                },
                append: { original, text in
                    policy.prepare && self.confirmDraft(original, front, target, anchor, box, service)
                        && self.currentDictionary()
                        && Self.append(text, after: original, box: box, app: front)
                })
            guard let event else { return }
            guard sameWindow(front, target, anchor, box) else {
                clear("Conversation changed")
                return
            }
            let prefix = service.rawValue + " · "
            switch event {
            case .idle, .tracking, .unsupported:
                model.canRetry = false
                if model.recent != nil { model.dismissAnswer() }
                switch event {
                case .unsupported:
                    model.assistance = prefix + "Waiting for an accessible message list"
                case .tracking: model.assistance = prefix + "Matching request"
                default: model.assistance = prefix + "Ready"
                }
            case .insertionFailed:
                if Self.draft(box) == raw {
                    model.assistance = prefix + "No insertion · waiting for a sent message"
                } else {
                    model.assistance = prefix + "Review the draft"
                    model.caution?(service, "Couldn’t verify the edit. Check the draft before sending.")
                }
            case .prepared(let tracking):
                model.notePrepared(service)
                model.assistance =
                    prefix + ((policy.check && !tracking) ? "Prepared · reply check unavailable" : "Prepared")
            case .learned(let choices, let sent):
                if !sent && !confirmDraft(raw, front, target, anchor, box, service) { return }
                model.learn(choices, from: service, sent: sent)
                // Saving resets in-flight state. At a confirmed empty field
                // the very next keystroke belongs to the next turn.
                if sent && Self.draft(box) == "" { session.clear() }
                model.assistance =
                    prefix + (model.problem.isEmpty ? "Preference recognised" : "Couldn’t save")
            case .progress(let progress):
                switch progress {
                case .awaitingUser: model.assistance = prefix + "Confirming message"
                case .responding:
                    model.witnessed(.confirmed, in: service)
                    model.assistance = prefix + "Waiting for the answer"
                case .settling:
                    model.witnessed(.confirmed, in: service)
                    model.assistance = prefix + "Checking completion"
                case .stopped(let reason):
                    model.assistance = prefix + reason.rawValue
                    if reason == .unavailable { model.reportUnsupported(service) }
                    model.record(
                        prefix + reason.rawValue, "circle.dashed")
                default: break
                }
            case .result(let report):
                guard currentDictionary(), Self.draft(box) == "" else {
                    clear("Answer changed. Check cancelled.")
                    return
                }
                model.witnessed(.completed, in: service)
                model.present(report, from: service)
                model.assistance = prefix + (model.recent?.title ?? "No matching check")
                if model.automaticFollowUp, model.canRetry {
                    if model.prepareRetry(report.id) { model.assistance = prefix + "Review the follow-up" }
                    model.cardChanged?()
                }
            }
        }

        /// No retries from a detached window, earlier chat or nonempty field.
        func prepareRetry(_ id: UUID) -> Bool {
            guard allowed, let front = process, let service = provider,
                model.policy(for: service).check, let box = field, let anchor = window,
                model.recent?.provider == service, currentDictionary()
            else { return false }
            let target = AXUIElementCreateApplication(front.processIdentifier)
            guard AXUIElementSetMessagingTimeout(target, 0.1) == .success,
                confirmDraft("", front, target, anchor, box, service)
            else { return false }
            let reader = makeReader(service, front, target, anchor, box)
            return session.prepareFollowUp(
                id: id, now: ProcessInfo.processInfo.systemUptime, library: model.library,
                refresh: { list in
                    guard let feed = reader.locate(in: AccessibleNode(element: anchor)),
                        feed.container == list
                    else { return nil }
                    return feed
                },
                read: { reader.read($0, in: $1) },
                insert: { text in
                    self.confirmDraft("", front, target, anchor, box, service)
                        && Self.append(text, after: "", box: box, app: front)
                })
        }

        private func currentDictionary() -> Bool {
            guard let disk = model.store else { return false }
            guard let contents = try? disk.load() else { return false }
            return contents == model.library || (contents.count == 0 && model.library.count == 0)
        }

        private func makeReader(
            _ service: Provider, _ app: NSRunningApplication, _ target: AXUIElement,
            _ anchor: AXUIElement, _ box: AXUIElement
        ) -> MessageReader<AccessibleMessages> {
            let tree = AccessibleMessages(pid: app.processIdentifier) { [weak self] in
                guard let self, self.model.policy(for: service).usesMessages,
                    self.sameWindow(app, target, anchor, box),
                    Self.attribute(box, kAXNumberOfCharactersAttribute) as? Int == 0
                else { return false }
                return true
            }
            return MessageReader(tree, for: service)
        }

        private func sameWindow(
            _ app: NSRunningApplication, _ target: AXUIElement,
            _ anchor: AXUIElement, _ box: AXUIElement
        ) -> Bool {
            allowed && AXIsProcessTrusted() && !app.isTerminated
                && NSWorkspace.shared.frontmostApplication == app
                && Self.element(target, kAXFocusedWindowAttribute).map { CFEqual($0, anchor) } == true
                && Self.element(box, kAXWindowAttribute).map { CFEqual($0, anchor) } == true
        }

        private func confirmDraft(
            _ value: String, _ app: NSRunningApplication, _ target: AXUIElement,
            _ anchor: AXUIElement, _ box: AXUIElement, _ service: Provider
        ) -> Bool {
            sameWindow(app, target, anchor, box)
                && Self.focus(target, pid: app.processIdentifier, service: service, previous: box).map {
                    CFEqual($0, box)
                }
                    == true
                && Self.draft(box) == value && Self.caretAtEnd(box, value)
        }
        private static func element(_ item: AXUIElement, _ key: String) -> AXUIElement? {
            guard let value = attribute(item, key), CFGetTypeID(value) == AXUIElementGetTypeID() else {
                return nil
            }
            return (value as! AXUIElement)
        }
        private static func owned(_ item: AXUIElement, by app: NSRunningApplication) -> Bool {
            var owner: pid_t = 0
            return AXUIElementGetPid(item, &owner) == .success && owner == app.processIdentifier
        }

        private static func sendControlFocused(
            _ target: AXUIElement, app: NSRunningApplication, window: AXUIElement
        ) -> Bool {
            guard let control = element(target, kAXFocusedUIElementAttribute), owned(control, by: app),
                text(control, kAXRoleAttribute) == "AXButton",
                element(control, kAXWindowAttribute).map({ CFEqual($0, window) }) == true
            else { return false }
            let names = [kAXTitleAttribute, kAXDescriptionAttribute, kAXIdentifierAttribute].compactMap {
                text(control, $0)?.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            }
            return !Set(names).isDisjoint(with: [
                "send", "send prompt", "send message", "send-button", "stop generating", "stop response",
                "stop-button",
            ])
        }

        static func append(_ preview: String, after raw: String, box: AXUIElement, app: NSRunningApplication)
            -> Bool
        {
            guard preview.hasPrefix(raw), preview.count > raw.count else { return false }
            var writable: DarwinBoolean = false
            let attr = kAXSelectedTextAttribute as CFString
            // Append only to an empty selection at the very end. Never replace the
            // original value or synthesize a keystroke, paste or Send.
            guard AXUIElementIsAttributeSettable(box, attr, &writable) == .success, writable.boolValue,
                draft(box) == raw, caretAtEnd(box, raw), AXIsProcessTrusted(),
                NSWorkspace.shared.frontmostApplication == app,
                AXUIElementSetAttributeValue(box, attr, String(preview.dropFirst(raw.count)) as CFString)
                    == .success,
                text(box, kAXValueAttribute) == preview
            else { return false }
            return true
        }

        static func attribute(_ box: AXUIElement, _ key: String) -> CFTypeRef? {
            var result: CFTypeRef?
            guard AXUIElementCopyAttributeValue(box, key as CFString, &result) == .success else { return nil }
            return result
        }
        private static func text(_ box: AXUIElement, _ key: String) -> String? {
            attribute(box, key) as? String
        }

        static func focus(_ target: AXUIElement, pid: pid_t, service: Provider, previous: AXUIElement? = nil)
            -> AXUIElement?
        {
            guard let item = attribute(target, kAXFocusedUIElementAttribute),
                CFGetTypeID(item) == AXUIElementGetTypeID()
            else { return nil }
            let box = item as! AXUIElement
            var owner: pid_t = 0
            guard AXUIElementGetPid(box, &owner) == .success, owner == pid,
                AXUIElementSetMessagingTimeout(box, 0.12) == .success,
                let role = text(box, kAXRoleAttribute), role == "AXTextArea" || role == "AXTextField",
                attribute(box, kAXEnabledAttribute) as? Bool != false,
                service.accepts(
                    role: role, subrole: text(box, kAXSubroleAttribute) ?? "",
                    labels: [kAXPlaceholderValueAttribute, kAXDescriptionAttribute, kAXTitleAttribute]
                        .compactMap {
                            text(box, $0)
                        }, multiline: role == "AXTextField" && attribute(box, "AXMultiLine") as? Bool == true,
                    sameComposer: previous.map { CFEqual($0, box) } == true)
            else { return nil }
            return box
        }
        static func draft(_ box: AXUIElement, limit: Int = 600) -> String? {
            guard let length = attribute(box, kAXNumberOfCharactersAttribute) as? Int,
                (0...limit).contains(length),
                let value = text(box, kAXValueAttribute), value.utf16.count == length,
                !value.contains("\u{FFFC}")
            else { return nil }
            return value
        }
        static func caretAtEnd(_ box: AXUIElement, _ value: String) -> Bool {
            if let selections = attribute(box, kAXSelectedTextRangesAttribute) as? [Any], selections.count > 1
            {
                return false
            }
            guard let range = attribute(box, kAXSelectedTextRangeAttribute),
                CFGetTypeID(range) == AXValueGetTypeID()
            else { return false }
            var sel = CFRange()
            return AXValueGetValue(range as! AXValue, .cfRange, &sel) && sel.length == 0
                && sel.location == value.utf16.count
        }
    }
#endif
