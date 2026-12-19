import DoOnceCore
import SwiftUI

/// This sheet has its own disposable dictionary and no provider handle.
struct SampleChatView: View {
    @Bindable var model: AppModel
    @State private var first = false
    @State private var scenario = Scenario.wrong
    @State private var stage = Stage.learning
    @State private var draft = ""
    @State private var reply = ""
    @State private var result: LiveResult?
    @State private var chat: SampleChat?
    @State private var runID = UUID()
    @State private var copyNote = ""

    enum Scenario: String, CaseIterable, Identifiable {
        case wrong = "Wrong total"
        case fast = "Quick send"
        case blocked = "Missing row"
        var id: Self { self }
    }
    enum Stage {
        case learning, composing, prepared, streaming, checking, finished, retry, failed
    }
    private let complete = "Q1 4/5\nQ2 2.5/4\nQ3 6/8\nQ4 3/3\nTotal: 17.5/20 (87.5%)"
    private let missing = "Q1 4/5\nQ2 2.5/4\nQ4 3/3\nTotal: 17.5/20"
    private var correction: String {
        first ? "Change: put total score first when marking" : "Don’t put total score first when marking"
    }
    private var detail: String {
        switch stage {
        case .learning: return "Waiting for the sample user message."
        case .composing: return "Looking for matching preferences."
        case .prepared: return "Visible instructions added to the draft."
        case .streaming: return "Answer still arriving. No checks yet."
        case .checking: return "Waiting for a stable, completed answer."
        case .finished:
            if let error = result?.review.result.issue { return error }
            if result?.request.retry == true {
                return "Follow-up checked against the original task. No further retries."
            }
            if scenario == .fast { return "Send came first. The matched answer was still checked." }
            return "The four rows add up to 15.5. Only the separate copy changed."
        case .retry: return "Nothing sent. Review this sample follow-up, then choose Send sample."
        case .failed: return "Couldn’t confirm the sample turn. Replay to try again."
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                SectionHead(
                    title: "Sample chat",
                    subtitle: "Simulated on this Mac. No account, permissions or saved changes.")
                Button("Done") { model.setWalkthrough(false) }.keyboardShortcut(.cancelAction)
            }
            HStack {
                Picker("Example", selection: $scenario) {
                    ForEach(Scenario.allCases) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented).labelsHidden()
                Spacer()
                Picker("Preference", selection: $first) {
                    Text("Total last").tag(false)
                    Text("Total first").tag(true)
                }.pickerStyle(.segmented).labelsHidden().frame(width: 172)
            }
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("1   Teach in one chat", systemImage: "text.bubble").font(.headline)
                    Spacer()
                    Text(
                        stage == .learning
                            ? "Learning…" : "Sample dictionary · " + (first ? "Total first" : "Total last")
                    )
                    .foregroundStyle(Palette.accent).font(.callout.weight(.medium))
                }
                Text("“" + correction + "”")
                Divider()
                HStack {
                    Label("2   Use another chat", systemImage: "bubble.left.and.bubble.right").font(.headline)
                    Spacer()
                    Text(
                        stage == .retry
                            ? "Unsent sample" : scenario == .fast ? "No insertion" : "Visible draft"
                    )
                    .font(.callout).foregroundStyle(.secondary)
                }
                ScrollView {
                    Text(draft.isEmpty ? "Waiting for the request…" : draft)
                        .font(.system(size: 13)).frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }.frame(height: stage == .retry ? 108 : 71)
            }.padding(15).panel()
            HStack(spacing: 14) {
                exampleAnswer("Original answer", text: reply, highlight: false)
                exampleAnswer(
                    result?.status == .blocked ? "No checked copy" : "Checked copy",
                    text: result?.review.result.allowed == true ? result?.review.result.text ?? "" : "",
                    highlight: true)
            }
            HStack(alignment: .top, spacing: 9) {
                if stage == .finished || stage == .retry || stage == .failed {
                    let ok = result?.review.result.allowed == true
                    Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(ok ? Palette.accent : .orange)
                } else {
                    ProgressView().controlSize(.small)
                }
                Text(detail).font(.callout).fixedSize(horizontal: false, vertical: true)
            }.frame(minHeight: 35, alignment: .topLeading)
            HStack {
                Button("Replay") { restart() }
                Text(copyNote).font(.caption).foregroundStyle(.secondary)
                Spacer()
                if stage == .retry {
                    Button("Send sample") { runID = UUID() }.buttonStyle(.borderedProminent)
                } else if let answer = result, stage == .finished, answer.followUp != nil {
                    Button("Draft one follow-up") {
                        if let chat, chat.tryFollowUp(ProcessInfo.processInfo.systemUptime) {
                            draft = chat.composer
                            stage = .retry
                        } else {
                            stage = .failed
                        }
                    }.buttonStyle(.borderedProminent)
                } else if let answer = result, answer.review.result.allowed, let chat {
                    Button("Copy checked sample") {
                        let text = try? answer.checkedCopy(
                            using: chat.library, store: nil, now: ProcessInfo.processInfo.systemUptime)
                        if let text, LocalCopy.write(for: model)(text) {
                            copyNote = model.testing ? "Private test copy verified" : "Copied on this Mac"
                        } else {
                            copyNote = "Replay before copying"
                        }
                    }.buttonStyle(.borderedProminent)
                }
            }
        }
        .padding(23).frame(width: 670).background(Color(nsColor: .textBackgroundColor)).tint(Palette.accent)
        .onChange(of: first) { restart() }
        .onChange(of: scenario) { restart() }
        .task(id: runID) {
            do { try await play() } catch is CancellationError {} catch { stage = .failed }
        }
    }

    private func exampleAnswer(_ title: String, text: String, highlight: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline).foregroundStyle(highlight ? Palette.accent : .primary)
            Text(text.isEmpty ? "—" : text).monospacedDigit().lineSpacing(3)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }.padding(14).frame(height: 160).panel(fill: highlight ? Palette.accent.opacity(0.08) : Palette.pane)
    }

    private func restart() {
        stage = .learning
        runID = UUID()
    }

    @MainActor private func play() async throws {
        func now() -> Double { ProcessInfo.processInfo.systemUptime }
        let answering: SampleChat
        let again = stage == .retry
        copyNote = ""
        result = nil
        reply = ""
        if again, let chat {
            answering = chat
        } else {
            draft = ""
            stage = .learning
            let teaching = SampleChat(.chatGPT)
            teaching.type(correction)
            teaching.tick(now())
            try await Task.sleep(for: .milliseconds(380))
            teaching.submitSample()
            guard teaching.tick(now()) == .learned([first ? .scoreFirst : .scoreLast], sent: true) else {
                stage = .failed
                return
            }
            answering = SampleChat(.claude, library: teaching.library)
            chat = answering
            stage = .composing
            answering.type("Mark this.")
            draft = answering.composer
            answering.tick(now())
            if scenario != .fast {
                try await Task.sleep(for: .milliseconds(470))
                guard answering.tick(now()) == .prepared(tracking: true) else {
                    stage = .failed
                    return
                }
                draft = answering.composer
                stage = .prepared
                try await Task.sleep(for: .milliseconds(460))
            }
        }
        try Task.checkCancellation()
        answering.submitSample()
        answering.tick(now())
        stage = .streaming
        reply = "Q1 4/5\nQ2 2.5/4"
        answering.showSample(reply, streaming: true)
        answering.tick(now())
        try await Task.sleep(for: .milliseconds(480))
        reply = scenario == .blocked && !again ? missing : complete
        answering.showSample(reply, streaming: false)
        answering.tick(now())
        stage = .checking
        try await Task.sleep(for: .milliseconds(1250))
        if case .result(let report) = answering.tick(now()) {
            result = report
            stage = .finished
        } else {
            stage = .failed
        }
    }
}
