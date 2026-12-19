import DoOnceCore
import SwiftUI

struct DictionaryView: View {
    @Bindable var model: AppModel
    @State private var topic = Topic.score
    @State private var value = Choice.scoreFirst
    @State private var original = ""
    @State private var replacement = ""
    @State private var confirm = false
    @State private var tab = 0
    @State private var query = ""
    private var lib: Library { model.library }
    private var visibleRules: [Entry] {
        lib.entries.filter {
            query.isEmpty || ($0.id.title + " " + $0.choice.label).localizedCaseInsensitiveContains(query)
        }
    }
    private var visibleTerms: [Term] {
        lib.terms.filter {
            query.isEmpty || ($0.original + " " + $0.replacement).localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                SectionHead(
                    title: "Dictionary", subtitle: "One set of preferences across your AI apps on this Mac.")
                if model.undoLibrary != nil {
                    Button("Undo change") { model.undo() }
                }
            }
            if model.example != nil {
                Text("This is your real dictionary. Exit the demo to make changes.").foregroundStyle(
                    .secondary)
            }
            VStack(alignment: .leading, spacing: 13) {
                Picker("Add", selection: $tab) {
                    Text("Preference").tag(0)
                    Text("Word replacement").tag(1)
                }.pickerStyle(.segmented).labelsHidden().fixedSize()
                if tab == 0 {
                    HStack {
                        Picker("Rule", selection: $topic) {
                            ForEach(Topic.allCases) { Text($0.title).tag($0) }
                        }.labelsHidden().onChange(of: topic) { _, new in
                            if let active = lib.entries.first(where: { $0.id == new }) {
                                value = active.choice
                            } else if let first = new.choices.first {
                                value = first
                            }
                        }
                        Picker("Preference", selection: $value) {
                            ForEach(topic.choices) { Text($0.label).tag($0) }
                        }.labelsHidden()
                        Button("Save") { model.set([value], origin: .manual) }.buttonStyle(.borderedProminent)
                            .disabled(value.topic != topic)
                    }
                    Text(value.instruction).font(.callout).foregroundStyle(.secondary)
                } else {
                    HStack {
                        TextField("Original words", text: $original).autocorrectionDisabled()
                        Image(systemName: "arrow.right").foregroundStyle(.secondary)
                        TextField("Replacement", text: $replacement).autocorrectionDisabled()
                        Button("Save term") {
                            if model.addTerm(original, replacement) {
                                original = ""
                                replacement = ""
                            }
                        }.buttonStyle(.borderedProminent)
                    }
                    Text("Case-sensitive, whole words only. Word pairs stay out of prepared prompts.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }.padding(16).panel()
            HStack {
                Text("\(lib.count) saved").font(.headline)
                Spacer()
                TextField("Filter dictionary", text: $query).frame(width: 185).autocorrectionDisabled()
            }
            if lib.count == 0 {
                ContentUnavailableView(
                    "No preferences yet", systemImage: "book.closed",
                    description: Text("Choose one above or teach DoOnce by editing a reply."))
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(visibleRules) { entry in
                            row(
                                entry.id.title, value: entry.choice.label, detail: source(entry),
                                enabled: entry.enabled,
                                toggle: { change { $0.toggle(entry.id) } },
                                remove: { discard { $0.remove(entry.id) } })
                        }
                        ForEach(visibleTerms) { term in
                            row(
                                term.original, value: term.replacement, detail: "Word replacement",
                                enabled: term.enabled,
                                toggle: { change { $0.toggleTerm(term.id) } },
                                remove: { discard { $0.removeTerm(term.id) } })
                        }
                    }
                }.panel()
                Button("Forget everything…", role: .destructive) { confirm = true }.buttonStyle(.link)
            }
        }.disabled(!model.canUse || model.example != nil)
            .alert("Forget all saved preferences?", isPresented: $confirm) {
                Button("Cancel", role: .cancel) {}
                Button("Forget all", role: .destructive) { model.forgetAll() }
            } message: {
                Text(
                    "Removes the rules and word pairs in this app and clears open text. You can’t undo this.")
            }
    }
    private func source(_ entry: Entry) -> String {
        switch entry.origin {
        case .manual: return "Added manually"
        case .edit: return "Learned from an edit"
        case .instruction: return "Learned from a request"
        }
    }
    private func row(
        _ name: String, value: String, detail: String, enabled: Bool,
        toggle: @escaping () -> Void, remove: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(name).fontWeight(.medium).lineLimit(2)
                    Text(detail).foregroundStyle(.secondary).font(.caption)
                }.frame(width: 163, alignment: .leading)
                Image(systemName: "arrow.right").font(.caption).foregroundStyle(.secondary)
                Text(value).lineLimit(2).foregroundStyle(enabled ? Color.primary : Color.secondary)
                Spacer()
                Toggle("Enable \(name)", isOn: Binding(get: { enabled }, set: { _ in toggle() }))
                    .toggleStyle(.switch).labelsHidden().controlSize(.small)
                Button(action: remove) { Image(systemName: "trash") }
                    .buttonStyle(.plain).accessibilityLabel("Forget " + name).help("Forget " + name)
            }.padding(14)
            Divider()
        }
    }

    private func change(_ transform: (inout Library) -> Void) {
        var next = lib
        transform(&next)
        model.save(next, message: "Changed a preference.")
    }
    private func discard(_ transform: (inout Library) -> Void) {
        var next = lib
        transform(&next)
        if model.save(next, message: "Removed from dictionary.", undo: false) {
            model.clearEvents()
            model.clearDraft()
        }
    }
}

