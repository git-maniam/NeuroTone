import SwiftUI
import NeuroToneCore

struct MenuBarView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var session: SessionController
    @EnvironmentObject var settings: SettingsStore
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if session.state != .idle {
                HStack {
                    Text(session.preset?.name ?? "").font(.headline)
                    Spacer()
                    Button { session.togglePlayPause() } label: {
                        Image(systemName: session.state == .playing ? "pause.fill" : "play.fill")
                    }.buttonStyle(.borderless)
                }
                if let r = session.remainingSec { Text("\(formatTime(r)) remaining").monospacedDigit().foregroundStyle(.secondary) }
                else { Text("Infinite · \(formatTime(session.elapsed))").foregroundStyle(.secondary) }
                Slider(value: $session.volume, in: 0...1)
                Divider()
            } else {
                Text("NeuroTone").font(.headline)
            }
            Menu(session.state == .idle ? "Start a mode" : "Switch mode") {
                ForEach(model.presets) { p in
                    Button(p.name) { model.start(p, duration: settings.loopDuration) }
                }
            }
            Divider()
            Button("Open NeuroTone") {
                openWindow(id: "main")
                NSApp.activate(ignoringOtherApps: true)
            }
            if session.state != .idle { Button("Stop Session") { session.stop() } }
            Button("Quit") { NSApp.terminate(nil) }
        }
        .padding(14).frame(width: 260)
    }
}
