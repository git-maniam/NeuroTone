import SwiftUI
import NeuroToneCore

/// Optional deep OM/AUM ambient layer. Works under any mode; off by default.
struct DroneControl: View {
    @EnvironmentObject var session: SessionController

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: Binding(get: { session.droneEnabled }, set: { session.setDrone(enabled: $0) })) {
                Label("Deep OM drone", systemImage: "speaker.wave.1")
            }
            if session.droneEnabled {
                HStack {
                    Text("Level").font(.caption).foregroundStyle(.secondary)
                    Slider(value: $session.droneMix, in: 0...1).accessibilityLabel("OM drone level")
                }
            }
            Text("A soft, low (68 Hz) AUM hum that rounds off the sharp sine tones. It sits identically in both ears, so it doesn't affect the binaural beat. Ambient only, with no health claims.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}