struct ActivityView: View {
    @Bindable var model: AppModel
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                SectionHead(
                    title: "Activity",
                    subtitle: "Last 24 actions in this session. No drafts or replies are recorded here.")
                Button("Clear activity") { model.clearEvents() }.disabled(
                    model.events.isEmpty && model.evidence.isEmpty)
            }
            #if !OFFLINE_ONLY
                VStack(alignment: .leading, spacing: 10) {
                    Text("What DoOnce observed this session").font(.headline)
                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 9) {
                        GridRow {
                            Text("App").frame(maxWidth: .infinity, alignment: .leading)
                            ForEach(ObservationStep.allCases, id: \.self) { step in Text(step.rawValue) }
                        }.font(.caption.weight(.medium)).foregroundStyle(.secondary)
                        ForEach(Provider.allCases) { provider in
                            GridRow {
                                Text(provider.rawValue)
                                ForEach(ObservationStep.allCases, id: \.self) { step in
                                    let seen = model.evidence[provider]?.contains(step) == true
                                    Image(systemName: seen ? "checkmark.circle.fill" : "minus")
                                        .foregroundStyle(seen ? Palette.accent : .secondary)
                                        .gridColumnAlignment(.center)
                                        .accessibilityLabel(
                                            step.rawValue + (seen ? " observed" : " unobserved"))
                                }
                            }
                        }
                    }
                    Text(
                        "Inserted means the draft was read back. Matched means a new user message matched the draft. Received requires a completed answer. Checked means a local copy passed. A dash means no evidence yet."
                    )
                    .fixedSize(horizontal: false, vertical: true).font(.callout).foregroundStyle(.secondary)
                }.padding(15).panel()
            #endif
            if model.events.isEmpty {
                ContentUnavailableView(
                    "No activity yet", systemImage: "clock",
                    description: Text("Saved rules, prepared drafts and checked copies appear here."))
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(model.events) { event in
                            HStack(spacing: 10) {
                                Image(systemName: event.icon).foregroundStyle(Palette.accent)
                                Text(event.message)
                                Spacer()
                                Text(event.date, style: .time).foregroundStyle(.secondary).monospacedDigit()
                            }.padding(15)
                            Divider()
                        }
                    }
                }.panel()
            }
        }
    }
}
