import DoOnceCore
import SwiftUI

struct PrivacyView: View {
    @Bindable var model: AppModel
    #if !OFFLINE_ONLY
        @State private var testingChat = false
    #endif
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SectionHead(
                    title: "Apps & privacy", subtitle: "No account, cloud dictionary, analytics or update service."
                )
                VStack(alignment: .leading, spacing: 10) {
                    #if OFFLINE_ONLY
                        Label("Sandboxed offline edition", systemImage: "lock.shield").font(.headline)
                        Text(
                            "This edition has no network or Accessibility entitlement. Paste a reply or use the macOS Services menu. It never reads another app’s draft."
                        )
                    #else
                        Label("Local companion", systemImage: "lock.shield").font(.headline)
                        Text(
                            "All checks run on this Mac. This edition runs outside App Sandbox for optional Accessibility support. For macOS network restrictions, use DoOnce Offline."
                        )
                    #endif
                    Text(
                        "Your dictionary is a private local file, readable under your Mac account. Avoid saving secrets. This app does not save drafts or replies. Closing the window clears its editors."
                    )
                    Text(
                        "Checked copies use this Mac’s clipboard. Clipboard managers can retain them. An AI app can process whatever you put in its message box, including unsent drafts."
                    )
                }.frame(maxWidth: .infinity, alignment: .leading).padding(16).panel()
                VStack(alignment: .leading, spacing: 9) {
                    Toggle(
                        "Check & copy with ⌃⌥⌘D",
                        isOn: Binding(
                            get: { model.quickEnabled }, set: { enabled in model.configureShortcut(enabled) })
                    )
                    .font(.headline).disabled(model.paused || model.example != nil)
                    if model.testing {
                        Text("Test session uses a synthetic clipboard and forgets the shortcut when you quit.")
                            .foregroundStyle(Palette.accent)
                    }
                    Text(
                        "Copy one reply anywhere, then press Control–Option–Command–D. The shortcut reads the clipboard once and replaces it with plain text only if checks pass. It shows the result for review. No clipboard monitoring."
                    )
                    Text("You can also choose Check & copy clipboard text in the menu bar.").font(.callout)
                        .foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(16).panel()
                #if !OFFLINE_ONLY
                    controls
                #endif
                VStack(alignment: .leading, spacing: 9) {
                    Label("Any provider", systemImage: "text.cursor").font(.headline)
                    Text(
                        "Select a reply and choose Services → Check reply with DoOnce. After editing the same answer elsewhere, select the new version and choose Compare my edit. Review the suggestion before saving."
                    )
                    Text(
                        "Use Prepare request for a task or a correction. If Services is unavailable, paste the text here."
                    )
                    Text(
                        "Only the checked copy is enforced. The original answer in the chat stays as the provider wrote it."
                    ).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading).padding(16).panel()
                Text("DoOnce 0.3.1 · Local preview").font(.caption).foregroundStyle(.secondary)
            }.padding(.trailing, 5).fixedSize(horizontal: false, vertical: true)
        }
    }

    #if !OFFLINE_ONLY
        private var controls: some View {
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    Label("Draft assistance", systemImage: "wand.and.stars").font(.headline)
                    Text("Experimental").font(.caption).padding(.horizontal, 7).padding(.vertical, 3)
                        .background(.orange.opacity(0.16), in: Capsule())
                    Spacer()
                    Text(model.assistance).font(.caption).foregroundStyle(.secondary)
                }
                Text(
                    "Off by default. While an enabled app is in front, DoOnce checks only a recognised message box. It needs broad macOS Accessibility permission. It never presses Send."
                )
                HStack(spacing: 20) {
                    ForEach(Provider.allCases) { provider in
                        Toggle(
                            provider.rawValue,
                            isOn: Binding(
                                get: { model.apps.contains(provider) },
                                set: { on in
                                    if on { model.apps.insert(provider) } else { model.apps.remove(provider) }
                                    model.consentChanged()
                                }))
                    }
                }
                Divider()
                Toggle("Learn clear corrections after 1.6 seconds, even if unsent", isOn: $model.assistLearn)
                    .onChange(of: model.assistLearn) { model.consentChanged() }
                Toggle(
                    "Append visible instructions to matching requests after a pause", isOn: $model.assistPrepare
                )
                .onChange(of: model.assistPrepare) { model.consentChanged() }
                Text(
                    "Short, single-line drafts only. Word replacements are excluded. Review before sending. A fast Send or an unsupported composer can bypass these steps."
                )
                .font(.callout).foregroundStyle(.secondary)
                HStack {
                    if !model.trusted {
                        Button("Request Accessibility…") { ProviderMonitor.requestPermission() }
                    }
                    Button("Check permission") { model.changedConsent?() }
                    if model.trusted {
                        Button(model.inspecting ? "Cancel test" : "Test empty box") {
                            if model.inspecting { model.changedConsent?() } else { model.inspectBox?() }
                        }.disabled(model.apps.isEmpty)
                    }
                    Spacer()
                    Button("Turn off all") {
                        model.apps = []
                        model.assistPrepare = false
                        model.assistLearn = false
                        model.consentChanged()
                    }
                }
                if !model.inspection.isEmpty {
                    Text(model.inspection).font(.callout).fixedSize(horizontal: false, vertical: true)
                }
                Divider()
                HStack {
                    Button("Unsent ChatGPT test…") { testingChat = true }
                        .disabled(model.inspecting || model.liveAllowed)
                    Text(
                        model.inspecting || model.liveAllowed
                            ? "Stop inspection and draft assistance first."
                            : "Try one fixed phrase in a blank chat. No dictionary changes."
                    )
                    .font(.caption).foregroundStyle(.secondary)
                }
            }.disabled(model.testing || model.paused || model.example != nil || model.loadFailed)
                .frame(maxWidth: .infinity, alignment: .leading).padding(16).panel()
                .sheet(isPresented: $testingChat) {
                    OneTimeCheck()
                }
                .onChange(of: model.paused) {
                    if model.paused { testingChat = false }
                }
                .onChange(of: model.liveAllowed) {
                    if model.liveAllowed { testingChat = false }
                }
        }
    #endif
}

#if !OFFLINE_ONLY
    private struct OneTimeCheck: View {
        @Environment(\.dismiss) private var dismiss
        @State private var test = UnsentTest()
        var body: some View {
            TestWindow(test: test, close: { dismiss() })
        }
    }
#endif
