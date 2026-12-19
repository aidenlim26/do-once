import DoOnceCore
import SwiftUI

struct PrivacyView: View {
    @Bindable var model: AppModel
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SectionHead(
                    title: "Apps & privacy",
                    subtitle: "No account, cloud dictionary, analytics or update service.")
                #if !OFFLINE_ONLY
                    controls
                #endif
                LoginView(model: model)
                VStack(alignment: .leading, spacing: 9) {
                    Label("Check text from any app", systemImage: "text.cursor").font(.headline)
                    Text(
                        "Select an answer and choose Services → Check reply with DoOnce. Use Compare my edit on a revised version to teach a preference. You review the change before saving."
                    )
                    Toggle(
                        "Check & copy with ⌃⌥⌘D",
                        isOn: Binding(
                            get: { model.quickEnabled }, set: { model.configureShortcut($0) })
                    )
                    .disabled(model.paused || model.example != nil)
                    Text(
                        "Copy one reply, then press Control–Option–Command–D. This reads the clipboard once and replaces the text only after a successful check. No clipboard monitoring."
                    )
                    .font(.callout).foregroundStyle(.secondary)
                    if model.testing {
                        Text("The test session uses a private sample clipboard.").foregroundStyle(
                            Palette.accent)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(16).panel()
                VStack(alignment: .leading, spacing: 10) {
                    #if OFFLINE_ONLY
                        Label("Sandboxed offline edition", systemImage: "lock.shield").font(.headline)
                        Text(
                            "No network or Accessibility entitlement. This edition checks only the text you provide."
                        )
                    #else
                        Label("What stays local", systemImage: "lock.shield").font(.headline)
                        Text(
                            "All checks run on this Mac. The companion runs outside App Sandbox for Accessibility. Use DoOnce Offline if you want macOS to restrict network access."
                        )
                    #endif
                    Text(
                        "Your Mac account can read the local dictionary file. Avoid saving secrets. DoOnce doesn’t save conversations. The latest automatic result expires after two minutes. Closing the window clears its editors."
                    )
                    Text(
                        "The AI app can process any text in its message box, including unsent instructions. Local clipboard managers can keep copies. Only a checked copy reflects DoOnce’s repairs."
                    )
                }.frame(maxWidth: .infinity, alignment: .leading).padding(16).panel()
                Text("DoOnce 0.4.0 · Local preview").font(.caption).foregroundStyle(.secondary)
            }.padding(.trailing, 5).fixedSize(horizontal: false, vertical: true)
        }
    }

    #if !OFFLINE_ONLY
        private var controls: some View {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Chat assistance", systemImage: "wand.and.stars").font(.headline)
                    Text("Experimental").font(.caption.weight(.medium)).padding(.horizontal, 7).padding(
                        .vertical, 3
                    )
                    .background(.orange.opacity(0.16), in: Capsule())
                    Spacer()
                    Button("Turn off all") { model.off() }.disabled(model.apps.isEmpty)
                }
                if model.testing {
                    Text("Practice setup only. This session can’t access other apps or change permissions.")
                        .foregroundStyle(Palette.accent)
                }
                Text(
                    "Choose native apps. While one is in front, DoOnce can read a recognised message box. Reply checks also read your matching new message and its answer. macOS Accessibility grants broad access."
                )
                .fixedSize(horizontal: false, vertical: true)
                Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 9) {
                    GridRow {
                        Text("AI app").frame(maxWidth: .infinity, alignment: .leading)
                        Text("Allow drafts")
                        Text("Check replies")
                    }.font(.callout.weight(.medium)).foregroundStyle(.secondary)
                    ForEach(Provider.allCases) { service in
                        GridRow {
                            Text(service.rawValue)
                            Toggle(
                                "Allow drafts in " + service.rawValue, isOn: appChoice(service, check: false)
                            )
                            .labelsHidden().gridColumnAlignment(.center)
                            Toggle(
                                "Check replies in " + service.rawValue, isOn: appChoice(service, check: true)
                            )
                            .labelsHidden().disabled(!model.apps.contains(service)).gridColumnAlignment(
                                .center)
                        }
                    }
                }.padding(12).background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 9))
                if !model.apps.isEmpty {
                    VStack(alignment: .leading, spacing: 9) {
                        HStack {
                            Text("In selected apps").fontWeight(.medium)
                            Spacer()
                            if !model.learnSent && !model.assistLearn && !model.assistPrepare {
                                Button("Enable learning & instructions") {
                                    model.learnSent = true
                                    model.assistPrepare = true
                                    model.consentChanged()
                                }
                            }
                        }
                        Toggle(
                            "Learn clear corrections after confirming your sent message",
                            isOn: setting(\.learnSent))
                        Toggle("Add visible instructions to matching drafts", isOn: setting(\.assistPrepare))
                        Text(
                            "Keep typing normally. After a short pause, DoOnce can append matching rules. Review the message before sending. Quick sends may skip insertion. Word pairs stay local."
                        )
                        .font(.callout).foregroundStyle(.secondary).fixedSize(
                            horizontal: false, vertical: true)
                        if !model.checkApps.isEmpty {
                            Toggle(
                                "Show a small card for corrections or failed checks",
                                isOn: setting(\.showCards))
                            if model.showCards {
                                Toggle(
                                    "Show corrected text on the card automatically",
                                    isOn: setting(\.previewCorrections)
                                )
                                .padding(.leading, 18)
                                Text(
                                    "Otherwise, choose Preview to read it. Anyone looking at your screen can see an open preview."
                                )
                                .font(.caption).foregroundStyle(.secondary).padding(.leading, 18)
                            }
                            Toggle(
                                "Automatically draft one follow-up if a supported check fails",
                                isOn: setting(\.automaticFollowUp))
                            Text(
                                "Only in apps with reply checking. A follow-up goes into the same empty message box. DoOnce never presses Send."
                            )
                            .font(.callout).foregroundStyle(.secondary)
                        }
                    }
                }
                Divider()
                HStack {
                    Label(
                        model.testing ? "Live access disabled for testing" : model.assistance,
                        systemImage: model.trusted ? "hand.raised.fill" : "hand.raised"
                    )
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    if !model.trusted {
                        Button("Request Accessibility…") { ProviderMonitor.requestPermission() }
                            .buttonStyle(.borderedProminent).disabled(model.testing)
                    }
                    Button("Check permission") { model.changedConsent?() }.disabled(model.testing)
                }
                DisclosureGroup("Compatibility tests & unsent learning") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(
                            "Use this alternative only if confirmed messages aren’t available. It saves clear corrections even if you delete the draft."
                        )
                        .font(.callout).foregroundStyle(.secondary)
                        Toggle(
                            "Learn unsent corrections after 1.6 seconds instead", isOn: setting(\.assistLearn)
                        )
                        .disabled(model.apps.isEmpty)
                        HStack {
                            Button(model.inspecting ? "Cancel test" : "Test empty box") {
                                if model.inspecting { model.changedConsent?() } else { model.inspectBox?() }
                            }.disabled(model.testing || !model.trusted || model.apps.isEmpty)
                            Button("Test an unsent draft…") { model.setDiagnostic(true) }
                                .disabled(model.testing || model.inspecting)
                        }
                        Text(
                            "The empty-box check tests field metadata. The unsent test pauses normal assistance and uses a temporary rule."
                        )
                        .font(.caption).foregroundStyle(.secondary)
                        if !model.inspection.isEmpty { Text(model.inspection).font(.callout) }
                    }.padding(.top, 9)
                }
                Text("If a chat layout can’t be confirmed, use Services or Check a reply.").font(.caption)
                    .foregroundStyle(.secondary)
            }
            .disabled(model.paused || model.example != nil || model.loadFailed)
            .frame(maxWidth: .infinity, alignment: .leading).padding(16).panel()
            .sheet(isPresented: Binding(get: { model.diagnostic }, set: { model.setDiagnostic($0) })) {
                OneTimeCheck()
            }
            .onDisappear { if model.diagnostic { model.setDiagnostic(false) } }
        }

        private func appChoice(_ service: Provider, check: Bool) -> Binding<Bool> {
            Binding(
                get: { (check ? model.checkApps : model.apps).contains(service) },
                set: { on in
                    if check {
                        if on { model.checkApps.insert(service) } else { model.checkApps.remove(service) }
                    } else {
                        if on { model.apps.insert(service) } else { model.apps.remove(service) }
                    }
                    if model.apps.isEmpty { model.off() } else { model.consentChanged() }
                })
        }
        private func setting(_ key: ReferenceWritableKeyPath<AppModel, Bool>) -> Binding<Bool> {
            Binding(
                get: { model[keyPath: key] },
                set: { on in
                    model[keyPath: key] = on
                    if on && key == \.learnSent { model.assistLearn = false }
                    if on && key == \.assistLearn { model.learnSent = false }
                    model.consentChanged()
                })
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
