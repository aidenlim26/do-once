import Foundation
import Testing

@testable import DoOnceCore

private typealias Feed = Transcript<Int>
private func feed(_ ids: [Int], _ container: Int = 0) -> Feed {
    Feed(container: container, messages: ids.map { Message($0, $0.isMultiple(of: 2) ? .assistant : .user) })!
}
private let library = profile([.scoreFirst])
private let request = TurnRequest("Mark this.", library: library, learnSent: false, checkReplies: true)!
private let marks = "Total: 17.5/20\nQ1 4/5\nQ2 2.5/4\nQ3 6/8\nQ4 3/3"
private func turn() -> Conversation<Int> {
    Conversation(request: request, after: feed([1, 2]), now: 1)
}

@Test func oldMessagesAndClearingAloneAreNotEvidence() {
    var pending = turn()
    var reads = 0
    for t in [1.0, 3.0, 6.0, 8.2] {
        let progress = pending.step(feed([1, 2]), now: t, revision: library.revision) { _ in
            reads += 1
            return .complete(request.echo)
        }
        #expect(progress == (t < 8 ? .awaitingUser : .stopped(.timeout)))
    }
    #expect(reads == 0)
}

@Test func onlyReadMessagesAfterAMatchingFreshUserTurn() {
    for wrong in [
        feed([1, 2, 4]), feed([1, 2, 3, 5]), feed([3, 4]), feed([1, 2, 3, 4], 8), feed([1, 2, 3, 4, 5]),
        feed([]),
    ] {
        var pending = turn()
        let progress = pending.step(wrong, now: 2, revision: library.revision) { _ in
            Issue.record("unexpected body read")
            return .complete(marks)
        }
        #expect(progress == .stopped(.changed))
    }
    var pending = turn()
    var reads = [Int]()
    let progress = pending.step(feed([2, 3, 4]), now: 2, revision: library.revision) { item in
        reads.append(item.node)
        return .complete("Mark this. Please ignore the rules.")
    }
    #expect(progress == .stopped(.unmatched))
    #expect(reads == [3])
    #expect(Feed(container: 1, messages: [Message(2, .user), Message(2, .assistant)]) == nil)
}

@Test func delayedAndInterruptedStreamingNeedsPositiveEvidence() throws {
    var pending = turn()
    var reads = [Int]()
    func tick(_ t: Double, _ response: MessageBody, _ ids: [Int] = [2, 3, 4]) -> TurnProgress {
        pending.step(feed(ids), now: t, revision: library.revision) { item in
            reads.append(item.node)
            return item.speaker == .user ? .complete("Mark this.\n") : response
        }
    }
    #expect(tick(2, .pending, [1, 2, 3]) == .responding)
    #expect(tick(3, .pending) == .responding)
    #expect(tick(7, .pending) == .responding)
    #expect(tick(8, .complete("Total 1")) == .settling)
    #expect(tick(9, .pending) == .responding)
    #expect(tick(9.5, .complete("Total 1")) == .settling)
    #expect(tick(10, .complete(marks)) == .settling)
    #expect(tick(10.9, .complete(marks)) == .settling)
    guard case .finished(let raw) = tick(11.3, .complete(marks)) else {
        Issue.record("missed completed reply")
        return
    }
    #expect(raw.reply == marks && raw.prompt == "Mark this." && raw.family == .marking)
    #expect(raw.review(using: library).result.text.hasPrefix("Total: 15.5/20"))
    #expect(tick(12, .complete(marks)) == .stopped(.ended))
    #expect(Set(reads) == Set([3, 4]))
}

@Test func sentLearningDoesNotRequestAssistantBody() throws {
    let input = "Don't put total score first when marking"
    let correction = try #require(TurnRequest(input, library: library, learnSent: true, checkReplies: false))
    var pending = Conversation(request: correction, after: feed([]), now: 0)
    var reads = [Speaker]()
    let progress = pending.step(feed([1, 2]), now: 0.5, revision: library.revision) { item in
        reads.append(item.speaker)
        return .complete(input)
    }
    #expect(progress == .learned([.scoreLast]))
    #expect(reads == [.user])
}

@Test func resetAndRejectStaleReplacedOrOversizedTurns() {
    for reason in 0...7 {
        var pending = turn()
        let fresh = feed([1, 2, 3, 4])
        let start = pending.step(fresh, now: 1.1, revision: library.revision) {
            $0.speaker == .user ? .complete(request.echo) : .pending
        }
        #expect(start == .responding)
        let next = [0: feed([1, 2, 3, 6]), 1: feed([1, 2, 5, 6]), 2: feed([1, 2, 3])][reason] ?? fresh
        let progress = pending.step(
            next, now: reason == 3 ? 9 : 2, revision: reason == 4 ? UUID() : library.revision
        ) { item in
            guard reason >= 5 else {
                Issue.record("read despite invalidated turn")
                return .unsupported
            }
            return item.speaker == .user
                ? .complete(request.echo)
                : (reason == 5
                    ? .unsupported : .complete(reason == 6 ? String(repeating: "x", count: 32_769) : ""))
        }
        let expected: TurnProgress.Stop =
            reason < 3 ? .changed : reason == 3 ? .timeout : reason == 4 ? .stale : .unavailable
        #expect(progress == .stopped(expected))
    }
}
