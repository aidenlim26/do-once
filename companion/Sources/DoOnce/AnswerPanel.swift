import AppKit
import DoOnceCore
import SwiftUI

// Displaying a check must never move typing or key-equivalent handling out
// of the chat, even if the hosting view contains an actionable button.
private final class ChatOverlay: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// The automatic setup explicitly opts in to local corrections beside chat.
/// Never put message contents into the panel title.
/// An expired or replaced card cannot operate on a different result.
@MainActor final class AnswerPanel {
    private var window: NSPanel?
    private var timer: Task<Void, Never>?

    func hide() {
        timer?.cancel()
        timer = nil
        window?.orderOut(nil)
        window?.contentView = nil
        window = nil
    }

    func learned(_ model: AppModel, provider: Provider, choices: [Choice]) {
        hide()
        let revision = model.library.revision
        let view = NSHostingView(
            rootView: LearnedReceipt(
                provider: provider, label: choices.map(\.label).joined(separator: " · "),
                undo: { [weak self] in
                    guard model.library.revision == revision else {
                        self?.hide()
                        return
                    }
                    model.undo()
                    self?.hide()
                }))
        present(view, title: "Saved on this Mac", seconds: 8)
    }

    func caution(_ provider: Provider, _ detail: String) {
        hide()
        let card = NSHostingView(rootView: CheckReceipt(provider: provider, label: detail, warning: true))
        present(card, title: "Couldn’t verify", seconds: 6)
    }

    func display(_ model: AppModel, expanded: Bool? = nil, open: @escaping () -> Void = {}) {
        hide()
        guard let answer = model.recent, model.showCards,
            answer.result.status != .unmatched
        else { return }
        if answer.result.status == .passed {
            let view = NSHostingView(
                rootView: CheckReceipt(
                    provider: answer.provider,
                    label: ([answer.evidence] + answer.result.review.result.checks.prefix(2)).joined(
                        separator: " · ")))
            present(view, title: "Checks passed", seconds: 3)
            return
        }
        let visible = answer.result.status == .repaired && (expanded ?? model.previewCorrections)
        let card = NSHostingView(
            rootView: AnswerCard(
                model: model, answer: answer,
                open: { [weak self] in
                    self?.hide()
                    if model.recent?.id == answer.id {
                        model.reviewRecent(answer.id)
                        open()
                    }
                },
                close: { [weak self] in self?.hide() }, expanded: visible,
                togglePreview: { [weak self] in
                    guard model.recent?.id == answer.id else { return }
                    self?.display(model, expanded: !visible, open: open)
                }))
        present(card, title: answer.title, seconds: visible ? 40 : 12)
    }

    private func present(_ card: NSView, title: String, seconds: Int) {
        let panel = ChatOverlay(
            contentRect: NSRect(x: 0, y: 0, width: 355, height: 125),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        let size = card.fittingSize
        let screen = NSScreen.main ?? NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) }
        guard let rect = screen?.visibleFrame else { return }
        panel.title = "DoOnce · " + title
        panel.setContentSize(size)
        panel.setFrameTopLeftPoint(NSPoint(x: rect.maxX - size.width - 16, y: rect.maxY - 16))
        panel.becomesKeyOnlyIfNeeded = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isRestorable = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.collectionBehavior = [.transient, .fullScreenAuxiliary, .moveToActiveSpace]
        panel.contentView = card
        window = panel
        panel.orderFrontRegardless()
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.hide()
        }
    }
}

struct AnswerCard: View {
    @Bindable var model: AppModel
    let answer: RecentAnswer
    let open: () -> Void
    let close: () -> Void
    var expanded = false
    var togglePreview: () -> Void = {}
    @State private var message = ""
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label(answer.title, systemImage: answer.symbol).font(.headline)
                    .foregroundStyle(answer.result.status == .blocked ? .orange : Palette.accent)
                Spacer()
                Button(action: close) { Image(systemName: "xmark.circle.fill") }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
                    .accessibilityLabel("Hide card")
            }
            Text("DoOnce · " + answer.provider.rawValue + " · " + answer.evidence + "\n" + detail)
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if expanded && answer.result.review.result.allowed {
                Divider()
                ScrollView {
                    Text(verbatim: answer.result.review.result.text)
                        .font(.body.monospacedDigit()).lineSpacing(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }.frame(height: 155)
                Divider()
            }
            HStack {
                #if OFFLINE_ONLY
                    Button("Review", action: open)
                #endif
                if answer.result.review.result.allowed {
                    Button(expanded ? "Collapse" : "Preview", action: togglePreview)
                }
                Spacer()
                if answer.result.review.result.allowed {
                    Button("Copy checked") {
                        let ok = model.copyRecent(answer.id, writer: LocalCopy.write(for: model))
                        if ok { close() } else { message = "Check again before copying." }
                    }.buttonStyle(.borderedProminent)
                }
            }
        }.padding(15).frame(width: 355)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Palette.edge))
            .tint(Palette.accent)
    }
    private var detail: String {
        if !model.retryStatus.isEmpty { return model.retryStatus }
        if !message.isEmpty { return message }
        if answer.result.status == .blocked {
            return "Couldn’t verify the reply. The original is unchanged."
        }
        return answer.result.review.result.checks.prefix(2).joined(separator: " · ")
    }
}

struct LearnedReceipt: View {
    let provider: Provider
    let label: String
    var undo: () -> Void
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.bubble.fill").font(.title2).foregroundStyle(Palette.accent)
            VStack(alignment: .leading, spacing: 3) {
                Text(label).font(.headline).lineLimit(2)
                Text("DoOnce · Saved on this Mac from " + provider.rawValue).font(.caption).foregroundStyle(
                    .secondary)
            }
            Spacer(minLength: 0)
            Button("Undo", action: undo)
        }.padding(14).frame(width: 345).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct CheckReceipt: View {
    let provider: Provider
    let label: String
    var warning = false
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: warning ? "exclamationmark.circle" : "checkmark.circle.fill")
                .foregroundStyle(warning ? Color.orange : Palette.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text((warning ? "DoOnce · " : "DoOnce checked ") + provider.rawValue).font(.headline)
                Text(label).font(.callout).foregroundStyle(.secondary).fixedSize(
                    horizontal: false, vertical: true)
            }
        }.padding(12).frame(maxWidth: 350).background(
            .regularMaterial, in: RoundedRectangle(cornerRadius: 14))
    }
}
