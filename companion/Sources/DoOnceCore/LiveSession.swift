import Foundation

public struct AssistancePolicy: Sendable, Equatable {
    public var learnDrafts: Bool
    public var learnSent: Bool
    public var prepare: Bool
    public var check: Bool
    public init(
        learnDrafts: Bool = false, learnSent: Bool = false, prepare: Bool = false, check: Bool = false
    ) {
        self.learnDrafts = learnDrafts
        self.learnSent = learnSent
        self.prepare = prepare
        self.check = check
    }
    public var enabled: Bool { learnDrafts || learnSent || prepare || check }
    public var usesMessages: Bool { learnSent || check }
}

public struct LiveResult: Sendable, Equatable, Identifiable {
    public let id = UUID()
    public let request: TurnRequest
    public let draft: Draft
    public let review: Review
    public let followUp: TurnRequest?
    public let finished: Double
    public var status: CheckedReply.Status { review.result.status }

    init(request: TurnRequest, draft: Draft, library: Library, finished: Double) {
        self.request = request
        self.draft = draft
        review = draft.review(using: library)
        followUp = request.followUp(for: review)
        self.finished = finished
    }

    public func checkedCopy(using library: Library, store: LocalStore?, now: Double) throws -> String {
        guard now >= finished, now - finished < Self.lifetime, library.revision == request.revision else {
            throw LocalError.stale
        }
        return try review.transfer(draft, library: library, store: store, remember: false).text
    }
    public static let lifetime: Double = 120
}

public enum LiveEvent: Sendable, Equatable {
    case idle, tracking
    case prepared(tracking: Bool)
    case unsupported, insertionFailed
    case learned([Choice], sent: Bool)
    case progress(TurnProgress)
    case result(LiveResult)
}

/// Shared by the on-device reader and the interactive demonstration. Each
/// session is scoped to one signed app, window, composer and consent snapshot.
public struct LiveSession<Node: Equatable> {
    public let policy: AssistancePolicy
    private var assist = Assist()
    private var previous = ""
    private var lastSeen: Double?
    private var baseline: Transcript<Node>?
    private var unbound: TurnRequest?
    private var attempts = 0
    private var nextAttempt = 0.0
    private var inheritedDraft = false
    private var writeUnavailable = false
    private var armed: TurnRequest?
    private var waiting: Conversation<Node>?
    private var retry: (result: LiveResult, feed: Transcript<Node>)?
    private var suppressed = false
    public var waitingForClear: Bool { armed != nil }
    public var checking: Bool { waiting != nil }
    public var mayRetry: Bool { retry != nil }
    public var expectedLength: Int {
        max(600, (armed ?? unbound)?.echo.utf16.count ?? 0)
    }
    public init(_ policy: AssistancePolicy) { self.policy = policy }

    public mutating func clear() { self = LiveSession(policy) }

    /// Called with no text when a selection, composing range or oversize draft
    /// makes the field unsafe. Never resume insertion in a partially edited draft.
    public mutating func protect() {
        clear()
        suppressed = true
    }

