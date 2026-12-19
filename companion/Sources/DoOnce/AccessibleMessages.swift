#if !OFFLINE_ONLY
    import AppKit
    import ApplicationServices
    import DoOnceCore

    /// Equality uses the provider's element identity, never a label or a hash of
    /// message text. Handles are kept only while a turn is in flight.
    struct AccessibleNode: Hashable {
        let element: AXUIElement
        static func == (lhs: Self, rhs: Self) -> Bool { CFEqual(lhs.element, rhs.element) }
        func hash(into hasher: inout Hasher) { hasher.combine(CFHash(element)) }
    }

    /// Created per sample and confined to the main run loop. No AXValue in the
    /// structural cache. Only the confirmed new text leaves can request it.
    final class AccessibleMessages: MessageTree {
        typealias Node = AccessibleNode
        private let pid: pid_t
        private let allowed: () -> Bool
        private let deadline: Double
        private var info = [Node: [String: Any]]()
        private var denied = false
        private static let metadata: [String] = [
            kAXRoleAttribute, kAXSubroleAttribute, kAXIdentifierAttribute, kAXRoleDescriptionAttribute,
            "AXDOMIdentifier", "AXDOMClassList", kAXElementBusyAttribute, kAXEnabledAttribute,
        ]

        init(pid: pid_t, allowed: @escaping () -> Bool) {
            self.pid = pid
            self.allowed = allowed
            deadline = ProcessInfo.processInfo.systemUptime + 0.25
        }

        private func access(_ node: Node) -> Bool {
            var owner: pid_t = 0
            guard !denied, ProcessInfo.processInfo.systemUptime < deadline,
                AXUIElementGetPid(node.element, &owner) == .success, owner == pid,
                AXUIElementSetMessagingTimeout(node.element, 0.08) == .success
            else {
                denied = true
                return false
            }
            return true
        }

        private func data(_ node: Node) -> [String: Any] {
            if let prior = info[node] { return prior }
            guard access(node) else { return [:] }
            var values: CFArray?
            guard
                AXUIElementCopyMultipleAttributeValues(node.element, Self.metadata as CFArray, [], &values)
                    == .success,
                let array = values as? [Any], array.count == Self.metadata.count
            else {
                denied = true
                return [:]
            }
            let attributes = Dictionary(uniqueKeysWithValues: zip(Self.metadata, array))
            info[node] = attributes
            return attributes
        }
        private func string(_ node: Node, _ key: String) -> String? {
            var raw: CFTypeRef?
            guard access(node), AXUIElementCopyAttributeValue(node.element, key as CFString, &raw) == .success
            else { return nil }
            return raw as? String
        }
        func role(_ node: Node) -> String? { data(node)[kAXRoleAttribute] as? String }
        func markers(_ node: Node) -> [String] {
            let data = data(node)
            var labels = [String]()
            // Discovery only needs roles for buttons elsewhere in the window.
            // Read control labels lazily, within the newly matched turn only.
            if data[kAXRoleAttribute] as? String == "AXButton" {
                guard data[kAXEnabledAttribute] as? Bool != false, allowed() else { return [] }
                for key in [kAXTitleAttribute, kAXDescriptionAttribute] {
                    if let value = string(node, key), value.utf8.count <= 90 { labels.append(value) }
                }
            }
            let names = [
                kAXIdentifierAttribute, "AXDOMIdentifier", kAXSubroleAttribute, kAXRoleDescriptionAttribute,
            ]
            return names.compactMap { data[$0] as? String } + labels
                + (data["AXDOMClassList"] as? [String] ?? [])
        }
        func busy(_ node: Node) -> Bool { data(node)[kAXElementBusyAttribute] as? Bool ?? false }
        func children(_ node: Node, limit: Int, tail: Bool) -> [Node]? {
            let key = kAXChildrenAttribute as CFString
            var count = 0
            guard access(node), AXUIElementGetAttributeValueCount(node.element, key, &count) == .success,
                count >= 0, tail || count <= limit
            else { return nil }
            if count == 0 { return [] }
            var items: CFArray?
            let size = min(limit, count)
            guard AXUIElementCopyAttributeValues(node.element, key, count - size, size, &items) == .success,
                let nodes = items as? [AXUIElement], nodes.count == size
            else { return nil }
            return nodes.map { Node(element: $0) }
        }
        func plainText(_ node: Node) -> String? {
            guard role(node) == "AXStaticText", allowed(), let value = string(node, kAXValueAttribute),
                value.utf8.count <= Engine.maxBytes
            else { return nil }
            return value
        }
    }

    /// Watch the signed app's focus, then only that composer's value. The
    /// notification carries no text and never bypasses foreground validation.
    @MainActor final class ComposerChanges {
        private var observer: AXObserver?
        private var box: AXUIElement?
        private var event = kAXValueChangedNotification as CFString
        var changed: (() -> Void)?

        func watch(_ field: AXUIElement, pid: pid_t, focus: Bool = false) {
            stop()
            event = (focus ? kAXFocusedUIElementChangedNotification : kAXValueChangedNotification) as CFString
            var candidate: AXObserver?
            let callback: AXObserverCallback = { _, _, _, context in
                guard let context else { return }
                MainActor.assumeIsolated {
                    let watcher = Unmanaged<ComposerChanges>.fromOpaque(context).takeUnretainedValue()
                    watcher.changed?()
                }
            }
            guard AXObserverCreate(pid, callback, &candidate) == .success, let candidate,
                AXObserverAddNotification(
                    candidate, field, event,
                    Unmanaged.passUnretained(self).toOpaque()) == .success
            else { return }
            observer = candidate
            box = field
            CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(candidate), .commonModes)
        }

        func stop() {
            if let observer, let box {
                AXObserverRemoveNotification(observer, box, event)
                CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
            }
            observer = nil
            box = nil
        }
    }
#endif
