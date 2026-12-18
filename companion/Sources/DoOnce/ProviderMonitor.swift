#if !OFFLINE_ONLY
    import AppKit
    import ApplicationServices
    import DoOnceCore
    import Security

    /// The only cross-application code in the optional companion. No keyboard or
    /// pasteboard polling. No traversal of windows, conversations, replies or buttons.
    @MainActor final class ProviderMonitor {
        private let model: AppModel
        private var job: Task<Void, Never>?
        private var session = Assist()
        private var field: AXUIElement?
        private var process: NSRunningApplication?
        private var provider: Provider?

        init(model: AppModel) { self.model = model }
        private func clear(_ status: String) {
            if field != nil {
                session.reset()
                field = nil
            }
            model.assistance = status
        }

        func update() {
            if model.inspecting {
                model.inspecting = false
                model.inspection = "Inspection cancelled."
            }
            job?.cancel()
            job = nil
            process = nil
            provider = nil
            clear("Off")
            model.trusted = AXIsProcessTrusted()
            guard model.liveAllowed else { return }
            guard model.trusted else {
                model.assistance = "Needs Accessibility permission"
                return
            }
            job = Task { [weak self] in
                while !Task.isCancelled {
                    self?.tick()
                    try? await Task.sleep(for: .milliseconds(400))
                }
            }
        }

        /// The compatibility check never reads AXValue, changes the draft or sends a message.
        /// Expose only the presence of an empty, identified composer and its capabilities.
        func inspect() {
            update()
            guard !model.paused, !model.testing, model.example == nil, !model.apps.isEmpty, model.trusted else {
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
                AXUIElementIsAttributeSettable(box, kAXSelectedTextAttribute as CFString, &writable) == .success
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
                let running = ids.flatMap { NSRunningApplication.runningApplications(withBundleIdentifier: $0) }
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
            guard model.liveAllowed, AXIsProcessTrusted() else {
                update()
                return
            }
            guard let front = NSWorkspace.shared.frontmostApplication,
                let id = front.bundleIdentifier,
                let service = model.apps.first(where: { $0.identifiers.contains(id) })
            else {
                process = nil
                provider = nil
                clear("Waiting for an enabled app")
                return
            }
            if front != process || provider != service {
                clear("Checking app signature")
                guard Self.signatureMatches(front, service) else {
                    clear("App identity unavailable")
                    return
                }
                process = front
                provider = service
            }
            let target = AXUIElementCreateApplication(front.processIdentifier)
            guard AXUIElementSetMessagingTimeout(target, 0.12) == .success,
                let box = Self.focus(target, pid: front.processIdentifier, service: service)
            else {
                clear("No supported \(service.rawValue) message box")
                return
            }
            if field == nil || !CFEqual(field, box) {
                session.reset()
                field = box
            }
            guard let raw = Self.draft(box) else {
                clear("Waiting for a short plain-text draft")
                return
            }
            let label = service.rawValue + " · message box"
            if !model.assistance.hasPrefix(service.rawValue) { model.assistance = label }
            guard
                let action = session.sample(
                    raw, time: ProcessInfo.processInfo.systemUptime, library: model.library,
                    learn: model.assistLearn, prepare: model.assistPrepare)
            else { return }
            guard model.liveAllowed, NSWorkspace.shared.frontmostApplication == front, !front.isTerminated,
                let same = Self.focus(target, pid: front.processIdentifier, service: service), CFEqual(box, same),
                Self.draft(same) == raw
            else {
                clear("Draft changed. Skipped.")
                return
            }

            switch action {
            case .learn(let choices):
                model.set(choices, origin: .instruction, from: service)
                model.assistance =
                    service.rawValue + (model.problem.isEmpty ? " · preference recognised" : " · save failed")
            case .prepare(let preview):
                guard Self.append(preview, after: raw, box: same, app: front) else {
                    model.assistance = service.rawValue + " · check draft manually"
                    model.record(
                        "Could not verify \(service.rawValue) draft. Inspect it before sending.",
                        "exclamationmark.circle")
                    return
                }
                model.assistance = service.rawValue + " · prepared"
                model.record("Prepared \(service.rawValue) draft. You control Send.", "pencil")
            }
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
        private static func text(_ box: AXUIElement, _ key: String) -> String? { attribute(box, key) as? String }

        static func focus(_ target: AXUIElement, pid: pid_t, service: Provider) -> AXUIElement? {
            guard let item = attribute(target, kAXFocusedUIElementAttribute),
                CFGetTypeID(item) == AXUIElementGetTypeID()
            else { return nil }
            let box = item as! AXUIElement
            var owner: pid_t = 0
            guard AXUIElementGetPid(box, &owner) == .success, owner == pid,
                AXUIElementSetMessagingTimeout(box, 0.12) == .success,
                let role = text(box, kAXRoleAttribute), role == "AXTextArea",
                service.accepts(
                    role: role, subrole: text(box, kAXSubroleAttribute) ?? "",
                    labels: [kAXPlaceholderValueAttribute, kAXDescriptionAttribute, kAXTitleAttribute].compactMap {
                        text(box, $0)
                    })
            else { return nil }
            return box
        }
        static func draft(_ box: AXUIElement) -> String? {
            guard let length = attribute(box, kAXNumberOfCharactersAttribute) as? Int, (0...600).contains(length),
                let value = text(box, kAXValueAttribute), value.utf16.count == length,
                !value.contains("\u{FFFC}")
            else { return nil }
            return value
        }
        static func caretAtEnd(_ box: AXUIElement, _ value: String) -> Bool {
            guard let range = attribute(box, kAXSelectedTextRangeAttribute),
                CFGetTypeID(range) == AXValueGetTypeID()
            else { return false }
            var sel = CFRange()
            return AXValueGetValue(range as! AXValue, .cfRange, &sel) && sel.length == 0
                && sel.location == value.utf16.count
        }
    }
#endif
