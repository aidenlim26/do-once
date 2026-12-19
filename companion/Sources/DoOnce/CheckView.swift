import DoOnceCore
import SwiftUI

struct CheckView: View {
    @Bindable var model: AppModel
    @State private var preview = false
    @State private var pendingSample: Example?
    @State private var clearPrompt = false
    @State private var confirmExit = false
    private var result: CheckedReply { model.review.result }
    private var editing: Bool { model.draft.editing }
    private var changed: Bool { editing && model.draft.edit != result.text && result.allowed }
    private var corrections: [Choice] { model.displayedCorrections }

    private func write(_ text: String) -> Bool {
        LocalCopy.write(for: model)(text)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionHead(
                    title: "Check a reply", subtitle: "Apply your preferences to a reply from any AI app.")
                if model.example == nil {
                    Menu {
                        ForEach(Example.allCases) { sample in
                            Button(sample.rawValue) {
                                if model.draft.prompt.isEmpty && model.draft.reply.isEmpty {
                                    model.beginExample(sample)
                                } else {
                                    pendingSample = sample
                                }
                            }
                        }
                    } label: {
                        Label("Try a demo", systemImage: "play.circle")
                    }
                    .fixedSize().disabled(model.paused)
                }
            }
            if let sample = model.example { sampleBanner(sample) }
            taskBox
            HStack(spacing: 12) {
                inputBox
                outputBox
            }.frame(minHeight: 162)
            resultRow
            Divider()
            actions
        }
        .alert(
            "Replace open text with a sample?",
            isPresented: Binding(get: { pendingSample != nil }, set: { if !$0 { pendingSample = nil } })
        ) {
            Button("Cancel", role: .cancel) {}
            Button("Try demo") { if let pendingSample { model.beginExample(pendingSample) } }
        } message: {
            Text("Your saved dictionary will be untouched.")
        }
        .sheet(isPresented: $preview) {
            VStack(alignment: .leading, spacing: 16) {
                SectionHead(
                    title: "Prepared prompt",
                    subtitle: "Only these lines join your request. You decide where to paste and send it.")
                PrivateText(content: .constant(model.prepared), label: "Prepared prompt", editable: false)
                    .frame(minHeight: 150).panel()
                HStack {
                    Text("No dictionary word pairs are added.").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Button("Cancel", role: .cancel) { preview = false }
                    Button("Copy prompt") {
                        model.copyPrompt(writer: write)
                        preview = false
                    }
                    .buttonStyle(.borderedProminent).disabled(!model.canUse || model.checking)
                }
            }.padding(24).frame(width: 545, height: 365)
        }
    }

    private func sampleBanner(_ sample: Example) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "play.circle.fill").font(.title2).foregroundStyle(Palette.accent)
            VStack(alignment: .leading, spacing: 4) {
                Text("Demo · \(sample.rawValue)").font(.headline)
                Text(sample.help).font(.callout).fixedSize(horizontal: false, vertical: true)
                Text("Changes disappear when you exit.").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button(sample == .word ? "New reply" : "Switch rule") { model.flipExample() }
                .disabled(sample == .word && model.current.terms.isEmpty)
            Button {
                model.endExample()
            } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(.plain).accessibilityLabel("Exit demo")
        }.padding(12).panel(fill: Palette.accent.opacity(0.07))
    }

    private var taskBox: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Your request", systemImage: "text.bubble").fontWeight(.medium)
                Text("Optional").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Picker("Task", selection: $model.draft.family) {
                    ForEach(Family.allCases) { family in Text(family.title).tag(family) }
                }.labelsHidden().fixedSize().disabled(editing)
            }
            TextField(
                "Describe the task, or teach a rule like “Put the total last when marking”",
                text: $model.draft.prompt, axis: .vertical
            )
            .lineLimit(1...3).textFieldStyle(.plain).autocorrectionDisabled().disabled(editing)
            .onSubmit {
                if !corrections.isEmpty && model.example == nil {
                    model.set(corrections, origin: .instruction)
                }
            }
            if !corrections.isEmpty && model.example == nil {
                HStack {
                    Text(corrections.map(\.label).joined(separator: ", ")).foregroundStyle(Palette.accent)
                    Spacer()
                    Button("Save preference") { model.set(corrections, origin: .instruction) }.disabled(
                        !model.canUse)
                }.controlSize(.small)
            } else if let term = Language.replacement(model.draft.prompt), model.example == nil {
                HStack {
                    Text(term.original + " → " + term.replacement).foregroundStyle(Palette.accent)
                    Spacer()
                    Button("Save term") {
                        if model.addTerm(term.original, term.replacement) {
                            model.draft.prompt = ""
                            model.status = "Word replacement saved on this Mac."
                        }
                    }.disabled(!model.canUse)
                }.controlSize(.small)
            } else if !model.checking && model.prepared != model.draft.prompt {
                HStack {
                    Text("Matched " + model.review.intent.choices.map(\.label).joined(separator: ", "))
                        .lineLimit(1)
                        .foregroundStyle(.secondary).font(.callout)
                    Spacer()
                    Button("Preview prompt") { preview = true }.controlSize(.small)
                }
            }
        }.padding(13).panel()
    }

    private var inputBox: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Label("Original reply", systemImage: "text.alignleft").font(.headline)
                Spacer()
                if !model.draft.reply.isEmpty && !editing {
                    Button {
                        model.draft.reply = ""
                    } label: {
                        Image(systemName: "xmark.circle")
                    }
                    .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel(
                        "Clear original reply")
                }
            }.frame(height: 20).padding(13)
            Divider()
            ZStack(alignment: .topLeading) {
                PrivateText(content: $model.draft.reply, label: "Original reply", editable: !editing)
                if model.draft.reply.isEmpty {
                    Text("Paste an answer here.").foregroundStyle(.secondary)
                        .padding(15).allowsHitTesting(false)
                }
            }
        }.frame(maxWidth: .infinity).panel()
    }

    private var outputBox: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Label(
                    editing ? "Your edit" : "DoOnce result",
                    systemImage: editing ? "pencil" : "checkmark.bubble"
                )
                .font(.headline).foregroundStyle(Palette.accent)
                Spacer()
                if !model.draft.reply.isEmpty {
                    Button(editing ? "Cancel edit" : "Edit result") {
                        if editing { model.draft.stopEditing() } else { model.draft.startEditing(result) }
                    }.controlSize(.small).disabled(model.checking && !editing)
                }
            }.frame(height: 20).padding(13)
            Divider()
            if !editing && (model.checking || model.draft.reply.isEmpty) {
                VStack(spacing: 10) {
                    Image(systemName: model.checking ? "hourglass" : "checkmark.bubble").font(
                        .system(size: 27)
                    )
                    .foregroundStyle(Palette.accent)
                    Text(model.checking ? "Checking…" : "Your result will appear here.").fontWeight(.medium)
                    if !model.checking {
                        Text("Edit it to teach a preference.").font(.callout).foregroundStyle(.secondary)
                    }
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                // Keep one native text view alive when typing starts. The first edit
                // captures the checked baseline without a separate mode switch.
                PrivateText(
                    content: Binding(
                        get: { model.draft.edit ?? result.text },
                        set: { value in
                            if !model.draft.editing { model.draft.startEditing(result) }
                            model.draft.edit = value
                        }), label: editing ? "Your edit" : "DoOnce result")
            }
        }.frame(maxWidth: .infinity).panel(fill: Palette.accent.opacity(0.045))
    }

    @ViewBuilder private var resultRow: some View {
        HStack(alignment: .center, spacing: 10) {
            if model.checking {
                ProgressView().controlSize(.small)
                Text("Checking on this Mac…").foregroundStyle(.secondary)
            } else if let problem = result.issue {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                Text(problem).fixedSize(horizontal: false, vertical: true)
            } else if let change = model.review.suggestion {
                Image(systemName: "book.closed.fill").foregroundStyle(Palette.accent)
                Text("Detected edit · " + change.label).fontWeight(.medium).lineLimit(2)
            } else if changed {
                Text("Your edit needs another correction before copying.")
                Spacer()
                Button("Review fix") { model.draft.edit = result.text }
            } else if result.allowed {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.accent)
                Text(result.status == .passed ? "Matched" : "Corrected").fontWeight(.medium)
                Text(result.checks.joined(separator: " · ")).lineLimit(2).foregroundStyle(.secondary)
                    .help(result.checks.joined(separator: ", "))
            } else if model.draft.reply.isEmpty {
                Label("Text stays in memory. Only saved preferences persist.", systemImage: "lock")
                    .foregroundStyle(
                        .secondary)
            } else {
                Label(
                    "No matching rule. Edit the result or add one to your dictionary.",
                    systemImage: "info.circle"
                )
                .foregroundStyle(.secondary)
            }
        }.frame(minHeight: 24)
    }

    private var actions: some View {
        HStack(spacing: 10) {
            if model.undoLibrary != nil && model.example == nil {
                Button("Undo learning") { model.undo() }.buttonStyle(.link)
            } else {
                Text(
                    model.draft.reply.isEmpty
                        ? "Plain text up to 32 KB" : "Checks cover matched preferences only."
                )
                .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if let change = model.review.suggestion {
                Button("Copy once") { model.deliver(remember: false, writer: write) }
                    .disabled(!model.ready || changed)
                Button(copyTitle(change)) { model.deliver(remember: true, writer: write) }
                    .buttonStyle(.borderedProminent).disabled(!model.ready || changed)
            } else {
                Button {
                    model.deliver(remember: false, writer: write)
                } label: {
                    Label("Copy checked reply", systemImage: "doc.on.doc")
                }
                .buttonStyle(.borderedProminent).disabled(!model.ready || changed)
                .keyboardShortcut("c", modifiers: [.command, .shift])
            }
        }.controlSize(.large)
    }
    private func copyTitle(_ change: Edit) -> String {
        if case .term = change { return "Save term & copy" }
        return "Learn & copy"
    }
}
