#if !OFFLINE_ONLY
    import DoOnceCore
    import ServiceManagement
    import SwiftUI

    struct AutomaticSetup: View {
        @Bindable var model: AppModel
        let firstRun: Bool
        let apply: (Set<Provider>, Bool, Bool) -> Void
        let dismiss: () -> Void
        @State private var selected: Set<Provider>
        @State private var retry: Bool
        @State private var login: Bool
        @State private var requested = false
        init(
            model: AppModel, firstRun: Bool, apply: @escaping (Set<Provider>, Bool, Bool) -> Void,
            dismiss: @escaping () -> Void
        ) {
            self.model = model
            self.firstRun = firstRun
            self.apply = apply
            self.dismiss = dismiss
            _selected = State(initialValue: firstRun ? Set(Provider.allCases) : model.apps)
            _retry = State(initialValue: model.automaticFollowUp)
            _login = State(
                initialValue: !model.testing
                    && [.enabled, .requiresApproval].contains(SMAppService.mainApp.status))
        }
        private var waiting: Bool {
            (requested || !firstRun) && !model.trusted && !selected.isEmpty && !model.apps.isEmpty
        }
        var body: some View {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 14) {
                    Image(systemName: "checkmark.bubble.fill").font(.system(size: 33, weight: .medium))
                        .foregroundStyle(Palette.accent).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(firstRun ? "Keep chatting as usual" : "Desktop apps & privacy")
                            .font(.system(size: 22, weight: .semibold, design: .rounded))
                            .accessibilityAddTraits(.isHeader)
                        Text("DoOnce runs in the menu bar on this Mac.").foregroundStyle(.secondary)
                    }
                }
                VStack(alignment: .leading, spacing: 12) {
                    step("bubble.left", "Tell your AI once", "“When marking, put the total at the end.”")
                    Divider()
                    step(
                        "checkmark.bubble", "Next time, just say “Mark this.”",
                        "DoOnce adds your preference when you pause. It checks supported replies and shows any correction beside the chat."
                    )
                }.padding(15).panel()
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        Text("Allow in these desktop apps").font(.headline)
                        Spacer()
                        Text("Experimental").font(.callout).foregroundStyle(.secondary)
                    }
                    HStack(spacing: 10) {
                        ForEach(Provider.allCases) { provider in
                            let isOn = selected.contains(provider)
                            Button {
                                if isOn { selected.remove(provider) } else { selected.insert(provider) }
                            } label: {
                                HStack(spacing: 7) {
                                    Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                                    Text(provider.rawValue).fontWeight(.medium)
                                }.frame(maxWidth: .infinity).padding(.vertical, 9)
                                    .foregroundStyle(isOn ? Palette.accent : Color.secondary)
                                    .background(
                                        isOn ? Palette.accent.opacity(0.10) : Palette.pane,
                                        in: RoundedRectangle(cornerRadius: 9)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 9).stroke(
                                            isOn ? Palette.accent.opacity(0.5) : Palette.edge))
                            }.buttonStyle(.plain).accessibilityValue(isOn ? "On" : "Off")
                                .accessibilityAddTraits(isOn ? .isSelected : [])
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 9) {
                    Toggle("Start in the menu bar when I log in", isOn: $login)
                    Toggle("Draft one follow-up if a check fails", isOn: $retry).disabled(selected.isEmpty)
                }
                HStack(alignment: .top, spacing: 9) {
                    Image(systemName: "lock.fill").foregroundStyle(Palette.accent)
                    Text(
                        "Accessibility lets DoOnce read the focused draft, confirm sent corrections and check new replies in selected apps. It saves preferences locally. Your AI sees added instructions when you press Send. DoOnce never sends for you."
                    )
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Divider()
                if model.loadFailed || !model.problem.isEmpty {
                    Text(model.problem).fixedSize(horizontal: false, vertical: true).foregroundStyle(.red)
                } else if waiting {
                    Label(
                        "Enable DoOnce in System Settings → Privacy & Security → Accessibility. This window closes when access is ready.",
                        systemImage: "hand.raised"
                    )
                    .font(.callout).fixedSize(horizontal: false, vertical: true).foregroundStyle(.secondary)
                }
                HStack {
                    Button(firstRun ? "Not now" : "Cancel", action: dismiss).keyboardShortcut(.cancelAction)
                    Spacer()
                    if waiting {
                        Button("Open Accessibility") {
                            if !model.testing,
                                let url = URL(
                                    string:
                                        "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
                                )
                            {
                                NSWorkspace.shared.open(url)
                            }
                        }
                    }
                    Button(firstRun ? "Enable desktop chat" : "Save changes") {
                        requested = true
                        apply(selected, retry, login)
                    }.buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction)
                        .disabled((firstRun && selected.isEmpty) || model.testing || model.loadFailed)
                }
            }.padding(.horizontal, 25).padding(.vertical, 21).frame(width: 495)
                .fixedSize(horizontal: false, vertical: true)
                .background(Palette.bg).tint(Palette.accent)
        }
        private func step(_ symbol: String, _ label: String, _ detail: String) -> some View {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Image(systemName: symbol).foregroundStyle(Palette.accent).frame(width: 19)
                VStack(alignment: .leading, spacing: 3) {
                    Text(label).font(.headline)
                    Text(detail).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
#endif
