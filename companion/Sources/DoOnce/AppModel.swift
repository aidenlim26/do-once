import AppKit
import DoOnceCore
import Observation

enum Page: String, CaseIterable, Identifiable {
    case home = "Overview"
    case check = "Check a reply"
    case dictionary = "Dictionary"
    case activity = "Activity"
    case settings = "Apps & privacy"
    var id: Self { self }
    var symbol: String {
        switch self {
        case .home: "house"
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

struct RecentAnswer: Identifiable {
    let provider: Provider
    let result: LiveResult
    var id: UUID { result.id }
    var evidence: String {
        if result.request.retry { return "Follow-up sent" }
        return result.request.prepared ? "Instruction sent" : "Reply check only"
    }
    var title: String {
        switch result.status {
        case .repaired: "Corrected copy ready"
        case .passed: "Checks passed"
        case .blocked: "Needs a closer look"
        case .unmatched: "No matching check"
        }
    }
    var symbol: String {
        switch result.status {
        case .repaired: "checkmark.seal.fill"
        case .passed: "checkmark.circle"
        case .blocked: "exclamationmark.triangle"
        case .unmatched: "circle.dashed"
        }
    }
}

/// Capability evidence for this process only, with no conversation identifiers,
/// excerpts, app paths, or timestamps that survive quit.
enum ObservationStep: String, Hashable, CaseIterable {
    case composer = "Box found"
    case inserted = "Inserted"
    case confirmed = "Matched"
    case completed = "Received"
    case verified = "Checked"
}

@Observable @MainActor final class AppModel {
    let testing: Bool
    @ObservationIgnored let store: LocalStore?
    @ObservationIgnored var statusChanged: (() -> Void)?
    @ObservationIgnored var changedConsent: (() -> Void)?
    @ObservationIgnored var dictionaryChanged: (() -> Void)?
    var page: Page = .home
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
    var learnSent = false
    var assistPrepare = false
    var checkApps = Set<Provider>()
    var automaticFollowUp = false
    var showCards = true
    var previewCorrections = false
    var startQuietly = false
    var walkthrough = false
    var diagnostic = false
    var apps = Set<Provider>()
    var assistance = "Off" {
        didSet { if oldValue != assistance { statusChanged?() } }
    }
    var trusted = false
    private(set) var recent: RecentAnswer?
    private(set) var learnedCount = 0
    private(set) var preparedCount = 0
    private(set) var checkedCount = 0
    private(set) var repairedCount = 0
    private(set) var blockedCount = 0
    private(set) var evidence = [Provider: Set<ObservationStep>]()
    private var reportedUnavailable = Set<Provider>()
    var canRetry = false
    private(set) var retryStatus = ""
    @ObservationIgnored var cardChanged: (() -> Void)?
    @ObservationIgnored var caution: ((Provider, String) -> Void)?
    @ObservationIgnored var confirmedChange: ((Provider, [Choice]) -> Void)?
    @ObservationIgnored var retryRequested: ((UUID) -> Bool)?
    @ObservationIgnored private var expiry: Task<Void, Never>?
    @ObservationIgnored var inspectBox: (() -> Void)?
    var inspecting = false
    var inspection = ""
    var liveAllowed: Bool {
        !testing && !loadFailed && !paused && !walkthrough && !diagnostic && example == nil
            && apps.contains { policy(for: $0).enabled }
    }
    func policy(for provider: Provider) -> AssistancePolicy {
        guard apps.contains(provider) else { return AssistancePolicy() }
        return AssistancePolicy(
            learnDrafts: assistLearn, learnSent: learnSent && !assistLearn, prepare: assistPrepare,
            check: checkApps.contains(provider))
    }
    // The new background product always requires a confirmed send. An
    // existing installation's old draft/clipboard toggles aren't consent.
    func automaticPolicy(_ selected: Set<Provider>, followUp: Bool) {
        apps = selected
        checkApps = selected
        assistLearn = false
        learnSent = !selected.isEmpty
        assistPrepare = learnSent
        automaticFollowUp = learnSent && followUp
        showCards = true
        previewCorrections = true
        quickEnabled = false
    }
    // Resets any outstanding editing and undo state in the native controls.
    var editorID = UUID()
    var displayedCorrections: [Choice] { Language.corrections(draft.prompt) }
    var canUse: Bool { !paused && !walkthrough && !diagnostic && (!loadFailed || example != nil) }
    var ready: Bool { !checking && canUse && review.result.allowed }
    var prepared: String { review.intent.prepared }

    init(store: LocalStore?, testing: Bool) {
        self.store = store
        self.testing = testing
        if !testing {
            let prefs = UserDefaults.standard
            paused = prefs.bool(forKey: "isPaused")
            quickEnabled = prefs.bool(forKey: "quickKey")
            startQuietly = prefs.bool(forKey: "startQuietly")
            #if !OFFLINE_ONLY
                apps = Set(
                    (prefs.stringArray(forKey: "selectedApps") ?? []).compactMap(Provider.init(rawValue:)))
                assistLearn = prefs.bool(forKey: "learnInComposer")
                assistPrepare = prefs.bool(forKey: "prepareInComposer")
                learnSent = prefs.bool(forKey: "learnConfirmed")
                checkApps = Set(
                    (prefs.stringArray(forKey: "checkApps") ?? []).compactMap(Provider.init(rawValue:))
                ).intersection(apps)
                automaticFollowUp = prefs.bool(forKey: "prepareOneFollowUp")
                showCards = !prefs.bool(forKey: "hideCards")
                previewCorrections = prefs.bool(forKey: "previewCorrections")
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
        evidence = [:]
        reportedUnavailable = []
        learnedCount = 0
        preparedCount = 0
        checkedCount = 0
        repairedCount = 0
        blockedCount = 0
        status = ""
    }
    func reload() {
        dismissAnswer()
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

    /// The browser bridge can change the same file between conversations.
    /// Never merge versions or keep a correction from a different revision.
    func syncProfile() -> Bool {
        guard let store else { return testing }
        do {
            let saved = try store.load()
            if saved == library || (saved.count == 0 && library.count == 0) { return true }
            library = saved
            undoLibrary = nil
            dismissAnswer()
            problem = ""
            refresh()
            return true
        } catch {
            problem = "Couldn’t refresh the local preferences."
            return false
        }
    }

    func configureShortcut(_ enabled: Bool) {
        quickEnabled = enabled
        if !testing { UserDefaults.standard.set(enabled, forKey: "quickKey") }
        shortcutChanged?()
    }

    func quietLaunch(_ enabled: Bool) {
        startQuietly = enabled
        if !testing { UserDefaults.standard.set(enabled, forKey: "startQuietly") }
    }

    func off() {
        apps.removeAll()
        checkApps.removeAll()
        assistLearn = false
        learnSent = false
        assistPrepare = false
        automaticFollowUp = false
        previewCorrections = false
        consentChanged()
    }

    func notePrepared(_ provider: Provider) {
        witnessed(.inserted, in: provider)
        preparedCount += 1
        record("\(provider.rawValue) · Added visible instructions. You control Send.", "pencil")
    }

    func witnessed(_ step: ObservationStep, in provider: Provider) {
        if evidence[provider]?.contains(step) != true {
            evidence[provider, default: []].insert(step)
        }
    }

    func reportUnsupported(_ provider: Provider) {
        guard reportedUnavailable.insert(provider).inserted else { return }
        caution?(provider, "This chat didn’t expose a readable message. No check or save was confirmed.")
        record(
            "\(provider.rawValue) · Couldn’t confirm a message list. Checking is unavailable.",
            "circle.dashed")
    }

    func learn(_ choices: [Choice], from provider: Provider, sent: Bool) {
        let permissions = policy(for: provider)
        guard canUse, example == nil, sent ? permissions.learnSent : permissions.learnDrafts else { return }
        let prior = library
        if sent { witnessed(.confirmed, in: provider) }
        var candidate = prior
        let changed = candidate.learnConfirmed(choices)
        guard !changed.isEmpty, save(candidate, message: "Saved on this Mac.") else { return }
        if library != prior {
            learnedCount += 1
            if sent { confirmedChange?(provider, changed) }
            record(
                "\(provider.rawValue) · Saved from a " + (sent ? "confirmed message." : "paused draft."),
                "book.closed")
        }
    }

    func dismissAnswer() {
        expiry?.cancel()
        expiry = nil
        recent = nil
        canRetry = false
        retryStatus = ""
        cardChanged?()
        statusChanged?()
    }

    func present(_ result: LiveResult, from provider: Provider) {
        dismissAnswer()
        guard canUse, example == nil, policy(for: provider).check,
            result.request.revision == library.revision, result.status != .unmatched
        else { return }
        let answer = RecentAnswer(provider: provider, result: result)
        recent = answer
        canRetry = result.followUp != nil
        if result.review.result.allowed {
            checkedCount += 1
            witnessed(.verified, in: provider)
        }
        if result.status == .repaired { repairedCount += 1 }
        if result.status == .blocked { blockedCount += 1 }
        let path =
            result.request.retry
            ? "Follow-up" : (result.request.prepared ? "Prepared" : "Checked after sending")
        let checks = result.review.result.checks
        record(
            "\(provider.rawValue) · \(path) · \(answer.title)"
                + (checks.isEmpty ? "" : " · " + checks.joined(separator: " · ")),
            answer.symbol)
        statusChanged?()
        expiry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(LiveResult.lifetime))
            guard !Task.isCancelled, self?.recent?.id == answer.id else { return }
            self?.dismissAnswer()
        }
        cardChanged?()
    }

    private func currentAnswer(_ id: UUID) -> RecentAnswer? {
        guard canUse, example == nil, let recent, recent.id == id, policy(for: recent.provider).check,
            recent.result.request.revision == library.revision,
            ProcessInfo.processInfo.systemUptime - recent.result.finished < LiveResult.lifetime
        else { return nil }
        return recent
    }

    @discardableResult
    func copyRecent(_ id: UUID, writer: (String) -> Bool) -> Bool {
        guard let answer = currentAnswer(id) else { return false }
        do {
            let text = try answer.result.checkedCopy(
                using: library, store: store, now: ProcessInfo.processInfo.systemUptime)
            guard writer(text) else {
                problem = "Couldn’t copy. Try again."
                return false
            }
            record("Copied the checked \(answer.provider.rawValue) reply.", "doc.on.doc")
            return true
        } catch {
            problem = "The checked copy is no longer available. Review the reply again."
            return false
        }
    }

    /// The user explicitly brings the temporary result into the editor.
    @discardableResult
    func reviewRecent(_ id: UUID) -> Bool {
        guard let answer = currentAnswer(id) else { return false }
        guard draft == Draft() || quickReplaceable else {
            page = .check
            problem = "Finish or clear your open text first. The new reply is still in Overview."
            return false
        }
        let next = answer.result.draft
        dismissAnswer()
        page = .check
        editorID = UUID()
        draft = next
        computeNow()
        return true
    }

    @discardableResult
    func prepareRetry(_ id: UUID) -> Bool {
        guard let answer = currentAnswer(id), canRetry, answer.result.followUp != nil else { return false }
        canRetry = false
        if retryRequested?(id) == true {
            retryStatus = "Follow-up ready. Review it in your chat."
            record(
                "Prepared one follow-up in \(answer.provider.rawValue). Review it before sending.", "pencil")
            return true
        }
        retryStatus = "Check your message box before sending."
        record(
            "Couldn’t verify the original chat and an empty box. Check the draft manually.",
            "exclamationmark.circle")
        return false
    }

    func clearDraft() {
        pending?.cancel()
        draft = Draft()
        editorID = UUID()
        status = ""
        if !loadFailed { problem = "" }
    }
    func clearWindow() {
        if walkthrough { setWalkthrough(false) }
        if diagnostic { setDiagnostic(false) }
        if inspecting { changedConsent?() }
        clearDraft()
        dismissAnswer()
        endExample()
        undoLibrary = nil
    }
    func setWalkthrough(_ value: Bool) {
        guard walkthrough != value else { return }
        walkthrough = value
        if value { dismissAnswer() }
        changedConsent?()
        shortcutChanged?()
        statusChanged?()
    }
    func setDiagnostic(_ value: Bool) {
        guard diagnostic != value else { return }
        diagnostic = value
        if value { dismissAnswer() }
        changedConsent?()
        statusChanged?()
    }
    func togglePause() {
        paused.toggle()
        if !testing { UserDefaults.standard.set(paused, forKey: "isPaused") }
        if paused { clearWindow() }
        consentChanged()
        record(
            paused ? "Paused. Cleared open text." : "Resumed on this Mac.",
            paused ? "pause.circle" : "play.circle"
        )
    }
    func consentChanged() {
        dismissAnswer()
        checkApps.formIntersection(apps)
        if checkApps.isEmpty { automaticFollowUp = false }
        if checkApps.isEmpty || !showCards { previewCorrections = false }
        #if !OFFLINE_ONLY
            if !testing {
                let prefs = UserDefaults.standard
                prefs.set(apps.map(\.rawValue).sorted(), forKey: "selectedApps")
                prefs.set(assistLearn, forKey: "learnInComposer")
                prefs.set(assistPrepare, forKey: "prepareInComposer")
                prefs.set(learnSent, forKey: "learnConfirmed")
                prefs.set(checkApps.map(\.rawValue).sorted(), forKey: "checkApps")
                prefs.set(automaticFollowUp, forKey: "prepareOneFollowUp")
                prefs.set(!showCards, forKey: "hideCards")
                prefs.set(previewCorrections, forKey: "previewCorrections")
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
        dismissAnswer()
        page = .check
        var data = Library()
        var input = Draft()
        switch which {
        case .marks:
            data.set(.scoreFirst)
            input.prompt = "Mark this."
            input.reply =
                "Q1 4/5\nQ2 2.5/4\nQ3 6/8\nQ4 3/3\nFeedback: Review Q2 and Q3.\nTotal: 17.5/20 (87.5%)"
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
                dismissAnswer()
                dictionaryChanged?()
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
            problem =
                "Use two different terms of 2–40 characters, each with up to three words and no numbers."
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
        if acceptsSelection(value), draft == Draft(), let answer = recent, answer.result.review.result.allowed
        {
            guard reviewRecent(answer.id) else { return false }
        }
        guard acceptsSelection(value), !draft.reply.isEmpty, !checking else { return false }
        page = .check
        let snapshot = review.result
        let marking = review.intent.family == .marking
        draft.startEditing(snapshot)
        // Select All in a document commonly includes a trailing newline. The
        // score renderer has no outer blank lines. Keep every internal row.
        draft.edit =
            marking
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
                    dismissAnswer()
                    dictionaryChanged?()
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
