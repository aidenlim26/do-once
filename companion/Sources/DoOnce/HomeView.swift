import DoOnceCore
import SwiftUI

struct HomeView: View {
    @Bindable var model: AppModel
    #if OFFLINE_ONLY
        private let offline = true
    #else
        private let offline = false
    #endif
    private var subtitle: String {
        if model.testing { return "Test session · No live app access or saved changes." }
        if offline { return "Check selected text from any app on this Mac." }
        if model.liveAllowed {
            return model.trusted ? model.assistance : "Waiting for Accessibility permission"
        }
        return "Save a preference once and check future replies on this Mac."
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                SectionHead(title: "Overview", subtitle: subtitle)
                if let answer = model.recent {
                    currentAnswer(answer)
                } else {
                    introduction
                }
                HStack(alignment: .firstTextBaseline) {
                    Text("Your dictionary").font(.headline)
                    Spacer()
                    Button(model.library.count == 0 ? "Add a preference" : "Manage") {
                        model.page = .dictionary
                    }
                    .buttonStyle(.link)
                }
                if model.library.count == 0 {
                    EmptyDictionary(model: model)
                } else {
                    HStack {
                        Image(systemName: "book.closed").font(.title2).foregroundStyle(Palette.accent)
                        let count =
                            model.library.entries.filter(\.enabled).count
                            + model.library.terms.filter(\.enabled).count
                        Text("\(count) active · \(model.library.count) saved")
                        Spacer()
                        if model.undoLibrary != nil { Button("Undo last change") { model.undo() } }
                    }.padding(16).panel()
                }
                if !offline {
                    HStack {
                        Text("This session").font(.headline)
                        Spacer()
                        Button("View activity") { model.page = .activity }.buttonStyle(.link)
                    }
                    HStack(spacing: 0) {
                        statistic("Learned", model.learnedCount)
                        Divider()
                        statistic("Prepared", model.preparedCount)
                        Divider()
                        statistic("Passed", model.checkedCount - model.repairedCount)
                        Divider()
                        statistic("Corrected", model.repairedCount)
                        Divider()
                        statistic("Blocked", model.blockedCount)
                    }.padding(.vertical, 13).panel()
                }
                HStack {
                    Label(
                        "Select text in any app and use Services, or paste it here.",
                        systemImage: "text.cursor"
                    )
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button("Check a reply") { model.page = .check }
                }
            }.padding(.trailing, 5).padding(.bottom, 8)
        }
        .sheet(isPresented: Binding(get: { model.walkthrough }, set: { model.setWalkthrough($0) })) {
            SampleChatView(model: model)
        }
    }

    private var introduction: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 9) {
                Image(systemName: offline ? "lock.shield" : "checkmark.bubble.fill")
                    .foregroundStyle(Palette.accent).font(.title2)
                Text(
                    offline
                        ? "Local checks" : (model.liveAllowed ? "Chat assistance" : "Use your usual AI app")
                )
                .font(.system(size: 18, weight: .semibold, design: .rounded))
                Spacer()
                if !offline {
                    Text(model.liveAllowed && model.trusted ? "Experimental" : "Manual mode")
                        .font(.caption.weight(.medium)).padding(.horizontal, 9).padding(.vertical, 5)
                        .background(Palette.accent.opacity(0.12), in: Capsule()).foregroundStyle(
                            Palette.accent)
                }
            }
            Text(explanation).fixedSize(horizontal: false, vertical: true)
            HStack {
                if !offline && !model.testing {
                    Button(model.liveAllowed ? "Manage access" : "Choose apps…") { model.page = .settings }
                        .buttonStyle(.borderedProminent)
                }
                Button {
                    model.setWalkthrough(true)
                } label: {
                    Label("Try a sample chat", systemImage: "play.fill")
                }.disabled(model.paused || model.example != nil)
                Spacer()
                if model.liveAllowed {
                    Text(model.apps.map(\.rawValue).sorted().joined(separator: " · "))
                        .font(.callout).foregroundStyle(.secondary)
                }
            }.controlSize(.large)
        }.padding(18).panel(fill: Palette.accent.opacity(0.065))
    }

    private var explanation: String {
        if offline {
            return
                "This edition works with text you choose. Try a simulated conversation, or use the reply checker with your own text."
        }
        if model.testing {
            return
                "Try the complete conversation flow with sample data. Nothing is sent, and your real dictionary stays untouched."
        }
        if model.liveAllowed && !model.trusted {
            return
                "Allow Accessibility for this copy of DoOnce in Apps & privacy. Until then you can still check selected replies and try the sample chat."
        }
        if model.liveAllowed {
            return
                "Close this window to keep DoOnce in the menu bar. It can help with recognised drafts and answers in selected apps. You always control Send."
        }
        return
            "Allow DoOnce to add instructions to matching drafts and check finished answers. It keeps a corrected copy separate from the original. Automatic access is experimental and optional."
    }

    private func currentAnswer(_ answer: RecentAnswer) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(answer.title, systemImage: answer.symbol).font(.headline)
                Spacer()
                Text(answer.provider.rawValue).foregroundStyle(.secondary)
                Button {
                    model.dismissAnswer()
                } label: {
                    Image(systemName: "xmark.circle")
                }
                .buttonStyle(.plain).accessibilityLabel("Forget latest answer")
            }
            let checked = answer.result.review.result
            Text(checked.issue ?? checked.checks.joined(separator: " · ")).fixedSize(
                horizontal: false, vertical: true)
            HStack {
                Button("Review answer") { model.reviewRecent(answer.id) }
                if checked.allowed {
                    Button("Copy checked") {
                        model.copyRecent(answer.id, writer: LocalCopy.write(for: model))
                    }
                    .buttonStyle(.borderedProminent)
                }
                Spacer()
                Text("Kept for up to 2 minutes").font(.caption).foregroundStyle(.secondary)
            }
        }.padding(16).panel()
    }

    private func statistic(_ label: String, _ value: Int) -> some View {
        VStack(spacing: 4) {
            Text("\(value)").font(.system(size: 20, weight: .medium, design: .rounded)).monospacedDigit()
            Text(label).font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }
}

private struct EmptyDictionary: View {
    @Bindable var model: AppModel
    @State private var order = Choice.scoreLast
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Try a first preference").fontWeight(.medium)
            HStack {
                Text("When marking work")
                Picker("Total placement", selection: $order) {
                    Text("Total last").tag(Choice.scoreLast)
                    Text("Total first").tag(Choice.scoreFirst)
                }.pickerStyle(.segmented).labelsHidden().frame(maxWidth: 240)
                Spacer()
                Button("Save preference") { model.set([order], origin: .manual) }
                    .disabled(!model.canUse || model.example != nil)
            }
            .disabled(model.example != nil)
            Text("Nothing is saved until you choose Save preference.").font(.caption).foregroundStyle(
                .secondary)
        }.padding(16).panel()
    }
}
