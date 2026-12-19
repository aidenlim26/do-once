import DoOnceCore
import SwiftUI

enum Palette {
    static let accent = Color(
        nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                ? NSColor(srgbRed: 0.45, green: 0.82, blue: 0.80, alpha: 1)
                : NSColor(srgbRed: 0.02, green: 0.39, blue: 0.37, alpha: 1)
        })
    static let edge = Color.primary.opacity(0.13)
    static let pane = Color(nsColor: .textBackgroundColor)
    static let bg = Color(nsColor: .windowBackgroundColor)
}

struct Frost: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .sidebar
        v.blendingMode = .behindWindow
        v.state = .followsWindowActiveState
        return v
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

extension View {
    func panel(fill: Color = Palette.pane) -> some View {
        self.background(fill, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.edge))
    }
}

struct SectionHead: View {
    let title: String
    let subtitle: String
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(size: 23, weight: .semibold, design: .rounded)).accessibilityAddTraits(
                .isHeader)
            Text(subtitle).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

@MainActor enum LocalCopy {
    static func write(for model: AppModel) -> (String) -> Bool {
        { text in
            guard model.testing else { return put(text) }
            let board = NSPasteboard.withUniqueName()
            defer { board.releaseGlobally() }
            return put(text, on: board) && board.string(forType: .string) == text
        }
    }
    @discardableResult static func put(_ string: String) -> Bool {
        put(string, on: .general)
    }
    @discardableResult static func put(_ string: String, on board: NSPasteboard) -> Bool {
        board.prepareForNewContents(with: .currentHostOnly)
        return board.setString(string, forType: .string)
    }
}

/// Paste imports plain text. Explicit Copy uses a host-only pasteboard write.
private final class PlainEditor: NSTextView {
    override func copy(_ sender: Any?) {
        guard selectedRange().length > 0 else { return }
        LocalCopy.put((string as NSString).substring(with: selectedRange()))
    }
    override func paste(_ sender: Any?) { pasteAsPlainText(sender) }
}

struct PrivateText: NSViewRepresentable {
    @Binding var content: String
    let label: String
    var editable = true
    final class Coordinator: NSObject, NSTextViewDelegate {
        var editor: PrivateText
        init(_ editor: PrivateText) { self.editor = editor }
        func textDidChange(_ notification: Notification) {
            guard let view = notification.object as? NSTextView else { return }
            editor.content = view.string
        }
        func textView(
            _ view: NSTextView, shouldChangeTextIn affectedCharRange: NSRange, replacementString: String?
        )
            -> Bool
        {
            guard let replacementString else { return true }
            let remaining =
                view.string.utf8.count
                - (view.string as NSString).substring(with: affectedCharRange).utf8.count
            if remaining + replacementString.utf8.count > Engine.maxBytes {
                NSSound.beep()
                return false
            }
            return true
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        let text = PlainEditor(frame: scroll.contentView.bounds)
        text.delegate = context.coordinator
        text.autoresizingMask = [.width]
        text.textContainer?.widthTracksTextView = true
        text.textContainer?.containerSize = NSSize(
            width: scroll.contentSize.width, height: CGFloat.greatestFiniteMagnitude)
        text.minSize = NSSize(width: 0, height: 0)
        text.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        text.isVerticallyResizable = true
        text.isHorizontallyResizable = false
        text.textContainerInset = NSSize(width: 10, height: 9)
        text.drawsBackground = false
        text.font = .systemFont(ofSize: 14)
        text.textColor = .labelColor
        text.isRichText = false
        text.importsGraphics = false
        text.allowsUndo = false
        text.isGrammarCheckingEnabled = false
        text.isContinuousSpellCheckingEnabled = false
        text.isAutomaticSpellingCorrectionEnabled = false
        text.isAutomaticTextReplacementEnabled = false
        text.isAutomaticQuoteSubstitutionEnabled = false
        text.isAutomaticDashSubstitutionEnabled = false
        text.isAutomaticLinkDetectionEnabled = false
        text.isAutomaticDataDetectionEnabled = false
        text.isAutomaticTextCompletionEnabled = false
        if #available(macOS 15.0, *) { text.writingToolsBehavior = .none }
        text.isSelectable = true
        text.isEditable = editable
        text.setAccessibilityLabel(label)
        text.string = content
        scroll.documentView = text
        return scroll
    }
    func updateNSView(_ view: NSScrollView, context: Context) {
        context.coordinator.editor = self
        guard let text = view.documentView as? NSTextView else { return }
        if text.string != content { text.string = content }
        text.isEditable = editable
        text.setAccessibilityLabel(label)
    }
    static func dismantleNSView(_ scroll: NSScrollView, coordinator: Coordinator) {
        guard let view = scroll.documentView as? NSTextView else { return }
        view.delegate = nil
        view.string = ""
    }
}

struct MainView: View {
    @Bindable var model: AppModel
    @State private var confirmClear = false

