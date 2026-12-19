import AppKit
import DoOnceCore
import SwiftUI

/// A non-activating accessory. Showing corrected text requires a preview click
/// or an explicit opt-in. Never put message contents into the panel title.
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

    func display(_ model: AppModel, expanded: Bool? = nil, open: @escaping () -> Void) {
        hide()
        guard let answer = model.recent, model.showCards,
            answer.result.status == .repaired || answer.result.status == .blocked
        else { return }
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 355, height: 125),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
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
        let size = card.fittingSize
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        guard let rect = screen?.visibleFrame else { return }
        panel.title = "DoOnce · " + answer.title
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
            try? await Task.sleep(for: .seconds(visible ? 30 : 12))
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
            Text("DoOnce · " + answer.provider.rawValue + " · " + detail)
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
                Button("Review", action: open)
                if answer.result.review.result.allowed {
                    Button(expanded ? "Collapse" : "Preview", action: togglePreview)
                }
                Spacer()
                if answer.result.review.result.allowed {
                    Button("Copy checked") {
                        let ok = model.copyRecent(answer.id, writer: LocalCopy.write(for: model))
                        if ok { close() } else { message = "Check again before copying." }
                    }.buttonStyle(.borderedProminent)
                } else if model.canRetry {
                    Button("Draft one follow-up") {
                        message =
                            model.prepareRetry(answer.id)
                            ? "Review the follow-up in your chat." : "Check your draft manually."
                        model.cardChanged?()
                    }.buttonStyle(.borderedProminent)
                        .help("Adds visible instructions to the empty message box. You control Send.")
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
            return model.canRetry
                ? "A check failed. You can prepare a new draft." : "Review before using the answer."
        }
        return answer.result.review.result.checks.prefix(2).joined(separator: " · ")
    }
}
