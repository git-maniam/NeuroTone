import SwiftUI
import NeuroToneCore

@main
struct NeuroToneApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        Window("NeuroTone", id: "main") {
            RootView()
                .environmentObject(model)
                .environmentObject(model.settings)
                .environmentObject(model.session)
                .environmentObject(model.route)
                .preferredColorScheme(model.settings.theme.colorScheme)
                .frame(minWidth: 900, minHeight: 600)
        }

        MenuBarExtra {
            MenuBarView()
                .environmentObject(model)
                .environmentObject(model.settings)
                .environmentObject(model.session)
                .preferredColorScheme(model.settings.theme.colorScheme)
        } label: {
            MenuBarLabel(session: model.session)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environmentObject(model.settings)
                .preferredColorScheme(model.settings.theme.colorScheme)
        }
    }
}

/// Menu bar icon: filled while a session is active, with minutes remaining (or ∞ / pause).
struct MenuBarLabel: View {
    @ObservedObject var session: SessionController

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: session.state == .idle ? "waveform.circle" : "waveform.circle.fill")
            if session.isActive {
                if session.state == .paused { Text("⏸") }
                else if let r = session.remainingSec { Text("\(Int((r / 60).rounded(.up)))m") }
                else { Text("∞") }
            }
        }
        .accessibilityLabel(session.isActive ? "NeuroTone, session active" : "NeuroTone")
    }
}
