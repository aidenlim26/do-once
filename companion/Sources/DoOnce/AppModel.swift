import AppKit
import DoOnceCore
import Observation

enum Page: String, CaseIterable, Identifiable {
    case check = "Check a reply"
    case dictionary = "Dictionary"
    case activity = "Activity"
    case settings = "Apps & privacy"
    var id: Self { self }
    var symbol: String {
        switch self {
        case .check: "checkmark.bubble"
        case .dictionary: "book.closed"
        case .activity: "clock"
        case .settings: "hand.raised"
        }
    }
}

enum Example: String, CaseIterable, Identifiable {
    case marks = "Score placement"
    case definition = "Conversion rate"
    case word = "Learn an edit"
    var id: Self { self }
    var help: String {
        switch self {
        case .marks: "The four rows add up to 15.5. Switch the order to move the corrected total."
        case .definition: "Keep the reply unchanged. Switch the definition and compare the two answers."
        case .word:
            "Join the words “Do Once” in the edit box, then choose Save term & copy. Try a new reply with the same phrase."
        }
    }
}

struct Event: Identifiable {
    let id = UUID()
    let date = Date()
    let icon: String
    let message: String
}

@Observable @MainActor final class AppModel {
    let testing: Bool
    @ObservationIgnored let store: LocalStore?
    @ObservationIgnored var statusChanged: (() -> Void)?
    @ObservationIgnored var changedConsent: (() -> Void)?
    var page: Page = .check
    private(set) var library = Library()
    private(set) var undoLibrary: Library?
    private(set) var events = [Event]()
    private(set) var loadFailed = false
    private(set) var example: Example?
    private var sample: Library?
    var current: Library { sample ?? library }
    var quickReplaceable = false
    var quickEnabled = false
    @ObservationIgnored var shortcutChanged: (() -> Void)?
    var draft = Draft() {
        didSet {
            quickReplaceable = false
            refresh()
        }
    }
    private(set) var review = Draft().review(using: Library())
    private(set) var checking = false
    @ObservationIgnored private var pending: Task<Void, Never>?
    var status = ""
    var problem = ""
    var memoryOnly: Bool { testing || sample != nil || store == nil }
    var paused = false
    var assistLearn = false
    var assistPrepare = false
    var apps = Set<Provider>()
    var assistance = "Off"
    var trusted = false
    @ObservationIgnored var inspectBox: (() -> Void)?
    var inspecting = false
    var inspection = ""
    var liveAllowed: Bool {
        !testing && !loadFailed && !paused && example == nil && !apps.isEmpty && (assistLearn || assistPrepare)
    }
    // Resets any outstanding editing and undo state in the native controls.
    var editorID = UUID()
    var displayedCorrections: [Choice] { Language.corrections(draft.prompt) }
    var canUse: Bool { !paused && (!loadFailed || example != nil) }
    var ready: Bool { !checking && canUse && review.result.allowed }
    var prepared: String { review.intent.prepared }

    init(store: LocalStore?, testing: Bool) {
        self.store = store
        self.testing = testing
        if !testing {
            let prefs = UserDefaults.standard
            paused = prefs.bool(forKey: "isPaused")
            quickEnabled = prefs.bool(forKey: "quickKey")
            #if !OFFLINE_ONLY
                apps = Set((prefs.stringArray(forKey: "selectedApps") ?? []).compactMap(Provider.init(rawValue:)))
                assistLearn = prefs.bool(forKey: "learnInComposer")
                assistPrepare = prefs.bool(forKey: "prepareInComposer")
            #endif
        }
        reload()
    }

    func record(_ message: String, _ icon: String = "checkmark.circle") {
        events.insert(Event(icon: icon, message: message), at: 0)
        if events.count > 24 { events.removeLast() }
        status = message
    }
    func clearEvents() {
        events = []
        status = ""
    }
    func reload() {
        do {
            if let store { library = try store.load() }
            loadFailed = false
            undoLibrary = nil
            problem = ""
        } catch {
            loadFailed = true
            problem = "Could not open the dictionary. \(error.localizedDescription)"
        }
        refresh()
        changedConsent?()
    }

    func configureShortcut(_ enabled: Bool) {
        quickEnabled = enabled
        if !testing { UserDefaults.standard.set(enabled, forKey: "quickKey") }
        shortcutChanged?()
    }