    var body: some View {
        HStack(spacing: 0) {
            sidebar.frame(width: 182).background(Frost())
            Divider()
            VStack(alignment: .leading, spacing: 15) {
                if model.loadFailed {
                    HStack {
                        Label("Dictionary unavailable", systemImage: "exclamationmark.triangle")
                            .foregroundStyle(
                                .orange)
                        Spacer()
                        Button("Reload") { model.reload() }
                    }
                }
                if model.paused && model.page != .settings {
                    ContentUnavailableView {
                        Label("DoOnce is paused", systemImage: "pause.circle")
                    } description: {
                        Text("Open drafts were cleared. No text will be processed until you resume.")
                    } actions: {
                        Button("Resume") { model.togglePause() }.buttonStyle(.borderedProminent)
                    }
                } else {
                    switch model.page {
                    case .home: HomeView(model: model)
                    case .check: CheckView(model: model).id(model.editorID)
                    case .dictionary: DictionaryView(model: model).id(model.editorID)
                    case .activity: ActivityView(model: model)
                    case .settings: PrivacyView(model: model)
                    }
                }
                if !model.problem.isEmpty || !model.status.isEmpty {
                    Label(
                        model.problem.isEmpty ? model.status : model.problem,
                        systemImage: model.problem.isEmpty ? "checkmark.circle" : "exclamationmark.circle"
                    )
                    .foregroundStyle(model.problem.isEmpty ? Palette.accent : Color.orange)
                    .font(.callout).lineLimit(3).accessibilityAddTraits(.isStaticText)
                }
            }.padding(24).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }.frame(minWidth: 890, minHeight: 640).background(Palette.bg).tint(Palette.accent)
            .alert("Discard the open reply?", isPresented: $confirmClear) {
                Button("Keep working", role: .cancel) {}
                Button("Clear", role: .destructive) { model.clearWindow() }
            } message: {
                Text("DoOnce will forget this text. Saved preferences will stay on this Mac.")
            }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 9) {
                Image(systemName: "checkmark.bubble.fill").font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(.white).frame(width: 34, height: 34)
                    .background(
                        LinearGradient(
                            colors: [
                                Color(red: 0.12, green: 0.59, blue: 0.53),
                                Color(red: 0, green: 0.33, blue: 0.34),
                            ],
                            startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 1) {
                    Text("DoOnce").font(.system(size: 18, weight: .bold, design: .rounded))
                    #if OFFLINE_ONLY
                        Text("Offline").font(.caption).foregroundStyle(.secondary)
                    #else
                        Text("Companion").font(.caption).foregroundStyle(.secondary)
                    #endif
                }
            }.padding(.horizontal, 7).padding(.bottom, 21)
            ForEach(Page.allCases) { page in
                Button {
                    model.page = page
                    if !model.loadFailed { model.problem = "" }
                    model.status = ""
                } label: {
                    HStack(spacing: 9) {
                        Image(systemName: page.symbol).frame(width: 18)
                        Text(page.rawValue).lineLimit(1).minimumScaleFactor(0.9)
                        Spacer()
                        if page == .dictionary {
                            Text("\(model.library.count)").monospacedDigit().font(.caption).foregroundStyle(
                                .secondary)
                        }
                    }.fontWeight(page == model.page ? .semibold : .regular)
                        .padding(.horizontal, 10).frame(height: 34)
                        .foregroundStyle(page == model.page ? Palette.accent : .primary)
                        .background(
                            page == model.page ? Palette.accent.opacity(0.14) : .clear,
                            in: RoundedRectangle(cornerRadius: 8)
                        )
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityAddTraits(page == model.page ? .isSelected : [])
            }
            Spacer()
            if model.example != nil {
                Button("Exit demo") {
                    model.endExample()
                    model.page = .check
                }.padding(.leading, 8)
            } else if !model.draft.prompt.isEmpty || !model.draft.reply.isEmpty {
                Button {
                    confirmClear = true
                } label: {
                    Label("Clear open text", systemImage: "xmark.circle")
                }
                .buttonStyle(.plain).padding(.leading, 9).padding(.bottom, 10)
            }
            Divider().padding(.vertical, 8)
            Label(model.testing ? "Test session" : "On this Mac", systemImage: "lock.fill")
                .font(.callout.weight(.medium)).foregroundStyle(Palette.accent)
                .padding(.leading, 8)
            Button {
                model.togglePause()
            } label: {
                Label(
                    model.paused ? "Resume" : "Pause & clear",
                    systemImage: model.paused ? "play.circle" : "pause.circle"
                )
                .padding(8).contentShape(Rectangle())
            }.buttonStyle(.plain).foregroundStyle(.secondary)
        }.padding(.horizontal, 12).padding(.vertical, 20)
    }
}
