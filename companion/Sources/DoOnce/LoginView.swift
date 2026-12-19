import ServiceManagement
import SwiftUI

/// Only an explicit toggle invokes registration. Never install an agent file
/// or infer consent from Accessibility, quick check or starting the app.
struct LoginView: View {
    @Bindable var model: AppModel
    @State private var state: SMAppService.Status = .notRegistered
    @State private var note = ""
    @Environment(\.scenePhase) private var phase

    private var registered: Bool { state == .enabled || state == .requiresApproval }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Menu bar", systemImage: "menubar.rectangle").font(.headline)
            Toggle(
                "Open DoOnce at login",
                isOn: Binding(get: { registered }, set: { enabled in change(enabled) })
            )
            .disabled(model.testing)
            if state == .requiresApproval {
                HStack {
                    Text("macOS needs your approval in Login Items.")
                    Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
                }
            }
            if !note.isEmpty { Text(note).font(.callout).foregroundStyle(.secondary) }
            Toggle(
                "Start in the menu bar without opening a window",
                isOn: Binding(
                    get: { model.startQuietly }, set: { model.quietLaunch($0) })
            )
            .disabled(model.testing)
            Text(
                "The menu bar stays available when you close this window. Choose Overview to reopen it or Quit to stop DoOnce."
            )
            .font(.callout).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(16).panel()
            .onAppear { refresh() }.onChange(of: phase) { refresh() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) {
                _ in refresh()
            }
    }
    private func refresh() {
        if !model.testing { state = SMAppService.mainApp.status }
    }
    private func change(_ enabled: Bool) {
        guard !model.testing, registered != enabled else { return }
        note = ""
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            refresh()
            if enabled, registered { model.quietLaunch(true) }
            if registered != enabled { note = "Check Login Items in System Settings to finish the change." }
        } catch {
            refresh()
            note =
                "macOS couldn’t change this login item. Keep the app in Applications and check Login Items in System Settings."
        }
    }
}
