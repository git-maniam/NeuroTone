import SwiftUI
import NeuroToneCore

struct SettingsView: View {
    @EnvironmentObject var settings: SettingsStore
    @State private var showDisclaimer = false

    var body: some View {
        TabView {
            Form {
                Picker("Theme", selection: $settings.theme) {
                    ForEach(AppTheme.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                Picker("Default duration", selection: $settings.loopDuration) {
                    ForEach(LoopDuration.allCases) { Text($0.label).tag($0) }
                }
                HStack { Text("Volume"); Slider(value: $settings.volume, in: 0...1) }
            }
            .padding(20).tabItem { Label("General", systemImage: "gearshape") }

            Form {
                Picker("Fade in", selection: $settings.fadeInOverrideSec) { fadeOptions }
                Picker("Fade out", selection: $settings.fadeOutOverrideSec) { fadeOptions }
                Toggle("Stop playback when the window closes (otherwise ask)", isOn: $settings.stopOnWindowClose)
                Toggle("Warn when headphones aren't detected", isOn: $settings.showHeadphoneWarning)
            }
            .padding(20).tabItem { Label("Audio", systemImage: "speaker.wave.2") }

            Form {
                Toggle("Show fractal visualization", isOn: $settings.fractalsEnabled)
                Picker("Palette", selection: $settings.fractalPalette) {
                    ForEach(FractalPalette.allCases) { Text($0.label).tag($0) }
                }
                HStack { Text("Reactivity"); Slider(value: $settings.fractalReactivity, in: 0...1) }
                Text("When off, a plain dark screen is shown instead. The visuals never flash at the beat frequency.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .padding(20).tabItem { Label("Visuals", systemImage: "sparkles") }

            VStack(alignment: .leading, spacing: 12) {
                Text("NeuroTone").font(.title2.bold())
                Text("Binaural beats are not a medical treatment.").foregroundStyle(.secondary)
                Button("View disclaimer…") { showDisclaimer = true }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(20)
            .tabItem { Label("About", systemImage: "info.circle") }
        }
        .frame(width: 460, height: 280)
        .sheet(isPresented: $showDisclaimer) { DisclaimerView(requiresAcceptance: false) }
    }

    @ViewBuilder private var fadeOptions: some View {
        Text("Preset default").tag(Double?.none)
        ForEach([5.0, 10, 30, 60, 120], id: \.self) { Text("\(Int($0)) s").tag(Double?.some($0)) }
    }
}
