import SwiftUI
import NeuroToneCore

/// Setup for standalone items (Vedic sounds, Mozart K.448): no beat, no layers.
struct StandaloneSetupView: View {
    @EnvironmentObject var model: AppModel
    @EnvironmentObject var route: OutputRouteMonitor
    @Environment(\.dismiss) private var dismiss
    let track: StandaloneTrack
    @State private var choice: String = "default"

    private var duration: LoopDuration? { LoopDuration(rawValue: choice) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(track.name).font(.title2.bold())
            Text(track.subtitle).foregroundStyle(.secondary)
            EvidenceBadge(basis: track.evidence)
            Text(track.detail).font(.callout).fixedSize(horizontal: false, vertical: true)
            Picker("Length", selection: $choice) {
                Text(track.defaultLabel).tag("default")
                ForEach(LoopDuration.allCases) { Text($0.label).tag($0.rawValue) }
            }.pickerStyle(.segmented)
            Text("Plays on its own, not mixed with binaural beats or other layers.")
                .font(.caption).foregroundStyle(.secondary)
            if let n = track.note { Text(n).font(.caption).foregroundStyle(.secondary) }
            HStack {
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                Button { model.startStandalone(track, duration: duration) } label: { Label("Start", systemImage: "play.fill") }
                    .keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
            }
        }
        .padding(22).frame(width: 480)
    }
}