    func clearDraft() {
        pending?.cancel()
        draft = Draft()
        editorID = UUID()
        status = ""
        if !loadFailed { problem = "" }
    }
    func clearWindow() {
        if inspecting { changedConsent?() }
        clearDraft()
        endExample()
        undoLibrary = nil
    }
    func togglePause() {
        paused.toggle()
        if !testing { UserDefaults.standard.set(paused, forKey: "isPaused") }
        if paused { clearWindow() }
        consentChanged()
        record(
            paused ? "Paused. Cleared open text." : "Resumed on this Mac.", paused ? "pause.circle" : "play.circle"
        )
    }
    func consentChanged() {
        #if !OFFLINE_ONLY
            if !testing {
                let prefs = UserDefaults.standard
                prefs.set(apps.map(\.rawValue).sorted(), forKey: "selectedApps")
                prefs.set(assistLearn, forKey: "learnInComposer")
                prefs.set(assistPrepare, forKey: "prepareInComposer")
            }
        #endif
        shortcutChanged?()
        statusChanged?()
        changedConsent?()
    }

    func refresh() {
        pending?.cancel()
        if !loadFailed { problem = "" }
        status = ""
        let input = draft
        let book = current
        if input.prompt.isEmpty && input.reply.isEmpty && !input.editing {
            checking = false
            review = input.review(using: book)
            return
        }
        checking = true
        // Only the latest preview can become transferable. Never block typing on parsing.
        pending = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(135))
            guard !Task.isCancelled else { return }
            let checked = await Task.detached(priority: .userInitiated) { input.review(using: book) }.value
            guard !Task.isCancelled, let self else { return }
            self.review = checked
            self.checking = false
        }
    }

    func computeNow() {
        pending?.cancel()
        review = draft.review(using: current)
        checking = false
    }

    func beginExample(_ which: Example) {
        guard !paused else { return }
        page = .check
        var data = Library()
        var input = Draft()
        switch which {
        case .marks:
            data.set(.scoreFirst)
            input.prompt = "Mark this."
            input.reply = "Q1 4/5\nQ2 2.5/4\nQ3 6/8\nQ4 3/3\nFeedback: Review Q2 and Q3.\nTotal: 17.5/20 (87.5%)"
        case .definition:
            data.set(.visits)
            input.prompt = "Calculate conversion for 73 sign-ups, 431 unique visitors and 629 total visits."
            input.reply = "16.9%"
        case .word:
            input.reply = "Try Do Once today."
            input.startEditing(input.review(using: data).result)
        }
        sample = data
        example = which
        draft = input
        editorID = UUID()
        computeNow()
        changedConsent?()
    }
    func flipExample() {
        guard var data = sample else { return }
        switch example {
        case .definition: data.set(data.entries.first?.choice == .visits ? .visitors : .visits)
        case .marks: data.set(data.entries.first?.choice == .scoreFirst ? .scoreLast : .scoreFirst)
        case .word:
            var newInput = Draft()
            newInput.reply = "Please introduce Do Once tomorrow."
            draft = newInput
        case nil: return
        }
        sample = data
        computeNow()
    }
    func endExample() {
        guard example != nil else { return }
        sample = nil
        example = nil
        clearDraft()
        changedConsent?()
    }

    @discardableResult func save(_ next: Library, message: String, undo: Bool = true) -> Bool {
        guard !loadFailed && !paused && example == nil else { return false }
        do {
            let old = library
            if old != next {
                library = try store?.save(next, replacing: old) ?? next
                undoLibrary = undo ? old : nil
                refresh()
            }
            record(message, "book.closed")
            return true
        } catch {
            problem = error.localizedDescription
            return false
        }
    }

    func set(_ choices: [Choice], origin: Origin, from provider: Provider? = nil) {
        guard !choices.isEmpty else { return }
        var next = library
        for choice in choices { next.set(choice, origin: origin) }
        let prefix = provider.map { $0.rawValue + " · " } ?? ""
        let label = choices.map(\.label).joined(separator: ", ")
        if save(next, message: prefix + "Saved " + label + ".") && provider == nil && origin == .instruction {
            draft.prompt = ""
            status = "Saved " + label + " on this Mac."
        }
    }
    func addTerm(_ original: String, _ replacement: String) -> Bool {
        guard let term = Term(original, replacement) else {
            problem = "Use two different terms of 2–40 characters, each with up to three words and no numbers."
            return false
        }
        var next = library
        do { try next.add(term) } catch {
            problem = error.localizedDescription
            return false
        }
        return save(next, message: "Saved a dictionary term.")
    }
    func undo() {
        guard let undoLibrary else { return }
        save(undoLibrary, message: "Undid the last dictionary change.", undo: false)
    }
    func forgetAll() {
        if save(Library(), message: "Cleared dictionary.", undo: false) {
            clearWindow()
            clearEvents()
            status = "Dictionary cleared on this Mac."
        }
    }

    /// Neither the Services input nor the model response is ever parsed as a command.
    func receive(_ value: String) -> Bool {
        guard acceptsSelection(value), draft.reply.isEmpty else { return false }
        page = .check
        draft.reply = value
        computeNow()
        record("Received a selected reply.", "text.cursor")
        return true
    }

    /// A service call is never an approval to remember anything. The request
    /// appears in the ordinary editor, where the user can review it first.
    func receiveRequest(_ value: String) -> Bool {
        guard acceptsSelection(value), draft.prompt.isEmpty else { return false }
        page = .check
        draft.prompt = value
        computeNow()
        record("Received a request for review. Nothing saved.", "text.bubble")
        return true
    }

    /// The app gets just the selection the user sent. No output or rule is
    /// returned via Services, including when there is no recognisable edit.
    func receiveEdit(_ value: String) -> Bool {
        guard acceptsSelection(value), !draft.reply.isEmpty, !checking else { return false }
        page = .check
        let snapshot = review.result
        let marking = review.intent.family == .marking
        draft.startEditing(snapshot)
        // Select All in a document commonly includes a trailing newline. The
        // score renderer has no outer blank lines. Keep every internal row.
        draft.edit = marking
            ? value.replacingOccurrences(of: "\r\n", with: "\n").trimmingCharacters(in: .newlines)
            : value
        computeNow()
        if review.suggestion != nil {
            record("Compared your selection. Review the change before saving.", "pencil")
        } else {
            record("No single preference detected. Nothing saved.", "pencil")
        }
        return true
    }

    private func acceptsSelection(_ value: String) -> Bool {
        canUse && example == nil && !draft.editing && value.utf8.count <= Engine.maxBytes
            && !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    func deliver(remember: Bool, writer: (String) -> Bool) {
        guard ready else { return }
        let planned = review
        let prior = current
        do {
            let action = try planned.transfer(
                draft, library: prior, store: example == nil ? store : nil, remember: remember)
            let learned = prior != action.library
            if learned {
                if example == nil {
                    undoLibrary = prior
                    library = action.library
                } else {
                    sample = action.library
                }
                refresh()
            }
            guard writer(action.text) else {
                problem = learned ? "Preference saved. Clipboard unavailable." : "Clipboard unavailable."
                return
            }
            if draft.editing && learned {
                // Keep the provider's original intact. A one-off must stay
                // visible even when its saved default would reverse it.
                var replay = draft
                replay.stopEditing()
                let reapplied = replay.review(using: current).result
                if reapplied.allowed && reapplied.text == action.text { draft = replay }
                computeNow()
            }
            let prefix = example == nil ? "" : "Demo · "
            let message =
                learned
                ? "Learned the edit and copied."
                : (draft.editing ? "Copied once. Dictionary unchanged." : "Copied checked text.")
            record(
                prefix + message + " " + planned.result.checks.joined(separator: " · "), "doc.on.doc")
        } catch { problem = error.localizedDescription }
    }

    func copyPrompt(writer: (String) -> Bool) {
        guard !checking, canUse, prepared != draft.prompt else { return }
        do {
            if example == nil, let store {
                let currentDisk = try store.load()
                guard currentDisk == library || (currentDisk.count == 0 && library.count == 0) else {
                    throw LocalError.stale
                }
            }
            guard writer(prepared) else {
                problem = "Clipboard unavailable."
                return
            }
            record("Copied the prepared prompt.", "doc.on.doc")
        } catch { problem = error.localizedDescription }
    }
}
