import SwiftUI
import NeuroToneCore

@main
struct NeuroToneApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup("NeuroTone") {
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
            Image(systemName: model.session.state == .playing ? "waveform.circle.fill" : "waveform.circle")
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
                .environmentObject(model.settings)
                .preferredColorScheme(model.settings.theme.colorScheme)
        }
    }
}
