import SwiftUI
import NeuroToneCore

/// Optional quiet sea sound under a standalone chant.
struct SeaControl: View {
    @EnvironmentObject var session: SessionController

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: Binding(get: { session.seaEnabled }, set: { session.seaEnabled = $0; session.seaToggled() })) {
                Label("Soft sea sound", systemImage: "water.waves")
            }
            if session.seaEnabled {
                HStack {
                    Text("Level").font(.caption).foregroundStyle(.secondary)
                    Slider(value: $session.seaMix, in: 0...1).accessibilityLabel("Sea sound level")
                }
            }
        }
    }
}