    public mutating func sample(
        draft: String, now: Double, library: Library, newlyFocused: Bool = false,
        locate: () -> Transcript<Node>?, refresh: (Node) -> Transcript<Node>?,
        read: (Message<Node>, Node) -> MessageBody,
        append: (String, String) -> Bool
    ) -> LiveEvent? {
        guard policy.enabled, now.isFinite else {
            clear()
            return nil
        }
        if let lastSeen, now < lastSeen || now - lastSeen > 5 {
            clear()
            if !draft.isEmpty { suppressed = true }
        }
        lastSeen = now
        if let retry, now - retry.result.finished >= LiveResult.lifetime { self.retry = nil }
        if draft.isEmpty {
            let missingBoundary = unbound != nil && !inheritedDraft
            assist.reset()
            inheritedDraft = false
            writeUnavailable = false
            previous = ""
            suppressed = false
            if let armed, let baseline {
                waiting = Conversation(request: armed, after: baseline, now: now)
            }
            self.armed = nil
            baseline = nil
            unbound = nil
            attempts = 0
            guard var active = waiting else {
                return missingBoundary ? .progress(.stopped(.unavailable)) : nil
            }
            guard let feed = refresh(active.baseline.container) else {
                clear()
                return .progress(.stopped(.unavailable))
            }
            let progress = active.step(feed, now: now, revision: library.revision) {
                read($0, feed.container)
            }
            switch progress {
            case .finished(let input):
                clear()
                guard refresh(feed.container) == feed else { return .progress(.stopped(.changed)) }
                let result = LiveResult(
                    request: active.request, draft: input, library: library, finished: now)
                if result.followUp != nil { retry = (result, feed) }
                return .result(result)
            case .learned(let choices):
                clear()
                guard refresh(feed.container) == feed else { return .progress(.stopped(.changed)) }
                return .learned(choices, sent: true)
            case .stopped:
                clear()
            default: waiting = active
            }
            return .progress(progress)
        }

        guard !suppressed else { return nil }
        if let current = armed ?? unbound, current.retry || current.prepared || writeUnavailable {
            // Removing or changing the instruction opts out for this turn.
            guard draft == current.echo else {
                protect()
                return .idle
            }
            return bindIfReady(now: now, locate: locate)
        }
        guard draft.utf8.count <= 600,
            !draft.contains(Intent.marker), !draft.contains("\u{FFFC}")
        else {
            protect()
            return .idle
        }

        var event: LiveEvent?
        if draft != previous {
            retry = nil
            waiting = nil
            inheritedDraft = newlyFocused
            previous = draft
            armed = nil
            unbound = nil
            event = .idle
            if policy.usesMessages,
                let request = TurnRequest(
                    draft, library: library, learnSent: policy.learnSent, checkReplies: policy.check)
            {
                if baseline != nil {
                    armed = request
                    event = .tracking
                } else {
                    unbound = request
                }
            }
        }
        if let binding = bindIfReady(now: now, locate: locate) { event = binding }
        // Reopening a chat or returning to a draft is not evidence of typing.
        // A confirmed send may still qualify, but never insert into or learn
        // from an unchanged pre-existing field just because it gained focus.
        guard !inheritedDraft else { return event }
        guard
            let action = assist.sample(
                draft, time: now, library: library, learn: policy.learnDrafts, prepare: policy.prepare,
                quick: true)
        else { return event }
        switch action {
        case .learn(let choices):
            protect()
            return .learned(choices, sent: false)
        case .prepare(let text):
            guard append(draft, text) else {
                // A read-only composer can still produce a verifiable turn.
                // No second attempt. A different draft, a partial write, or
                // an inexact echo discards this binding before any check.
                if armed != nil || unbound != nil { writeUnavailable = true } else { protect() }
                return .insertionFailed
            }
            previous = text
            let prepared = TurnRequest(
                draft, library: library, learnSent: false, checkReplies: policy.check, inserted: text)
            if baseline != nil { armed = prepared } else { unbound = prepared }
            return .prepared(tracking: armed != nil)
        }
    }

    /// Retry temporary layout gaps only while the same eligible draft is
    /// visible. Never infer which chat was active from an already sent turn.
    private mutating func bindIfReady(now: Double, locate: () -> Transcript<Node>?) -> LiveEvent? {
        guard let candidate = unbound, baseline == nil, attempts < 4,
            attempts == 0 || now >= nextAttempt
        else { return nil }
        attempts += 1
        nextAttempt = now + 0.18 * Double(attempts)
        guard let feed = locate() else { return attempts == 1 ? .unsupported : nil }
        baseline = feed
        armed = candidate
        unbound = nil
        return .tracking
    }

    /// One attempt, strictly on the same completed answer and empty field. The
    /// user retains the provider's Send action. No retries of retries.
    public mutating func prepareFollowUp(
        id: UUID, now: Double, library: Library,
        refresh: (Node) -> Transcript<Node>?, read: (Message<Node>, Node) -> MessageBody,
        insert: (String) -> Bool
    ) -> Bool {
        guard let current = retry, current.result.id == id else { return false }
        clear()
        let result = current.result
        let feed = current.feed
        guard policy.check, let followUp = result.followUp, now >= result.finished,
            now - result.finished < LiveResult.lifetime, library.revision == followUp.revision,
            let user = feed.messages.dropLast().last, let answer = feed.messages.last,
            user.speaker == .user, answer.speaker == .assistant,
            refresh(feed.container) == feed,
            read(user, feed.container) == .complete(result.request.echo),
            read(answer, feed.container) == .complete(result.draft.reply),
            refresh(feed.container) == feed, insert(followUp.echo)
        else { return false }
        armed = followUp
        previous = followUp.echo
        lastSeen = now
        baseline = feed
        return true
    }
}
